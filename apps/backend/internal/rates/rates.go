// Package rates 向匯率供應商更新匯率與幣別清單，並保存供 App 的請求讀取
//
// 匯率從供應商的回應到資料表都是文字，任何一步都不轉成浮點數
package rates

import "context"

// SourceName 是匯率供應商的顯示名稱，和匯率一起保存，App 用它顯示來源
const SourceName = "ExchangeRate-API"

// BaseCurrencies 是提供匯率的基準幣別，增加時供應商的用量會跟著增加
var BaseCurrencies = []string{"TWD"}

// 資料的識別碼，同時是資料表的分割鍵與執行結果的名稱
const currenciesID = "currencies"

func ratesID(base string) string { return "rates#" + base }

// Rates 是一個基準幣別的匯率；時間是 Unix 秒
type Rates struct {
	Base         string
	UpdatedAt    int64
	NextUpdateAt int64
	Source       string
	Rates        map[string]string
}

// Currencies 是供應商支援的幣別代碼，由小到大排序；UpdatedAt 是取得清單的時間
type Currencies struct {
	UpdatedAt int64
	Codes     []string
}

// Store 保存匯率與幣別清單；還沒有資料時第二個回傳值是 false
type Store interface {
	LoadRates(ctx context.Context, base string) (Rates, bool, error)
	SaveRates(ctx context.Context, rates Rates) error
	LoadCurrencies(ctx context.Context) (Currencies, bool, error)
	SaveCurrencies(ctx context.Context, currencies Currencies) error
}

// KeyReader 讀取供應商的 Key 與它的版本識別碼；fresh 是 true 時不使用快取
type KeyReader interface {
	Key(ctx context.Context, fresh bool) (key string, versionID string, err error)
}
