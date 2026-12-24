# BuyLedger 後端

App 使用的後端服務，以 Go 撰寫，在 AWS Lambda 執行。它提供匯率、幣別清單、AI 摘要的模型選單，以及加密後的 AI 摘要 Key；帳本資料不經過這裡。

和 App 之間的路由、欄位、錯誤代碼與加密方式見 [`shared/backend-contract/README.md`](../../shared/backend-contract/README.md)，AI 協作的硬規則見 [`CLAUDE.md`](CLAUDE.md)。

## 開發與測試

只需要 Go，版本見 `go.mod`；本機的 Go 版本較舊時，`go` 指令會自動下載指定的版本。所有測試都在本機執行，AWS、Firebase 與匯率供應商以假端點取代，不需要任何帳號或 Key。

```bash
cd apps/backend
gofmt -l .                      # 列出沒有套用格式的檔案，正常時沒有輸出
go vet ./...
go test -race ./...
go test ./internal/rates        # 只跑一個套件
```

編譯成 Lambda 使用的執行檔 (`dist/` 不提交)：

```bash
GOOS=linux GOARCH=arm64 CGO_ENABLED=0 go build -o dist/ ./cmd/...
```

## 專案結構

```text
apps/backend/
├── cmd/
│   ├── api/                 # 回應 App 請求的函式
│   ├── refresh-rates/       # 定時更新匯率與幣別清單的函式
│   └── smoke/               # 部署後實測 API 的程式，由部署流程執行
├── infra/                   # CloudFormation 模板與 stack policy
├── scripts/                 # 部署流程使用的腳本，測試在 scripts_test.go
└── internal/
    ├── httpapi/             # 路由、請求檢查、回應與錯誤格式、每個請求的 log
    ├── appcheck/            # 驗證 Firebase App Check token
    ├── rates/               # 查詢匯率供應商、判斷要不要更新、讀寫資料表
    ├── aimodels/            # AI 摘要的模型選單，內容在 models.json
    ├── credential/          # 把 Key 加密給提出請求的 App
    ├── secret/              # 讀取 Secrets Manager 的 Key，並在記憶體保留 5 分鐘
    ├── failure/             # 可以寫進 log 的失敗分類
    ├── lambdaenv/           # 兩個函式共用的啟動設定：環境變數與 log 格式
    └── contracttest/、appchecktest/、awstest/、templatetest/   # 只給測試使用：契約樣本、假的公鑰端點、假的 AWS 端點、部署模板
```

功能套件互不引用，由 `cmd/` 內的 `wiring.go` 組裝。

## 環境變數

缺少任何一項，或內容含有空白時，函式拒絕啟動，log 會指出名稱。

| 名稱 | `api` | `refresh-rates` | 內容 |
| --- | --- | --- | --- |
| `RATES_TABLE` | 必要 | 必要 | 存匯率與幣別清單的 DynamoDB 資料表名稱，分割鍵是字串 `id` |
| `ANTHROPIC_SECRET_ID` | 必要 | 不使用 | Anthropic Key 在 Secrets Manager 的名稱或 ARN |
| `FIREBASE_PROJECT_ID` | 必要 | 不使用 | 驗證 App Check token 的 Firebase 專案 ID |
| `FIREBASE_APP_IDS` | 必要 | 不使用 | 允許的 Firebase App ID，以逗號分隔，不留空白 |
| `EXCHANGE_RATE_SECRET_ID` | 不使用 | 必要 | ExchangeRate-API Key 在 Secrets Manager 的名稱或 ARN |

Secret 的內容就是 Key 本身，不是 JSON，不含空白與換行。

## 更新匯率的執行方式與結果

排程以 `{}` 執行：資料還沒到期就不查詢供應商。以 `{"force": true}` 執行時一定查詢供應商，並重新讀取 Key，用來確認剛換上的 Key 能用。

成功時回傳結果的 JSON：

```json
{
  "keyVersionId": "<查詢時所用 Key 的版本，沒有查詢供應商時沒有這個欄位>",
  "items": [
    { "id": "rates#TWD", "outcome": "updated", "hasStoredData": true },
    { "id": "currencies", "outcome": "current", "hasStoredData": true }
  ]
}
```

任何一項失敗時整次執行以失敗結束，`errorType` 是 `RefreshFailed`，`errorMessage` 是同一格式的 JSON 文字；另一項的新資料仍會存下。

| 欄位 | 內容 |
| --- | --- |
| `outcome` | `updated` 已存下新資料、`current` 還沒到期所以沒有查詢、`failed` 沒有新資料，原本的資料不變 |
| `category` | 失敗的分類，見下表 |
| `hasStoredData` | 資料表內有沒有可以回應 App 的資料；讀不到資料表時也是 `false` |

| 分類 | 意義 |
| --- | --- |
| `provider-unavailable` | 供應商連不上、逾時或回應 5xx |
| `quota-reached` | 供應商的用量已用完 |
| `key-rejected` | 供應商不接受這把 Key |
| `unusable-response` | 回應不完整、格式和預期不同，或公布時間在未來 |
| `internal` | 我們自己的問題，例如讀不到 Key 或資料表；log 的 `cause` 有進一步的分類 |

## Log

每行一筆 JSON。執行期間的每一筆都有 `requestId`，和 Lambda 平台自己的紀錄 (例如逾時) 相同。

| `message` | 意義與欄位 |
| --- | --- |
| `request` | App 的一個請求：`gatewayRequestId` (和 App 收到的 `apigw-requestid` 標頭相同)、`route`、`status`、`durationMs`，通過驗證時有 `platform`，失敗時有 `errorCode` 與 `category` |
| `refresh` | 匯率更新的一項資料：`item`、`forced`、`outcome`、`updatedAt` (目前資料的時間)，失敗時有 `category` 與 `cause` |
| `startup failed` | 設定不完整所以沒有啟動，`reason` 指出原因 |
| `secret reload failed, using previous value` | 讀不到新的 Key，仍在發放舊的。**請求都是 200，只有這裡看得出來** |
| `app check key reload failed, using previous keys` | 下載不到新的驗證公鑰。Firebase 剛好更換簽章金鑰時，真的 App 也會被拒絕 |
| `unusable rates skipped` | 供應商給了不能用的匯率，`currencies` 是略過的幣別 |
| `malformed stored data ignored` | 已存的資料損壞，這次執行會查詢並覆寫 |

`errorCode` 是 `app_check_invalid` 時，`category` 說明 token 為什麼沒有通過：

| 分類 | 意義 |
| --- | --- |
| `app-not-listed` | token 有效，但 App ID 不在 `FIREBASE_APP_IDS`。大量出現時先檢查這個設定 |
| `token-other-project` | 簽章有效，但屬於別的 Firebase 專案 |
| `token-expired` | token 過期 |
| `token-invalid` | 簽章或格式不對 |

## 函式需要的設定

由 `infra/service.yaml` 設定，改動程式的需求時要一起改。測試會比對環境變數、路由、排程的內容，以及警報使用的 log 欄位。

| 項目 | `api` | `refresh-rates` |
| --- | --- | --- |
| 觸發 | HTTP API，payload 格式 2.0，四條路由的寫法見 `internal/httpapi/handler.go` 的 `route` | 排程，內容是 `{}` |
| 逾時 | 至少 12 秒，並小於 App 的 15 秒：下載公鑰與讀取 Key 各最多 5 秒 | 至少 50 秒：每個基準幣別最多 20 秒，讀取 Key 5 秒，幣別清單 20 秒 |
| AWS 權限 | `dynamodb:GetItem`、讀取 Anthropic 的 secret | `dynamodb:GetItem`、`dynamodb:PutItem`、讀取 ExchangeRate-API 的 secret |

逾時設得太短時，函式會直接被終止：App 收不到契約格式的錯誤，更新匯率也不會留下失敗的報告。

## 部署

`.github/workflows/backend-deploy.yml` 在 `main`、`features/kmp-3.0.0` 與 `features/backend-*` 有後端的改動時執行：

1. 編譯一次，兩個環境使用同一份執行檔。
2. 部署測試環境，寫入 Key、更新一次匯率，再實測四條路由，並確認發放的是這次寫入的 Key。
3. `main` 與 `features/kmp-3.0.0` 接著等待開發者在 GitHub 核准，核准後才部署正式環境。

任何一步失敗就停止。log 是公開的，所以只寫出步驟與資源的名稱；stack 更新失敗的原因要到 AWS 主控台的 CloudFormation 事件查看。

| | 測試 | 正式 |
| --- | --- | --- |
| stack | `buyledger-backend-test` | `buyledger-backend-production` |
| 接受的 App | App 本身與部署測試專用的 App | 只有 App 本身 |
| 匯率更新 | 每 12 小時 | 每小時 |

### 第一次設定

**先完成第 1 至 3 步，才能推送會觸發部署的分支**：GitHub 遇到不存在的 environment 時，會自動建立一個沒有保護的。

1. **GitHub 的 environment**：在 repo 的 Settings → Environments → New environment 建立兩個。
   - `backend-test`：Deployment branches and tags 選 Selected branches and tags，加入 `main`、`features/kmp-3.0.0` 與 `features/backend-*`。
   - `backend-production`：勾選 Required reviewers 並指定自己，不勾選 Prevent self-review，取消勾選 Allow administrators to bypass configured protection rules；分支只加入 `main` 與 `features/kmp-3.0.0`。
2. **OIDC 的身分格式**：改用含數字 ID 的格式，repo 改名或名稱被別人取用時都不受影響。

   ```bash
   gh api --method PUT repos/<擁有者>/<repo>/actions/oidc/customization/sub \
     -F use_default=false -F use_immutable_subject=true
   ```

3. **AWS 的部署身分**：以自己的 AWS 身分為每個環境各部署一次。GitHub 的 OIDC provider 要已經存在於帳戶內 (模板只引用它)。

   ```bash
   # GitHub 回報的身分開頭，格式是 repo:<擁有者>@<數字>/<repo>@<數字>；第 2 步沒做時模板會拒絕
   prefix=$(gh api repos/<擁有者>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix)
   for environment in test production; do
     aws cloudformation deploy --region ap-northeast-1 \
       --stack-name "buyledger-backend-bootstrap-$environment" \
       --template-file apps/backend/infra/bootstrap.yaml \
       --capabilities CAPABILITY_NAMED_IAM \
       --parameter-overrides "Environment=$environment" "GitHubSubjectPrefix=$prefix" \
       --tags Project=BuyLedger "Environment=$environment"
   done
   ```

   各自的輸出值 `DeployRoleArn` 是下一步的 `AWS_DEPLOY_ROLE_ARN`。ARN 帶有帳號 ID，不要貼到公開的地方：

   ```bash
   aws cloudformation describe-stacks --region ap-northeast-1 \
     --stack-name buyledger-backend-bootstrap-test \
     --query "Stacks[0].Outputs[?OutputKey=='DeployRoleArn'].OutputValue" --output text
   ```

4. **secret**：在每個 environment 的 Environment secrets 輸入。不要放在 repository secrets，那裡任何 workflow 都讀得到，也不受核准限制。

   | 名稱 | `backend-test` | `backend-production` | 內容 |
   | --- | --- | --- | --- |
   | `AWS_DEPLOY_ROLE_ARN` | 必要 | 必要 | 上一步的輸出值，兩個環境不同 |
   | `ANTHROPIC_API_KEY` | 必要 | 必要 | 各自工作區的 Key |
   | `EXCHANGE_RATE_API_KEY` | 必要 | 必要 | 兩個環境可以相同 |
   | `FIREBASE_PROJECT_ID` | 必要 | 必要 | Firebase 專案 ID |
   | `FIREBASE_IOS_APP_ID` | 必要 | 必要 | iOS App 的 App ID，含有 `:ios:` |
   | `FIREBASE_ANDROID_APP_ID` | 選填 | 選填 | Android App 的 App ID，含有 `:android:` |
   | `SMOKE_APP_ID` | 必要 | **不可設定** | 部署測試專用的 App ID |
   | `SMOKE_DEBUG_TOKEN` | 必要 | 不使用 | 上面那個 App 的 debug token，在 Firebase 主控台的 Security → App Check → Apps → ⋮ → Manage debug tokens 建立 |
   | `SMOKE_FIREBASE_API_KEY` | 必要 | 不使用 | Firebase 的 Web API Key，換取 token 時使用 |

正式環境的 `api` 函式保留 20 個並行數，帳戶的 Lambda 並行上限要先提高到 1,000，否則部署會失敗。

### 常見的失敗

| 訊息 | 處理 |
| --- | --- |
| `environment backend-production 沒有核准者` 或 `沒有限制可以部署的分支` | 補上第 1 步的設定後重新執行 |
| `這些設定沒有值，或含有空白` | 重新輸入列出的 secret |
| `第一次建立就失敗時，要先刪除這個 stack` | 到 CloudFormation 主控台看原因，刪除狀態是 `ROLLBACK_COMPLETE` 的 stack 後重新執行 |
| `匯率更新失敗` 且分類是 `key-rejected` | ExchangeRate-API 的 Key 不對，重新輸入後重新執行 |
| 正式環境指出少了某個提交 | 正式環境已有這次部署沒有的改動，先把它合併進來 |

## 修改模型選單

改 `internal/aimodels/models.json` 後重新部署，App 不需要更新。順序就是顯示順序，`defaultModel` 一定要在同一個供應商的 `models` 內。加入模型之前，先確認它能在 App 的時限內完成摘要。

## 持續整合

`.github/workflows/ci.yml` 的 `backend-tests` job 在 Linux 檢查格式、`go vet`、所有測試、arm64 編譯、部署腳本 (`shellcheck`) 與模板 (`cfn-lint`)。只在改到 `apps/backend/`、`shared/backend-contract/` 或 `.github/` 的 Markdown 以外的檔案時執行，不使用 repository secret。
