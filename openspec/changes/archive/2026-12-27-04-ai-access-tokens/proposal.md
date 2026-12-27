## Why

`01-backend-service` 與 `02-backend-deployment` 把一把長期有效的 Anthropic Key 存在 GitHub 與 AWS，再加密發給 App。這把 Key 從手機被取出後，在撤換之前一直能用。Anthropic 的 Workload Identity Federation 讓後端以自己的 AWS 身分換取短效的 access token，不必保存 Key。使用者在 2026-12-26 決定改用這個做法。正式環境還沒部署，也沒有任何 App 使用後端，現在改不必處理相容。

## What Changes

- 後端不再保存 Anthropic Key：`api` 函式向 AWS 取得證明自己身分的 JWT，向 Anthropic 換成 1 小時有效、只能呼叫模型、只屬於一個工作區的 access token，加密後發給 App。
- **BREAKING** (還沒有 App 使用)：`POST /v1/ai-credentials` 的回應加上 `credentialType` 與 `expiresAfter`，移除 `refreshAfter`。`sealedKey` 的名稱與加密方式不變，內容改成 access token。
- `api` 函式失去讀取 Secrets Manager 的權限，改為只能替 Anthropic 這一個對象取得 JWT。權限上限在 `bootstrap.yaml`，兩個環境都要由使用者重新部署一次。
- 部署流程移除 Anthropic Key 的檢查與寫入，改為在部署後直接呼叫 `api` 函式，確認這個環境真的換得到權限與期限都正確的 token，而且供應商接受它。
- 撤換 Anthropic Key 的步驟消失；疑似外洩時暫停換發，已發出的 token 最多 1 小時後失效。
- 接手 `02-backend-deployment` 還沒做的正式環境上線：Anthropic 的測試與正式工作區、`backend-production` 的設定、使用者核准第一次正式部署，以及對 ExchangeRate-API 條款的確認 (使用者 2026-12-27 決定不寄信詢問，見 `decisions.md`)。
- LKAIKit 的 Swift 版與 Kotlin 版可以用 access token 呼叫 Anthropic (目前只支援 API Key)，在 LKAIKit 自己的 repo 完成並發佈。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `backend-ai-service`: 發放的憑證從長期 Key 改成短效 access token，來源從 Secrets Manager 改成以雲端身分換取
- `backend-api-access`: 憑證回應的欄位，以及 `credential_unavailable` 的情況
- `backend-deployment`: 函式的權限、供應商 Key 的上傳與撤換只剩匯率、部署後的實測、發放憑證的前提、警報與不公開的識別碼

## Impact

- Affected specs: `backend-ai-service`、`backend-api-access`、`backend-deployment`
- Affected code:
  - New: `apps/backend/internal/accesstoken/`、`apps/backend/scripts/check-ai-credential.sh`、`shared/backend-contract/ai-credentials-api-key.json`、`shared/backend-contract/ai-credentials-unknown-type.json`、`shared/backend-contract/future/ai-credentials-api-key.json`、`shared/backend-contract/future/ai-credentials-unknown-type.json`
  - Modified: `apps/backend/cmd/api/`、`apps/backend/cmd/smoke/`、`apps/backend/internal/httpapi/`、`apps/backend/internal/failure/`、`apps/backend/internal/awstest/`、`apps/backend/internal/templatetest/`、`apps/backend/infra/bootstrap.yaml`、`apps/backend/infra/service.yaml`、`apps/backend/scripts/provider-keys.sh`、`apps/backend/scripts/bootstrap-outputs.sh`、`apps/backend/scripts/deploy-stack.sh`、`apps/backend/scripts/scripts_test.go`、`apps/backend/scripts/workflow_test.go`、`apps/backend/go.mod`、`apps/backend/README.md`、`apps/backend/CLAUDE.md`、`.github/workflows/backend-deploy.yml`、`shared/backend-contract/README.md`、`shared/backend-contract/ai-credentials.json`、`shared/backend-contract/future/ai-credentials.json`
  - Removed: (none)
- 新的外部設定：AWS 帳戶開啟 outbound web identity federation；Anthropic 的 issuer、service account 與 federation rule，兩個環境各一組 rule 與 service account
- 受影響的其他 change：`02-backend-deployment` (剩下的正式環境 task 移到這裡，先歸檔)、`03-ios-backend-credentials` (第 3 節起的憑證規則)、`13-finalize-ios-3-0-0`、`14-android-app-foundation`、`15-android-feature-screens` (引用發放憑證的前提與規則的部分)
- 其他 repo：LKAIKit
