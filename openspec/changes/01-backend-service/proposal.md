## Why

3.0.0 是 BuyLedger 第一次上架 App Store。目前匯率 (ExchangeRate-API) 與 AI 摘要 (LKAIKit 呼叫 Anthropic) 的 API Key 在建置時寫進 App，上架後任何人都能從安裝檔取出，換 Key 也必須重新出版。使用者決定 3.0.0 起改由 BuyLedger 自己的後端提供 (2026-12-24)。

這件事拆成三個 change，依序完成：

| 順序 | change | 內容 | 需要的帳號操作 |
| --- | --- | --- | --- |
| 1 | `01-backend-service` (本 change) | Go 服務本體、App 與後端之間的契約、CI 檢查 | 無，全部在本機與 CI 驗證 |
| 2 | `02-backend-deployment` | AWS 資源、CD、把 Key 從 GitHub 上傳到 Secrets Manager | AWS、GitHub、Firebase、Anthropic |
| 3 | `03-ios-backend-credentials` | iOS App 改用後端，移除內建的 Key | Apple Developer、TestFlight |

這三個 change 的編號和 KMP 遷移的 `01` 至 `15` 是兩組不同的編號，文件中一律寫全名。

## What Changes

- 新增 `apps/backend/`：以 Go 撰寫的 AWS Lambda 服務，分成「回應 App 請求」與「定時更新匯率」兩個函式。
- 新增四條 HTTP 路由，全部要求 Firebase App Check 的 token：

| 路由 | 用途 |
| --- | --- |
| `GET /v1/exchange-rates/{base}` | 後端已存的最新匯率，目前只支援 `TWD` |
| `GET /v1/currencies` | 支援的幣別代碼清單 |
| `GET /v1/ai-models` | 可以選擇的 AI 模型與預設模型 |
| `POST /v1/ai-credentials` | AI 摘要用的 Anthropic Key，以 App 當次產生的公鑰加密後回傳 |

- 匯率與幣別清單由後端定時向 ExchangeRate-API 查詢並存下來；App 的請求只讀已存的資料，ExchangeRate-API 的 Key 不離開 AWS。
- 新增 `shared/backend-contract/`：每條路由的請求與回應樣本 (JSON key 一律 camelCase)，加上一組加密樣本，供 Go、Swift 與 Kotlin 的測試共用。每份回應樣本另有一份帶著不認得欄位的未來版，確認已安裝的 App 讀得懂日後多出欄位的回應。
- 模型放進選單前，先以 App 現有的請求實測 Haiku 5.5、Sonnet 5.6 與 Opus 5.6 能不能在 30 秒上限內完成摘要，沒通過的先不開放。實測用使用者本機已設定的 Anthropic Key，費用最多約 US$3 (計算值)。
- CI 新增後端檢查 (格式、`go vet`、測試、`linux/arm64` 編譯)，只在相關目錄有 Markdown 以外的變動時執行，不需要 repository secret。
- 根目錄文件加上 `apps/backend/` 的位置與說明。

## Non-Goals

- 不建立任何 AWS 資源、不部署，後端不使用真的 Key (屬 `02-backend-deployment`)。
- 不改 iOS App，App 在 `03-ios-backend-credentials` 之前繼續使用內建的 Key。
- 不由後端代為呼叫 AI (使用者選擇發放 Key，LKAIKit 照舊直接連 Anthropic)。
- 不做使用者帳號、雲端同步或任何帳本資料的後端。
- 不支援 TWD 以外的基準幣別。
- 不加入 Anthropic 以外的 AI 供應商；契約以供應商代碼區分，日後加入 OpenAI 與 Gemini 不必改路由。

**資料安全**：本 change 不接觸帳本資料，也不影響已安裝的 App。**回退**：還原 PR 即可，沒有部署中的服務。

## Capabilities

### New Capabilities

- `backend-api-access`: 後端 HTTP API 的共通規則：呼叫者驗證、錯誤格式、欄位命名、版本相容與 log 內容
- `backend-exchange-rates`: 後端更新、保存與提供匯率和幣別清單的方式
- `backend-ai-service`: 後端發放 AI 摘要憑證與提供模型選單的方式

### Modified Capabilities

- `monorepo-layout`: `apps/` 除了平台 App 也放後端服務，`apps/backend` 列入佈局
- `ci-guardrails`: 新增後端檢查

## Impact

- Affected specs: `backend-api-access` (新增)、`backend-exchange-rates` (新增)、`backend-ai-service` (新增)、`monorepo-layout`、`ci-guardrails`
- Affected code:
  - New: `apps/backend/CLAUDE.md`、`apps/backend/README.md`、`apps/backend/go.mod`、`apps/backend/go.sum`、`apps/backend/cmd/api/main.go`、`apps/backend/cmd/refresh-rates/main.go`、`apps/backend/internal/` 下的套件 (`httpapi`、`appcheck`、`rates`、`secret`、`credential`、`aimodels`) 與測試、`shared/backend-contract/` (README 與 JSON 樣本)
  - Modified: `.github/workflows/ci.yml`、`.gitignore`、`README.md`、`shared/README.md`
  - Removed: 無
- 新的外部相依 (Go module)：`github.com/aws/aws-lambda-go`、`github.com/aws/aws-sdk-go-v2` (DynamoDB 與 Secrets Manager)、`firebase.google.com/go/v4`
