## Why

`01-backend-service` 完成的是可以在本機測試的 Go 程式。要讓 3.0.0 的 App 使用它，還需要 AWS 上的執行環境、自動部署，以及把 API Key 從 GitHub 送進 AWS Secrets Manager 的流程。這些步驟會用到使用者的 AWS、GitHub、Firebase 與 Anthropic 帳號，所以獨立成一個 change，把「程式能不能動」和「帳號設定對不對」分開驗證。

這是三個後端 change 的第二個，接在 `01-backend-service` 之後，`03-ios-backend-credentials` 要等它的正式環境上線才能出 TestFlight build。

## What Changes

- 新增 CloudFormation 模板：一份由使用者在本機為每個環境各部署一次的基礎設施 (API 的主機名稱、警報的收件管道、部署身分與產物儲存空間)，一份由 CD 部署的服務本體。測試與正式環境各一套，互不共用資料與 Key。
- 新增部署流程 `.github/workflows/backend-deploy.yml`：推送到指定分支且後端有變動時，先部署測試環境並實測，再由使用者在 GitHub 核准後部署正式環境。
- API Key 只存在 GitHub environment secrets 與 AWS Secrets Manager；部署時由流程寫入，不經過模板參數、指令列參數或 log。
- 部署流程沒有權限取代或刪除 API，已安裝的 App 不會因為部署而失去後端；正式環境會退回少了已上線改動的版本時，部署直接失敗。
- 部署前確認兩把 Key 能用、警報有人收到、兩個 GitHub environment 的保護還在。供應商暫時停擺時只警告，不擋部署。
- 新增部署後的冒煙測試程式：沒有 token 的請求必須被拒絕；測試環境另以 Firebase 的 debug token 走完整流程，包含解開加密後的 Key。這個 debug token 屬於另外登記的測試用 App，正式環境不接受。
- 設定請求上限、函式並行上限、log 保留 30 天與警報 (匯率更新失敗、後端錯誤、憑證發放量與請求量異常、App 驗證大量被拒、讀不到新的 Key 而沿用舊的)。
- 新增操作手冊：部署、撤換 Key、疑似外洩時的處理、回復到前一版。
- AI 摘要選單的預設模型改成 Sonnet 5.6：實測發現 Haiku 5.5 在品項多時會算錯數量 (使用者 2026-12-25 決定)。

## Non-Goals

- 不改後端程式的行為或契約 (屬 `01-backend-service`)，實測發現問題時才修正；選單的預設模型就是這種修正。
- 不改 iOS App (屬 `03-ios-backend-credentials`)。
- 不買自訂網域，先用 API Gateway 的預設網址。使用者決定 (2026-12-25) 準備上架前再詢問一次，安排在 `13-finalize-ios-3-0-0`。
- 不開新的 AWS 帳戶，不修改帳戶內其他專案的資源。
- 不自動撤換 Key。

**資料安全**：後端不保存任何帳本資料，本 change 不接觸已安裝的 App。**回退**：重新執行前一次成功的部署；App 在 `03-ios-backend-credentials` 之前不使用後端，停用整個環境也不影響使用者。

## Capabilities

### New Capabilities

- `backend-deployment`: 後端的環境劃分、部署權限、Key 的上傳與撤換、用量上限與警報

### Modified Capabilities

- `ci-guardrails`: 說明「CI 不需要任何 secret」只適用於檢查流程，部署流程另有規則；只改部署流程時不跑 iOS 與共用模組的測試

## Impact

- Affected specs: `backend-deployment` (新增)、`ci-guardrails`
- Affected code:
  - New: `apps/backend/infra/bootstrap.yaml`、`apps/backend/infra/service.yaml`、`apps/backend/scripts/` (部署用的檢查與測試)、`apps/backend/cmd/smoke/main.go`、`.github/workflows/backend-deploy.yml`
  - Modified: `.github/workflows/ci.yml` (模板檢查、只改部署流程時不跑 App 與共用模組的測試)、`apps/ios/README.md` 與 `shared/README.md` (CI 的執行條件)、`apps/backend/README.md` (操作手冊)、`apps/backend/internal/aimodels/models.json` (預設模型)、`apps/backend/CLAUDE.md`、`README.md`
  - Removed: 無
- 使用者帳號內的新資源：AWS (兩套環境，各有自己的基礎設施)、GitHub (兩個 environment)、Firebase (App Check 登記)、Anthropic (測試與正式環境各一個工作區，移交 `04-ai-access-tokens` 建立)
- 每月固定費用：最多約 US$4.80，依 2026-12-24 的東京區單價計算且未扣免費額度 (4 個 secret US$1.60、14 個警報 US$1.40、6 個自訂指標 US$1.80)；流量費用另計，以上線一個月後的帳單核對
