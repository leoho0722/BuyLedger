package rates

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"reflect"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"
)

const (
	testKey     = "example-rates-key-not-real"
	testVersion = "version-1"
	published   = 1766534401
	nextPublish = 1766620801
	currentTime = 1766540000
)

const goodRates = `{"result":"success","time_last_update_unix":1766534401,"time_next_update_unix":1766620801,` +
	`"base_code":"TWD","conversion_rates":{"TWD":1,"JPY":4.7123,"KRW":1262.0500,"BTC":1.2e-5}}`

const goodCodes = `{"result":"success","supported_codes":[["USD","United States Dollar"],["AED","UAE Dirham"],["TWD","New Taiwan Dollar"]]}`

// upstream 是本機的假供應商，記錄收到的請求
type upstream struct {
	mu       sync.Mutex
	status   int
	rates    string
	codes    string
	requests []*http.Request
	delay    chan struct{}
}

func (u *upstream) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	u.mu.Lock()
	u.requests = append(u.requests, r.Clone(context.Background()))
	status, body := u.status, u.rates
	if strings.HasSuffix(r.URL.Path, "/codes") {
		body = u.codes
	}
	delay := u.delay
	u.mu.Unlock()
	if delay != nil {
		select {
		case <-delay:
		case <-r.Context().Done():
		}
		return
	}
	w.WriteHeader(status)
	fmt.Fprint(w, body)
}

func (u *upstream) paths() []string {
	u.mu.Lock()
	defer u.mu.Unlock()
	var paths []string
	for _, request := range u.requests {
		paths = append(paths, request.URL.Path)
	}
	return paths
}

// memoryStore 把資料放在記憶體，可以讓讀取或寫入失敗
type memoryStore struct {
	rates         *Rates
	currencies    *Currencies
	loadErr       error
	saveErr       error
	savedRates    int
	savedCurrency int
}

func (s *memoryStore) LoadRates(context.Context, string) (Rates, bool, error) {
	if s.loadErr != nil || s.rates == nil {
		return Rates{}, false, s.loadErr
	}
	return *s.rates, true, nil
}

func (s *memoryStore) SaveRates(_ context.Context, rates Rates) error {
	if s.saveErr == nil {
		s.rates = &rates
		s.savedRates++
	}
	return s.saveErr
}

func (s *memoryStore) LoadCurrencies(context.Context) (Currencies, bool, error) {
	if s.loadErr != nil || s.currencies == nil {
		return Currencies{}, false, s.loadErr
	}
	return *s.currencies, true, nil
}

func (s *memoryStore) SaveCurrencies(_ context.Context, currencies Currencies) error {
	if s.saveErr == nil {
		s.currencies = &currencies
		s.savedCurrency++
	}
	return s.saveErr
}

type stubKeyReader struct {
	fresh []bool
	err   error
}

func (s *stubKeyReader) Key(_ context.Context, fresh bool) (string, string, error) {
	s.fresh = append(s.fresh, fresh)
	return testKey, testVersion, s.err
}

type fixture struct {
	upstream  *upstream
	store     *memoryStore
	keys      *stubKeyReader
	log       bytes.Buffer
	refresher *Refresher
}

func newFixture(t *testing.T) *fixture {
	t.Helper()
	f := &fixture{
		upstream: &upstream{status: http.StatusOK, rates: goodRates, codes: goodCodes},
		store:    &memoryStore{},
		keys:     &stubKeyReader{},
	}
	server := httptest.NewServer(f.upstream)
	t.Cleanup(server.Close)
	f.refresher = &Refresher{
		Provider: NewProvider(server.URL + "/v6"),
		Store:    f.store,
		Keys:     f.keys,
		Logger:   slog.New(slog.NewJSONHandler(&f.log, nil)),
		Now:      func() time.Time { return time.Unix(currentTime, 0) },
	}
	return f
}

// 已存的資料，內容和供應商的新資料不同，才看得出有沒有被換掉
func storedRates(next int64) *Rates {
	return &Rates{Base: "TWD", UpdatedAt: published - 86400, NextUpdateAt: next, Source: SourceName, Rates: map[string]string{"JPY": "4.5"}}
}

// publishedAgo 的下次更新時間在很遠的未來，只有公布時間能判斷它過期
func publishedAgo(seconds int64) *Rates {
	rates := storedRates(currentTime * 1000)
	rates.UpdatedAt = currentTime - seconds
	return rates
}

func storedCurrencies(age time.Duration) *Currencies {
	return &Currencies{UpdatedAt: currentTime - int64(age.Seconds()), Codes: []string{"JPY"}}
}

const hour = int64(3600)

// spectra-scenario: backend-exchange-rates / The stored rates are still current
// spectra-scenario: backend-exchange-rates / The stored rates are still current / which provider calls a run makes
func TestRunCallsProviderOnlyWhenNeeded(t *testing.T) {
	const ratesPath, codesPath = "/v6/latest/TWD", "/v6/codes"
	cases := []struct {
		name       string
		rates      *Rates
		currencies *Currencies
		force      bool
		calls      []string
	}{
		{"都沒有資料", nil, nil, false, []string{ratesPath, codesPath}},
		{"匯率到期一秒", storedRates(currentTime - 1), storedCurrencies(5 * time.Hour), false, []string{ratesPath}},
		{"幣別清單 25 小時", storedRates(currentTime + 3*hour), storedCurrencies(25 * time.Hour), false, []string{codesPath}},
		{"都沒到期", storedRates(currentTime + 3*hour), storedCurrencies(5 * time.Hour), false, nil},
		{"公布超過 48 小時", publishedAgo(49 * hour), storedCurrencies(time.Hour), false, []string{ratesPath}},
		{"部署流程要求查詢", storedRates(currentTime + 3*hour), storedCurrencies(5 * time.Hour), true, []string{ratesPath, codesPath}},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			f := newFixture(t)
			f.store.rates, f.store.currencies = test.rates, test.currencies
			report := f.refresher.Run(context.Background(), test.force)
			if report.Failed() {
				t.Fatalf("不應該失敗：%+v", report)
			}
			if calls := f.upstream.paths(); !slices.Equal(calls, test.calls) {
				t.Fatalf("查詢了 %v，應為 %v", calls, test.calls)
			}
			if saved := f.store.savedRates + f.store.savedCurrency; saved != len(test.calls) {
				t.Fatalf("寫入了 %d 次，應為 %d 次", saved, len(test.calls))
			}
			// 沒有要查詢供應商時不讀 Key；強制查詢時一定重新讀取
			if len(test.calls) == 0 && len(f.keys.fresh) != 0 {
				t.Fatal("沒有查詢供應商，不應該讀取 Key")
			}
			if len(test.calls) > 0 && !slices.Equal(f.keys.fresh, []bool{test.force}) {
				t.Fatalf("讀取 Key 的方式不對：%v", f.keys.fresh)
			}
			if expected := map[bool]string{true: testVersion, false: ""}[len(test.calls) > 0]; report.KeyVersionID != expected {
				t.Fatalf("Key 的版本是 %q，應為 %q", report.KeyVersionID, expected)
			}
		})
	}
}

// spectra-scenario: backend-exchange-rates / A rate without an exact binary form
func TestRunStoresProviderData(t *testing.T) {
	f := newFixture(t)
	report := f.refresher.Run(context.Background(), false)
	expectedRates := Rates{
		Base: "TWD", UpdatedAt: published, NextUpdateAt: nextPublish, Source: "ExchangeRate-API",
		Rates: map[string]string{"TWD": "1", "JPY": "4.7123", "KRW": "1262.0500", "BTC": "0.000012"},
	}
	if f.store.rates == nil || !reflect.DeepEqual(*f.store.rates, expectedRates) {
		t.Fatalf("存下的匯率不對：%+v", f.store.rates)
	}
	expectedCurrencies := Currencies{UpdatedAt: currentTime, Codes: []string{"AED", "TWD", "USD"}}
	if f.store.currencies == nil || !reflect.DeepEqual(*f.store.currencies, expectedCurrencies) {
		t.Fatalf("存下的幣別清單不對：%+v", f.store.currencies)
	}
	expected := []ItemReport{
		{ID: "rates#TWD", Outcome: OutcomeUpdated, HasStoredData: true},
		{ID: "currencies", Outcome: OutcomeUpdated, HasStoredData: true},
	}
	if !reflect.DeepEqual(report.Items, expected) {
		t.Fatalf("回報的結果不對：%+v", report.Items)
	}
}

func TestKeyIsSentOnlyInHeader(t *testing.T) {
	f := newFixture(t)
	f.refresher.Run(context.Background(), false)
	if len(f.upstream.requests) != 2 {
		t.Fatalf("查詢了 %d 次", len(f.upstream.requests))
	}
	for _, request := range f.upstream.requests {
		if request.Header.Get("Authorization") != "Bearer "+testKey {
			t.Errorf("Authorization 標頭不對：%q", request.Header.Get("Authorization"))
		}
		if strings.Contains(request.URL.String(), testKey) {
			t.Error("網址含有 Key")
		}
	}
	if strings.Contains(f.log.String(), testKey) {
		t.Error("log 含有 Key")
	}
}

// 重新導向時不可把帶有 Key 的標頭送到別的位置
func TestRedirectIsNotFollowed(t *testing.T) {
	f := newFixture(t)
	reached := false
	other := httptest.NewServer(http.HandlerFunc(func(http.ResponseWriter, *http.Request) { reached = true }))
	defer other.Close()
	redirect := httptest.NewServer(http.RedirectHandler(other.URL, http.StatusFound))
	defer redirect.Close()
	f.refresher.Provider = NewProvider(redirect.URL)
	report := f.refresher.Run(context.Background(), false)
	if reached || report.Items[0].Category != "unusable-response" {
		t.Fatalf("不應該跟隨重新導向：%+v", report)
	}
}

// spectra-scenario: backend-exchange-rates / The provider reports an exhausted quota / failure categories
// spectra-scenario: backend-exchange-rates / The currency list is empty
func TestFailedRefreshKeepsStoredData(t *testing.T) {
	providerError := func(code string) string { return `{"result":"error","error-type":"` + code + `"}` }
	without := func(field string) string { return strings.Replace(goodRates, field, `"other"`, 1) }
	cases := []struct {
		name     string
		adjust   func(*upstream)
		category string
	}{
		{"上游 500", func(u *upstream) { u.status = 500 }, "provider-unavailable"},
		{"上游 503 且內容是額度用完", func(u *upstream) { u.status = 503; u.rates = providerError("quota-reached") }, "provider-unavailable"},
		{"額度用完", func(u *upstream) { u.rates = providerError("quota-reached") }, "quota-reached"},
		{"額度用完 (429)", func(u *upstream) { u.status = 429; u.rates = providerError("quota-reached") }, "quota-reached"},
		{"Key 無效 (403)", func(u *upstream) { u.status = 403; u.rates = providerError("invalid-key") }, "key-rejected"},
		{"帳號未啟用", func(u *upstream) { u.rates = providerError("inactive-account") }, "key-rejected"},
		{"其他錯誤", func(u *upstream) { u.rates = providerError("malformed-request") }, "unusable-response"},
		{"404 沒有內容", func(u *upstream) { u.status = 404; u.rates = "" }, "unusable-response"},
		{"404 但內容是成功", func(u *upstream) { u.status = 404 }, "unusable-response"},
		{"不是 JSON", func(u *upstream) { u.rates = "<html>" }, "unusable-response"},
		{"JSON 被截斷", func(u *upstream) { u.rates = goodRates[:len(goodRates)-2] }, "unusable-response"},
		{"沒有 result", func(u *upstream) { u.rates = without(`"result"`) }, "unusable-response"},
		{"沒有公布時間", func(u *upstream) { u.rates = without(`"time_last_update_unix"`) }, "unusable-response"},
		{"公布時間的單位是毫秒", func(u *upstream) {
			u.rates = strings.Replace(goodRates, `"time_last_update_unix":1766534401`, `"time_last_update_unix":1766534401000`, 1)
		}, "unusable-response"},
		{"沒有下次更新時間", func(u *upstream) { u.rates = without(`"time_next_update_unix"`) }, "unusable-response"},
		{"基準幣別不符", func(u *upstream) { u.rates = strings.Replace(goodRates, `"base_code":"TWD"`, `"base_code":"USD"`, 1) }, "unusable-response"},
		{"沒有匯率", func(u *upstream) { u.rates = without(`"conversion_rates"`) }, "unusable-response"},
		{"匯率全部不合格", func(u *upstream) {
			u.rates = strings.Replace(goodRates, `{"TWD":1,"JPY":4.7123,"KRW":1262.0500,"BTC":1.2e-5}`, `{"TWD":0,"JPY":-1}`, 1)
		}, "unusable-response"},
		{"內容過大", func(u *upstream) { u.rates = goodRates + strings.Repeat(" ", 2<<20) }, "unusable-response"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			for _, stored := range []*Rates{storedRates(currentTime - 1), nil} {
				f := newFixture(t)
				f.store.rates = stored
				test.adjust(f.upstream)
				f.upstream.codes = goodCodes
				report := f.refresher.Run(context.Background(), false)
				expected := ItemReport{ID: "rates#TWD", Outcome: OutcomeFailed, Category: test.category, HasStoredData: stored != nil}
				if !report.Failed() || report.Items[0] != expected {
					t.Fatalf("結果是 %+v，應為 %+v", report.Items[0], expected)
				}
				if f.store.rates != stored || f.store.savedRates != 0 {
					t.Fatal("舊的匯率被改動了")
				}
				if !strings.Contains(f.log.String(), `"category":"`+test.category+`"`) {
					t.Fatalf("log 沒有分類：%s", f.log.String())
				}
			}
		})
	}

	t.Run("幣別清單", func(t *testing.T) {
		for name, codes := range map[string]string{
			"空清單":     `{"result":"success","supported_codes":[]}`,
			"沒有清單":    `{"result":"success"}`,
			"項目沒有代碼":  `{"result":"success","supported_codes":[[]]}`,
			"代碼是空字串":  `{"result":"success","supported_codes":[["","x"]]}`,
			"項目型別不對":  `{"result":"success","supported_codes":["USD"]}`,
			"供應商回報錯誤": `{"result":"error","error-type":"unsupported-code","supported_codes":[["USD","x"]]}`,
		} {
			f := newFixture(t)
			stored := storedCurrencies(25 * time.Hour)
			f.store.currencies = stored
			f.upstream.codes = codes
			report := f.refresher.Run(context.Background(), false)
			expected := ItemReport{ID: "currencies", Outcome: OutcomeFailed, Category: "unusable-response", HasStoredData: true}
			if report.Items[1] != expected || f.store.currencies != stored {
				t.Errorf("%s：結果是 %+v", name, report.Items[1])
			}
			// 幣別清單失敗不影響匯率
			if report.Items[0].Outcome != OutcomeUpdated || f.store.savedRates != 1 || !report.Failed() {
				t.Errorf("%s：匯率應該照常更新", name)
			}
		}
	})
}

func TestFailureOfRatesDoesNotPreventCurrencies(t *testing.T) {
	f := newFixture(t)
	f.upstream.rates = `{"result":"error","error-type":"quota-reached"}`
	report := f.refresher.Run(context.Background(), false)
	if report.Items[1].Outcome != OutcomeUpdated || f.store.savedCurrency != 1 || !report.Failed() {
		t.Fatalf("幣別清單應該照常更新，而且執行視為失敗：%+v", report)
	}
}

// spectra-scenario: backend-exchange-rates / The provider reports an exhausted quota / failure categories
func TestUnreachableProviderIsUnavailable(t *testing.T) {
	f := newFixture(t)
	closed := httptest.NewServer(http.NotFoundHandler())
	closed.Close()
	f.refresher.Provider = NewProvider(closed.URL)
	if report := f.refresher.Run(context.Background(), false); report.Items[0].Category != "provider-unavailable" {
		t.Fatalf("連不上時的分類不對：%+v", report)
	}

	f = newFixture(t)
	f.upstream.delay = make(chan struct{})
	defer close(f.upstream.delay)
	f.refresher.Provider.timeout = 20 * time.Millisecond
	if report := f.refresher.Run(context.Background(), false); report.Items[0].Category != "provider-unavailable" {
		t.Fatalf("逾時的分類不對：%+v", report)
	}
}

func TestProviderTimeoutIsTenSeconds(t *testing.T) {
	if timeout := NewProvider(DefaultEndpoint).timeout; timeout != 10*time.Second {
		t.Fatalf("時限是 %v", timeout)
	}
}

// spectra-scenario: backend-exchange-rates / The provider reports an exhausted quota / failure categories
func TestOwnFailuresAreInternal(t *testing.T) {
	broken := errors.New("raw arn:aws:dynamodb:region:account:table/example")
	cases := map[string]struct {
		adjust  func(*fixture)
		stored  bool
		queries int
	}{
		// 讀不到資料表時不知道是否到期，不查詢供應商，免得每小時用掉額度
		"資料表讀取失敗":  {func(f *fixture) { f.store.loadErr = broken }, false, 0},
		"資料表寫入失敗":  {func(f *fixture) { f.store.saveErr = broken }, true, 2},
		"Key 讀取失敗": {func(f *fixture) { f.keys.err = broken }, true, 0},
	}
	for name, test := range cases {
		t.Run(name, func(t *testing.T) {
			f := newFixture(t)
			f.store.rates, f.store.currencies = storedRates(currentTime-1), storedCurrencies(25*time.Hour)
			test.adjust(f)
			report := f.refresher.Run(context.Background(), false)
			for _, item := range report.Items {
				if item.Outcome != OutcomeFailed || item.Category != "internal" || item.HasStoredData != test.stored {
					t.Errorf("結果不對：%+v", item)
				}
			}
			if len(report.Items) != 2 || len(f.upstream.paths()) != test.queries {
				t.Errorf("查詢了 %d 次，應為 %d 次", len(f.upstream.paths()), test.queries)
			}
			if strings.Contains(f.log.String(), "arn:aws") {
				t.Error("log 含有資源名稱")
			}
		})
	}
}

// spectra-scenario: backend-exchange-rates / One rate is not usable
func TestUnusableRateIsSkipped(t *testing.T) {
	for name, number := range map[string]string{
		"0": "0", "負數": "-4.5", "16 位整數": "1234567890123456", "21 位小數": "0.123456789012345678901",
		"文字": `"4.5"`, "null": "null", "物件": "{}",
	} {
		t.Run(name, func(t *testing.T) {
			f := newFixture(t)
			f.upstream.rates = strings.Replace(goodRates, `"JPY":4.7123`, `"JPY":`+number, 1)
			report := f.refresher.Run(context.Background(), false)
			expected := map[string]string{"TWD": "1", "KRW": "1262.0500", "BTC": "0.000012"}
			if report.Failed() || !reflect.DeepEqual(f.store.rates.Rates, expected) {
				t.Fatalf("應該只少 JPY：%+v", f.store.rates)
			}
			if !strings.Contains(f.log.String(), `"currencies":["JPY"]`) {
				t.Fatalf("log 沒有幣別代碼：%s", f.log.String())
			}
		})
	}
}

// 供應商給了錯的下次更新時間時，不可以永遠停在舊的匯率
//
// spectra-scenario: backend-exchange-rates / The next update time is far in the future
func TestRatesOlderThanTwoDaysAreAlwaysDue(t *testing.T) {
	for _, test := range []struct {
		age   int64
		calls int
	}{{48 * hour, 0}, {48*hour + 1, 1}} {
		f := newFixture(t)
		f.store.rates, f.store.currencies = publishedAgo(test.age), storedCurrencies(time.Hour)
		if report := f.refresher.Run(context.Background(), false); report.Failed() || len(f.upstream.paths()) != test.calls {
			t.Errorf("%d 秒前公布：查詢了 %d 次，應為 %d 次", test.age, len(f.upstream.paths()), test.calls)
		}
	}
}

// 供應商的時鐘可能稍快，差距太大才代表時間的格式變了
func TestPublicationTimeMayBeSlightlyAhead(t *testing.T) {
	for ahead, stored := range map[int64]bool{hour: true, hour + 1: false} {
		f := newFixture(t)
		f.upstream.rates = strings.Replace(goodRates, `"time_last_update_unix":1766534401`,
			fmt.Sprintf(`"time_last_update_unix":%d`, int64(currentTime+ahead)), 1)
		if report := f.refresher.Run(context.Background(), false); report.Failed() == stored {
			t.Errorf("公布時間晚 %d 秒時得到 %+v", ahead, report)
		}
	}
}

// log 要看得出資料多舊，以及是不是部署流程要求的執行
func TestRefreshLogTellsTheAgeOfTheRates(t *testing.T) {
	f := newFixture(t)
	f.refresher.Run(context.Background(), true)
	f.refresher.Run(context.Background(), false)
	lines := strings.Split(strings.TrimSpace(f.log.String()), "\n")
	if len(lines) != 4 {
		t.Fatalf("應該有四筆 log：%s", f.log.String())
	}
	for index, want := range []string{
		`"item":"rates#TWD","forced":true,"outcome":"updated","updatedAt":1766534401`,
		`"item":"currencies","forced":true,"outcome":"updated","updatedAt":1766540000`,
		`"item":"rates#TWD","forced":false,"outcome":"current","updatedAt":1766534401`,
		`"item":"currencies","forced":false,"outcome":"current","updatedAt":1766540000`,
	} {
		if !strings.Contains(lines[index], want) {
			t.Errorf("第 %d 筆是 %s，應含有 %s", index+1, lines[index], want)
		}
	}
}

// 已存的資料損壞時視為沒有資料，查詢後覆寫；否則每次執行都會失敗，只能手動刪除
func TestMalformedStoredDataIsReplaced(t *testing.T) {
	f := newFixture(t)
	server, store := newDynamoStore(t)
	f.refresher.Store = store
	if err := store.SaveRates(context.Background(), Rates{Base: "TWD"}); err != nil {
		t.Fatal(err)
	}
	if err := store.SaveCurrencies(context.Background(), Currencies{}); err != nil {
		t.Fatal(err)
	}
	report := f.refresher.Run(context.Background(), false)
	if report.Failed() || len(server.Calls("PutItem")) != 4 {
		t.Fatalf("得到 %+v", report)
	}
	if !strings.Contains(f.log.String(), "malformed-item") {
		t.Fatalf("log 沒有記錄損壞的資料：%s", f.log.String())
	}
	if _, exists, err := store.LoadRates(context.Background(), "TWD"); err != nil || !exists {
		t.Fatalf("匯率沒有換成新的：%v", err)
	}

	// 查詢失敗時要回報沒有可用的舊資料
	f.upstream.codes = `{"result":"success","supported_codes":[]}`
	if err := store.SaveCurrencies(context.Background(), Currencies{}); err != nil {
		t.Fatal(err)
	}
	report = f.refresher.Run(context.Background(), false)
	if last := report.Items[1]; last.Outcome != OutcomeFailed || last.HasStoredData {
		t.Fatalf("得到 %+v", last)
	}
}
