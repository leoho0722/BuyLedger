package rates

import (
	"context"
	"errors"
	"log/slog"
	"slices"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// ratesMaxAge 是匯率公布多久之後一律視為到期；供應商每天公布一次，
	// 它給的下次更新時間有誤時 (例如很遠的未來)，不會永遠停在舊的匯率
	ratesMaxAge = 48 * time.Hour

	// clockTolerance 是公布時間可以比現在晚多少；超過代表格式變了 (例如單位改成毫秒)，存下後會一直被當成還沒到期
	clockTolerance = time.Hour

	// currenciesMaxAge 是幣別清單多久更新一次，供應商很少增減幣別
	currenciesMaxAge = 24 * time.Hour
)

// Outcome 是一項資料在一次執行的結果
type Outcome string

const (
	// OutcomeUpdated 代表查詢了供應商並存下新資料
	OutcomeUpdated Outcome = "updated"
	// OutcomeCurrent 代表已存的資料還沒到期，沒有查詢供應商
	OutcomeCurrent Outcome = "current"
	// OutcomeFailed 代表沒有存下新資料，原本的資料不變
	OutcomeFailed Outcome = "failed"
)

// ItemReport 是一項資料的結果
type ItemReport struct {
	ID            string  `json:"id"`
	Outcome       Outcome `json:"outcome"`
	Category      string  `json:"category,omitempty"`
	HasStoredData bool    `json:"hasStoredData"`
}

// Report 是一次執行的結果；KeyVersionID 是查詢時所用 Key 的版本，沒有查詢供應商時是空的
type Report struct {
	KeyVersionID string       `json:"keyVersionId,omitempty"`
	Items        []ItemReport `json:"items"`
}

// Failed 回報是否有任何一項失敗
func (r Report) Failed() bool {
	return slices.ContainsFunc(r.Items, func(item ItemReport) bool { return item.Outcome == OutcomeFailed })
}

// Refresher 判斷哪些資料要更新，並查詢供應商
type Refresher struct {
	Provider *Provider
	Store    Store
	Keys     KeyReader
	Logger   *slog.Logger
	Now      func() time.Time
}

// Run 執行一次更新；force 是 true 時不論資料是否到期都查詢供應商，並重新讀取 Key
//
// 各項資料分別處理，一項失敗不影響其他項；失敗時不寫入，原本的資料不變
func (r *Refresher) Run(ctx context.Context, force bool) Report {
	var report Report
	key := r.keyOnce(ctx, force, &report)
	for _, base := range BaseCurrencies {
		report.Items = append(report.Items, r.refreshRates(ctx, base, force, key))
	}
	report.Items = append(report.Items, r.refreshCurrencies(ctx, force, key))
	return report
}

// keyOnce 回傳讀取 Key 的函式：第一次需要時才讀取，一次執行最多讀一次
func (r *Refresher) keyOnce(ctx context.Context, force bool, report *Report) func() (string, error) {
	var (
		done bool
		key  string
		err  error
	)
	return func() (string, error) {
		if !done {
			done = true
			key, report.KeyVersionID, err = r.Keys.Key(ctx, force)
		}
		return key, err
	}
}

func (r *Refresher) refreshRates(ctx context.Context, base string, force bool, key func() (string, error)) ItemReport {
	item := progress{ItemReport: ItemReport{ID: ratesID(base)}, forced: force}
	stored, exists, err := r.Store.LoadRates(ctx, base)
	if err = r.ignoreMalformed(ctx, item, err); err != nil {
		return r.failed(ctx, item, failure.New(categoryInternal, err))
	}
	item.HasStoredData, item.updatedAt = exists, stored.UpdatedAt
	if !force && exists && r.Now().Unix() < stored.NextUpdateAt && !r.olderThan(ratesMaxAge, stored.UpdatedAt) {
		return r.succeeded(ctx, item, OutcomeCurrent)
	}
	secret, err := key()
	if err != nil {
		return r.failed(ctx, item, failure.New(categoryInternal, err))
	}
	fetched, skipped, err := r.Provider.rates(ctx, secret, base)
	if len(skipped) > 0 {
		r.Logger.LogAttrs(ctx, slog.LevelWarn, "unusable rates skipped", slog.String("item", item.ID), slog.Any("currencies", skipped))
	}
	if err != nil {
		return r.failed(ctx, item, err)
	}
	if time.Unix(fetched.UpdatedAt, 0).After(r.Now().Add(clockTolerance)) {
		return r.failed(ctx, item, failure.New(categoryUnusable, nil))
	}
	if err := r.Store.SaveRates(ctx, fetched); err != nil {
		return r.failed(ctx, item, failure.New(categoryInternal, err))
	}
	item.updatedAt = fetched.UpdatedAt
	return r.succeeded(ctx, item, OutcomeUpdated)
}

func (r *Refresher) refreshCurrencies(ctx context.Context, force bool, key func() (string, error)) ItemReport {
	item := progress{ItemReport: ItemReport{ID: currenciesID}, forced: force}
	stored, exists, err := r.Store.LoadCurrencies(ctx)
	if err = r.ignoreMalformed(ctx, item, err); err != nil {
		return r.failed(ctx, item, failure.New(categoryInternal, err))
	}
	item.HasStoredData, item.updatedAt = exists, stored.UpdatedAt
	if !force && exists && !r.olderThan(currenciesMaxAge, stored.UpdatedAt) {
		return r.succeeded(ctx, item, OutcomeCurrent)
	}
	secret, err := key()
	if err != nil {
		return r.failed(ctx, item, failure.New(categoryInternal, err))
	}
	codes, err := r.Provider.currencies(ctx, secret)
	if err != nil {
		return r.failed(ctx, item, err)
	}
	fetched := Currencies{UpdatedAt: r.Now().Unix(), Codes: codes}
	if err := r.Store.SaveCurrencies(ctx, fetched); err != nil {
		return r.failed(ctx, item, failure.New(categoryInternal, err))
	}
	item.updatedAt = fetched.UpdatedAt
	return r.succeeded(ctx, item, OutcomeUpdated)
}

// olderThan 判斷一個 Unix 秒數距離現在是否超過 age
func (r *Refresher) olderThan(age time.Duration, updatedAt int64) bool {
	return r.Now().Sub(time.Unix(updatedAt, 0)) > age
}

// progress 是一項資料目前的結果，以及只寫進 log 的內容
type progress struct {
	ItemReport
	forced    bool
	updatedAt int64
}

// attributes 是成功與失敗都要記錄的欄位；沒有資料時不記錄資料的時間
func (p progress) attributes() []slog.Attr {
	attributes := []slog.Attr{
		slog.String("item", p.ID), slog.Bool("forced", p.forced), slog.String("outcome", string(p.Outcome)),
	}
	if p.updatedAt > 0 {
		attributes = append(attributes, slog.Int64("updatedAt", p.updatedAt))
	}
	return attributes
}

// ignoreMalformed 把損壞的已存資料當成沒有資料，讓這次執行查詢並覆寫它；其他錯誤原樣回傳
func (r *Refresher) ignoreMalformed(ctx context.Context, item progress, err error) error {
	if !errors.Is(err, errMalformedItem) {
		return err
	}
	r.Logger.LogAttrs(ctx, slog.LevelWarn, "malformed stored data ignored",
		slog.String("item", item.ID), slog.String("category", errMalformedItem.Category()))
	return nil
}

func (r *Refresher) succeeded(ctx context.Context, item progress, outcome Outcome) ItemReport {
	item.Outcome = outcome
	if outcome == OutcomeUpdated {
		item.HasStoredData = true
	}
	r.Logger.LogAttrs(ctx, slog.LevelInfo, "refresh", item.attributes()...)
	return item.ItemReport
}

func (r *Refresher) failed(ctx context.Context, item progress, err error) ItemReport {
	item.Outcome, item.Category = OutcomeFailed, categoryInternal
	attributes := item.attributes()
	var known *failure.Error
	if errors.As(err, &known) {
		item.Category = known.Category()
		// 自己的失敗另記雲端服務的分類，例如權限不足或逾時
		var cause *failure.Error
		if errors.As(known.Unwrap(), &cause) {
			attributes = append(attributes, slog.String("cause", cause.Category()))
		}
	}
	attributes = append(attributes, slog.String("category", item.Category))
	r.Logger.LogAttrs(ctx, slog.LevelError, "refresh", attributes...)
	return item.ItemReport
}
