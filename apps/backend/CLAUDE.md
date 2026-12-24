# 後端 (Go) 開發指引

本檔記錄 `apps/backend` 隨時適用的硬規則；跨平台規範見根目錄 [`CLAUDE.md`](../../CLAUDE.md)，開發與測試方式見本目錄 [`README.md`](README.md)，和 App 之間的契約見 [`shared/backend-contract/README.md`](../../shared/backend-contract/README.md)。

## 安全

- **每條路由都先驗證 App Check，通過後才做事**：被拒絕的請求不讀 secret、不讀資料表，回應也不說明哪一項檢查沒過。
- **錯誤回應與 log 不含 Key、token、公鑰、請求或回應內容、IP、雲端資源名稱與底層錯誤的文字**：AWS 的錯誤訊息會帶帳號 ID 與 secret 的 ARN，所以只記分類 (`internal/failure`)，不可把 `err.Error()` 直接寫進 log。例外是 `main.go` 的 `startup failed`：那裡的錯誤都由我們自己寫成。
- **`cmd/api` 不讀 ExchangeRate-API 的 Key，`cmd/refresh-rates` 不讀 Anthropic 的 Key**：接受外部請求的程式就算有漏洞，也只拿得到自己需要的那一把。
- **帳號 ID、含帳號 ID 的 ARN、API 主機名稱、Firebase 專案與 App ID 不進 repo**：這個 repo 是公開的，文件以 `<AccountId>`、`<API 主機>` 表示。
- **設定缺少或不合理時拒絕啟動**，並指出環境變數的名稱，不補預設值。

## 契約

- **`/v1` 只增不改**：已安裝的 App 會一直呼叫它。舊版 App 讀不懂的改動要用新的版本前綴，`/v1` 照舊運作。
- **改契約要同時改樣本與它的 `future/` 版本** (`shared/backend-contract/`)：Go、Swift 與 Kotlin 的測試讀同一份。
- **JSON key 一律 camelCase**：`rates` 內的幣別代碼是資料，維持大寫；錯誤代碼是值，維持 snake_case。
- **收到不認得的欄位要忽略**，不可因此拒絕請求。

## 匯率

- **只有排程執行的 `cmd/refresh-rates` 能查上游**，App 的請求只讀已存的資料：上游的用量才不會隨使用者人數增加。
- **匯率全程是文字，不轉成浮點數**：浮點數的誤差會讓報價差 1 元。
- **沒有資料時回 503，不回替代的數字**。
- **已存資料的欄位只增不改，讀取時不可要求新的欄位**：部署期間與回復之後，程式會讀到另一版寫入的資料。要換型別就用新的欄位名稱。

## 程式

- **`internal/httpapi` 只依賴自己宣告的介面，其他功能套件互不引用**，由 `cmd/*` 組裝；共用的只有 `internal/failure`。
- **時間一律由參數傳入** (`func() time.Time`)，測試不等待真實時間；正式程式傳入 `lambdaenv.Now`，不用 `time.Now`：後者的單調時鐘在 Lambda 暫停時可能不前進，保存期限會算錯。
- **加密用的隨機數直接用 `crypto/rand`**，不做成可以注入的參數，避免被換成可預測的來源。
- **測試不連外部服務**：AWS、Firebase 與匯率供應商都以本機的假端點取代。
