# 後端 (Go) 開發指引

本檔記錄 `apps/backend` 隨時適用的硬規則；跨平台規範見根目錄 [`CLAUDE.md`](../../CLAUDE.md)，開發與測試方式見本目錄 [`README.md`](README.md)，和 App 之間的契約見 [`shared/backend-contract/README.md`](../../shared/backend-contract/README.md)。

## 安全

- **每條路由都先驗證 App Check，通過後才做事**：被拒絕的請求不換 token、不讀資料表，回應也不說明哪一項檢查沒過。
- **錯誤回應與 log 不含 Key、token、公鑰、請求或回應內容、IP、雲端資源名稱與底層錯誤的文字**：AWS 的錯誤訊息會帶帳號 ID 與 secret 的 ARN，所以只記分類 (`internal/failure`)，不可把 `err.Error()` 直接寫進 log。例外是 `main.go` 的 `startup failed`：那裡的錯誤都由我們自己寫成。
- **`cmd/api` 的角色不能讀取任何 secret，只能取得交給 Anthropic 的 JWT；ExchangeRate-API 的 Key 只有 `cmd/refresh-rates` 能讀**：接受外部請求的程式就算有漏洞，也拿不到長期有效的 Key。
- **後端不保存也不發放 Anthropic 的 API Key**：發給 App 的憑證可能被取出，只發 1 小時內失效、只能呼叫模型的 token。契約保留的 `api_key` 是供應商停用這種 token 時的退路，要啟用時由使用者決定並先修改規格。
- **帳號 ID、含帳號 ID 的 ARN、API 主機名稱、JWT 的 issuer 網址、Firebase 專案與 App ID，以及 Anthropic 的組織、工作區、service account 與規則識別碼不進 repo**：這個 repo 是公開的，文件以 `<AccountId>`、`<API 主機>` 表示。
- **設定缺少或不合理時拒絕啟動**，並指出環境變數的名稱，不補預設值。

## 部署

- **推送 `features/backend-*`、`features/kmp-3.0.0` 或 `main` 的後端改動就會部署**：工作分支會換掉測試環境的版本，後兩個分支另外排入正式環境等待核准。
- **正式環境只由使用者在 GitHub 核准，`infra/bootstrap.yaml` 只由使用者部署**：agent 不代為核准，也不改 environment 的保護。
- **換掉就回不來的資源與部署身分的權限放 `infra/bootstrap.yaml`，其餘放 `infra/service.yaml`**：App 內寫死了 API 的主機名稱，警報的訂閱也跟著 topic。
- **改了 `bootstrap.yaml`，部署流程不會套用**：請使用者重新部署兩個環境。腳本或 `service.yaml` 需要新的內容時，把模板的 `Version` 與 `scripts/bootstrap-outputs.sh` 的 `required_version` 一起加 1。
- **`bootstrap.yaml` 的輸出值、權限與資源只增不減**：舊的部署在 30 天內仍可能重新執行。移除要分兩次改，等 30 天；縮小 `FunctionBoundary` 會立刻影響執行中的正式環境，視同正式環境的變更。
- **`features/kmp-3.0.0` 與 `main` 之間一律用 merge commit**：部署以祖先關係確認正式環境不會少掉改動，squash 或 rebase 之後會被擋下。
- **`service.yaml` 的參數不寫 `Default`，由 `scripts/deploy-stack.sh` 逐一傳入**：沒有傳入的參數會沿用 stack 上一次的值，改預設值不會生效。固定的數值放 `Mappings`。
- **部署的 log 是公開的，只寫名稱、狀態與錯誤代碼**：Key 只經過環境變數與權限受限的暫存檔，不放指令列參數或模板參數；AWS CLI 的錯誤訊息帶有 ARN，以 `aws_error` 取出代碼。
- **回復不可越過已安裝的 App 依賴的契約與設定**：重新執行舊的部署會一起換回舊的 `service.yaml`、腳本與 workflow。會少掉 App 用到的路由、欄位、資源或接受的 App ID 時，以新的提交修正。
- **environment secret 的名稱只增不減，值可以更新**：舊的部署在 30 天內仍可能重新執行，它需要原本的名稱。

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
- **測試不連外部服務**：AWS、Firebase、匯率與 AI 供應商都以本機的假端點取代。
