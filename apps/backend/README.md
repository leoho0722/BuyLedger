# BuyLedger 後端

App 使用的後端服務，以 Go 撰寫，在 AWS Lambda 執行。它提供匯率、幣別清單、AI 摘要的模型選單，以及加密後的 AI 摘要 Key；帳本資料不經過這裡。

和 App 之間的路由、欄位、錯誤代碼與加密方式見 [`shared/backend-contract/README.md`](../../shared/backend-contract/README.md)，AI 協作的硬規則見 [`CLAUDE.md`](CLAUDE.md)。

## 開發與測試

只需要 Go，版本見 `go.mod`；本機的 Go 版本較舊時，`go` 指令會自動下載指定的版本。所有測試都在本機執行，AWS、Firebase 與匯率供應商以假端點取代，不需要任何帳號或 Key。

```bash
cd apps/backend
gofmt -l .                      # 列出沒有套用格式的檔案，正常時沒有輸出
go vet ./...
go test -race -count=1 ./...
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
├── infra/                   # CloudFormation 模板：bootstrap.yaml 由開發者部署，service.yaml 由部署流程部署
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

`.github/workflows/backend-deploy.yml` 在 `main`、`features/kmp-3.0.0` 與 `features/backend-*` 有後端的改動時執行，改動只有 Markdown 時不執行：

1. 確認兩個 GitHub environment 的保護還在，編譯一次，兩個環境使用同一份執行檔。
2. 部署測試環境，寫入 Key、更新一次匯率，再實測四條路由，並確認發放的是這次寫入的 Key。
3. `main` 與 `features/kmp-3.0.0` 接著等待開發者在 GitHub 核准，核准後才部署正式環境。

任何一步失敗就停止。更新 stack 之前先檢查設定、兩把 Key、bootstrap 的版本、警報的收件人與正式環境目前的提交，這些檢查失敗時環境完全沒有改變。log 是公開的，所以只寫出步驟、資源的名稱與錯誤代碼；stack 更新失敗的原因要到 AWS 主控台的 CloudFormation 查看那個 stack 的事件與變更集。

每個環境有兩個 stack：

| 模板 | stack | 內容 | 誰部署 |
| --- | --- | --- | --- |
| `infra/bootstrap.yaml` | `buyledger-backend-bootstrap-<環境>` | API 的主機名稱、警報的 SNS topic、執行檔的 bucket、部署身分與權限 | 開發者在本機執行 |
| `infra/service.yaml` | `buyledger-backend-<環境>` | 路由與節流、函式、資料表、secret、排程、log、警報 | 部署流程 |

部署流程不可以改的，或換掉就回不來的資源放在 `bootstrap.yaml`。App 內寫死了 API 的主機名稱，所以部署流程的身分沒有修改 API 本身的權限。

### 兩個環境的差異

| 項目 | 測試 | 正式 | 定義的位置 |
| --- | --- | --- | --- |
| 使用者 | 部署驗證、Debug build | TestFlight 與 App Store 的 build | App 的建置設定 |
| 部署 | 推送後自動 | 測試環境通過，並由開發者核准 | workflow 與 GitHub 的 environment |
| 可以部署的分支 | 加上 `features/backend-*` | `main`、`features/kmp-3.0.0` | GitHub 的 environment，由 `scripts/check-environment-protection.sh` 檢查 |
| Anthropic Key | 測試用的 Key，可以和 iOS App 內建的相同 | 正式工作區專用的 Key | environment secrets |
| 接受的 App | App 本身與部署測試專用的 App | 只有 App 本身 | environment secrets |
| 匯率更新 | 每 12 小時 | 每小時 | `infra/service.yaml` 的 `Mappings` |
| 停擺警報 | 36 小時沒有執行 | 3 小時沒有執行 | 同上，固定是 3 個排程週期 |
| `api` 的保留並行數 | 不保留 | 20 | workflow 的 `API_RESERVED_CONCURRENCY` |
| 有 token 的實測 | 有 | 沒有，部署後以 App 確認 | workflow |
| 終止保護 | 沒有 | 兩個 stack 都開啟 | `scripts/deploy-stack.sh` 與下面的第 3 步 |

### 第一次設定

**完成下面每一步之後，才能推送會觸發部署的分支**：GitHub 遇到不存在的 environment 時，會自動建立一個沒有保護的。

1. **GitHub 的 environment**：在 repo 的 Settings → Environments → New environment 建立兩個。
   - `backend-test`：Deployment branches and tags 選 Selected branches and tags，加入 `main`、`features/kmp-3.0.0` 與 `features/backend-*`。
   - `backend-production`：勾選 Required reviewers 並指定自己，不勾選 Prevent self-review，取消勾選 Allow administrators to bypass configured protection rules；分支只加入 `main` 與 `features/kmp-3.0.0`。
2. **OIDC 的身分格式**：改用含數字 ID 的格式，舊名稱被別人取用時也不能冒充。

   ```bash
   repo=<擁有者>/<repo>
   gh api --method PUT "repos/$repo/actions/oidc/customization/sub" \
     -F use_default=true -F use_immutable_subject=true
   ```

3. **AWS 的基礎設施**：以自己的 AWS 身分為每個環境各部署一次。GitHub 的 OIDC provider 要已經存在於帳戶內 (模板只引用它，它屬於帳戶內另一個專案的 stack，刪除它會讓後端無法部署，已上線的後端不受影響)。

   先定義部署的指令，之後修改 `bootstrap.yaml` 時也只需要這一段：

   ```bash
   repo=<擁有者>/<repo>
   # 部署身分只信任這個 repo；三項設定都符合才會印出開頭，沒有印出時先完成第 2 步
   expected=$(gh api "repos/$repo" --jq '"repo:\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"')
   prefix=$(gh api "repos/$repo/actions/oidc/customization/sub" | jq -er --arg expected "$expected" \
     'if .use_default == true and .use_immutable_subject == true and .sub_claim_prefix == $expected
      then .sub_claim_prefix else error("OIDC 的設定不符：\(.)") end') && echo "$prefix"

   deploy_bootstrap() {
     [[ -n $prefix ]] && aws cloudformation deploy --region ap-northeast-1 \
       --stack-name "buyledger-backend-bootstrap-$1" \
       --template-file apps/backend/infra/bootstrap.yaml \
       --capabilities CAPABILITY_NAMED_IAM \
       --parameter-overrides "Environment=$1" "GitHubSubjectPrefix=$prefix" \
       --tags Project=BuyLedger "Environment=$1" "${@:2}"
   }
   ```

   第一次設定時，接著部署兩個環境，並開啟正式環境的終止保護：

   ```bash
   deploy_bootstrap test
   deploy_bootstrap production
   aws cloudformation update-termination-protection --region ap-northeast-1 \
     --stack-name buyledger-backend-bootstrap-production --enable-termination-protection
   ```

   帳戶第一次使用 API Gateway 時，另外需要一個 AWS 定義的角色，建立 API 時通常會自動產生。查不到時先建立它，部署流程沒有這個權限：

   ```bash
   aws iam get-role --role-name AWSServiceRoleForAPIGateway >/dev/null \
     || aws iam create-service-linked-role --aws-service-name ops.apigateway.amazonaws.com
   ```

4. **警報的收件人**：在 AWS 主控台的 SNS → Topics 為 `buyledger-backend-test-alarms` 與 `buyledger-backend-production-alarms` 各建立一個 Email 訂閱，再點選確認信裡的連結。沒有已確認的收件人時，部署會失敗。
5. **secret**：在每個 environment 的 Environment secrets 輸入。不要放在 repository secrets，那裡任何 workflow 都讀得到，也不受核准限制。

   | 名稱 | `backend-test` | `backend-production` | 內容 |
   | --- | --- | --- | --- |
   | `AWS_DEPLOY_ROLE_ARN` | 必要 | 必要 | 第 3 步的輸出值 `DeployRoleArn`，兩個環境不同 |
   | `ANTHROPIC_API_KEY` | 必要 | 必要 | 兩個環境使用不同的 Key，正式的來自專用的工作區 |
   | `EXCHANGE_RATE_API_KEY` | 必要 | 必要 | 兩個環境可以相同 |
   | `FIREBASE_PROJECT_ID` | 必要 | 必要 | Firebase 專案 ID |
   | `FIREBASE_IOS_APP_ID` | 必要 | 必要 | iOS App 的 App ID，含有 `:ios:` |
   | `FIREBASE_ANDROID_APP_ID` | 選填 | 選填 | Android App 的 App ID，含有 `:android:` |
   | `SMOKE_APP_ID` | 必要 | **不可設定** | 部署測試專用的 App ID |
   | `SMOKE_DEBUG_TOKEN` | 必要 | 不使用 | 上面那個 App 的 debug token |
   | `SMOKE_FIREBASE_API_KEY` | 必要 | 不使用 | Firebase 的 Web API Key，換取 token 時使用 |

   - secret 的名稱只增不減，值可以更新：30 天內的舊部署仍可能重新執行，它需要原本的名稱。
   - `DeployRoleArn` 帶有帳號 ID，不要貼到公開的地方：

     ```bash
     aws cloudformation describe-stacks --region ap-northeast-1 \
       --stack-name buyledger-backend-bootstrap-test \
       --query "Stacks[0].Outputs[?OutputKey=='DeployRoleArn'].OutputValue" --output text
     ```

   - 部署測試專用的 App 在 Firebase 主控台另外新增，不可以和真正的 App 共用：Firebase 分不出 token 是不是用 debug token 換來的，共用時外流的 debug token 也能用在正式環境。debug token 在 Security → App Check → Apps → ⋮ → Manage debug tokens 建立。
   - **正式的 `ANTHROPIC_API_KEY` 會發給 App，也就可能被取出**。輸入之前先在 Anthropic 確認三件事，發放期間都要一直成立：工作區只給正式環境使用、設好每月花費上限與通知、選單以外的模型群組速率上限是 0。

正式環境的 `api` 函式保留 20 個並行數，帳戶的 Lambda 並行上限要先提高到 1,000，否則部署會失敗。

第一次部署測試或正式環境時，可能收到一封「匯率更新連續 3 個排程週期沒有執行」的警報，因為建立當下還沒有任何執行紀錄。正式環境幾分鐘內恢復；測試環境的這個警報每小時才評估一次，要 1 至 2 小時。恢復時不會另外寄信，在 CloudWatch 的 Alarms 查看狀態。

### 查詢 API 的主機名稱

App 的建置設定需要它，只填主機名稱，不含 `https://`。兩個環境的都在 bootstrap 部署後就固定，不要貼到公開的地方：

```bash
aws cloudformation describe-stacks --region ap-northeast-1 \
  --stack-name buyledger-backend-bootstrap-test \
  --query "Stacks[0].Outputs[?OutputKey=='ApiEndpoint'].OutputValue" --output text | sed 's#^https://##'
```

測試環境的 bootstrap stack 沒有終止保護，刪除後重建會換成新的主機名稱，使用它的 Debug build 要跟著改。

### 修改 `bootstrap.yaml` (尚未演練)

部署流程不會套用這份模板的改動，要由開發者部署。以下情況需要重新部署：

- 模板有改動。`scripts/` 或 `service.yaml` 需要新的內容時，把模板的輸出值 `Version` 與 `scripts/bootstrap-outputs.sh` 的 `required_version` 一起加 1，部署流程才會擋下還沒更新的環境。
- repo 改名或移轉。身分的開頭含有名稱，在那之前部署會停在取得 AWS 身分的步驟。

**輸出值、權限與資源只增不減**：30 天內的舊部署仍可能重新執行，它需要舊的內容。要移除時分兩次改：先讓程式與流程不再使用，30 天後才從模板移除。`FunctionBoundary` 是函式權限的上限，縮小它會立刻影響執行中的正式環境。

順序是先測試環境，部署流程在測試環境通過後才輪到正式環境，最後才核准正式部署：

1. 執行第一次設定第 3 步的第一段，定義 `deploy_bootstrap`，再執行 `deploy_bootstrap test`。
2. 測試環境的部署通過後，執行 `deploy_bootstrap production --no-execute-changeset`，只建立變更集。
3. 在印出的 `describe-change-set` 指令後面加上下面的選項，確認之後才執行 `deploy_bootstrap production`：

   ```bash
   --region ap-northeast-1 --output table \
     --query "Changes[].ResourceChange.[Action,LogicalResourceId,Replacement]"
   ```

   - `Api` 與 `AlarmTopic` 不可以是 `Remove`，`Replacement` 也不可以是 `True` 或 `Conditional`。
   - `FunctionBoundary` 有改動時，確認正式環境目前的函式仍有它需要的權限。
4. 確認兩個環境的內容都和這份模板相同，沒有輸出代表相同。忘了部署其中一個時，沒有加 `Version` 的改動不會被部署流程發現：

   ```bash
   for name in test production; do
     diff -B <(grep -v '^ *#' apps/backend/infra/bootstrap.yaml) \
       <(aws cloudformation get-template --region ap-northeast-1 --template-stage Original \
         --stack-name "buyledger-backend-bootstrap-$name" --query TemplateBody --output text | grep -v '^ *#')
   done
   ```

   CloudFormation 不保留註解裡的中文，所以先去掉註解。

### 操作

標題寫著「尚未演練」的步驟是依設計寫成的，還沒有實際執行過。其餘的只在測試環境執行過，正式環境特有的核准與祖先檢查、停用舊的 Key 都還沒有實際做過。

**同一時間只有一個正式部署在等待核准**：它會擋住較新的部署與回復，所以要部署別的版本時，先拒絕 (Reject) 或取消舊的那一個。沒有處理的核准在 30 天後失敗。

#### 重新執行一個環境的部署

1. 找出那個環境目前的提交：

   ```bash
   aws cloudformation describe-stacks --region ap-northeast-1 \
     --stack-name buyledger-backend-production \
     --query "Stacks[0].Outputs[?OutputKey=='Commit'].OutputValue" --output text
   ```

2. 在 GitHub 的 Actions → Backend Deploy 打開**這個提交**的那一次。選到較舊而且成功過的部署，會變成回復。
3. 那一次還在執行或等待核准時不能重新執行，先核准或拒絕，等它結束。
4. 在 `Deploy Production` (或 `Deploy Test`) 這個 job 選 Re-run job，只重新執行它；正式環境接著要核准。重新執行 `Deploy Test` 之後，正式部署會再次等待核准，不需要時拒絕。

只能重新執行 30 天內的部署。超過時，改以只修改 `service.yaml` 註解的 PR 觸發。environment secrets 在 job 開始時才讀取，所以重新執行會用到更新後的值。

#### 停用舊的 Key 之前

iOS App 目前也內建 Anthropic 與 ExchangeRate-API 的 Key，可能和後端用的是同一把。停用之後，已安裝的 App 會立刻失去 AI 摘要，或匯率與幣別清單。

要停用的 Key 也在 App 內時，依 [`apps/ios/README.md`](../ios/README.md) 的「撤換金鑰」同時換掉 App 內的，使用中的裝置都裝了新的 build，才停用舊的。只有疑似外洩時不等這一步。

#### 撤換 Anthropic Key

兩個環境使用不同的 Key，以下只處理要換 Key 的那個環境：

1. 在 Anthropic 建立新的 Key，更新那個環境的 `ANTHROPIC_API_KEY`，並確認更新時間是剛才：

   ```bash
   gh api "repos/<擁有者>/<repo>/environments/backend-production/secrets" \
     --jq '.secrets[] | [.name, .updated_at] | @tsv'
   ```

2. 重新執行那個環境的部署。
3. 確認**那個環境的 job 成功**，而且它自己的摘要同時寫明「供應商已接受」與「兩把 Key 已寫入這個環境」。「供應商已接受」在寫入之前就會出現，另一個環境的摘要也不算數。寫的是還沒有驗證時，先不要停用舊的 Key，之後再重新執行一次。
4. 24 小時後停用舊的 Key，因為 App 每天向後端更新一次。先確認「停用舊的 Key 之前」的條件。

#### 撤換 ExchangeRate-API Key (尚未演練)

更新兩個環境的 `EXCHANGE_RATE_API_KEY`，再重新執行兩個環境的部署。兩個 job 都成功，而且摘要都寫明「Key 已驗證」之後，才停用舊的 Key。先確認「停用舊的 Key 之前」的條件。

還沒有確認 ExchangeRate-API 的後台能不能同時保留兩把 Key。產生新的就會撤銷舊的時，更換後立刻更新兩個環境並重新部署；期間後端仍以已存的匯率回應，直接查詢供應商的舊版 App 會失敗。

#### Key 疑似外洩 (尚未演練)

先停用舊的 Key，再依上面的步驟換新，不必等 24 小時。期間 AI 摘要會失敗，換好之後 App 會自動重新取一次；匯率則沿用已存的資料。App 內建同一把 Key 時，已安裝的 App 要換成新的 build 才會恢復。

#### 停止發放 Anthropic Key (尚未演練)

在 Anthropic 停用正式的 Key，對已經在裝置上的 Key 也有效。刪除 AWS 的 secret 沒有立即的效果，執行中的後端會沿用記憶體內的 Key。

停用期間正式環境不能部署也不能回復，因為部署會先確認供應商接受 Key。先恢復可以發放的條件 (第 5 步的三件事)，再啟用原本的 Key 或換上新的。

#### 停用整個後端

先查出目前的保留並行數並記下來，再把它設為 0：

```bash
function=buyledger-backend-production-api
aws lambda get-function-concurrency --region ap-northeast-1 --function-name "$function"
aws lambda put-function-concurrency --region ap-northeast-1 --function-name "$function" \
  --reserved-concurrent-executions 0
```

恢復時，原本有數字的 (正式環境是 20) 以同一個指令設回那個數字；原本沒有輸出的 (測試環境，或正式環境決定先不保留) 要移除這項設定。重新部署不會恢復它：

```bash
aws lambda delete-function-concurrency --region ap-northeast-1 --function-name "$function"
```

停用與恢復都在幾秒內生效。停用期間四條路由由 API Gateway 回 503，後端錯誤的警報會在幾分鐘後寄出，屬於正常。

停用期間不要核准部署：冒煙測試會失敗，也可能把並行數改回來。已經核准時，部署結束後再查一次目前的值。

#### 回復到較舊的版本

回復會一起換回舊的程式、`service.yaml`、腳本與 workflow，但讀到的是現在的 secret、environment 保護與 bootstrap stack。

1. 比對兩個版本：

   ```bash
   git diff <舊的提交> <目前的提交> -- shared/backend-contract/ apps/backend/infra/ \
     apps/backend/scripts/bootstrap-outputs.sh apps/backend/scripts/firebase-app-ids.sh \
     .github/workflows/backend-deploy.yml
   ```

   - 會少掉已安裝的 App 依賴的東西時不可以回復，改以新的提交修正：路由、欄位、接受的 App，或 `service.yaml` 內 App 用到的資源。
   - 舊的版本需要的 secret 現在都要還有，名稱也沒有改過。
   - 那個版本之後曾經替 environment 新增允許的分支時，舊的保護檢查會擋下它，改以還原的 PR 部署。
   - 舊的版本需要的 bootstrap 輸出值與權限，現在的 `bootstrap.yaml` 都要還有。
2. 打開那個版本**成功部署過正式環境**的那一次，在 `Deploy Production` 選 Re-run job 並核准。沒有成功過的會被擋下，包含更新 stack 之後才失敗的。
   - 正式環境目前就停在那個失敗的版本時不算回復：修正原因後可以重新執行同一個 job。
3. 超過 30 天時不能重新執行，改以還原的 PR 部署。

#### 重建測試環境

測試環境的服務 stack 可以整個刪除再部署，主機名稱不變，Key 與匯率由部署重新寫入。重建期間四條路由回 404，函式的 log 也會一起刪除：

```bash
aws cloudformation delete-stack --region ap-northeast-1 --stack-name buyledger-backend-test
aws cloudformation wait stack-delete-complete --region ap-northeast-1 --stack-name buyledger-backend-test
```

刪除完成後，重新執行最新一次部署的 `Deploy Test`。正式環境不要這樣做，它的 stack 有終止保護。

#### 正式環境部署後 (尚未演練)

以已安裝的 App 開啟「更多」分頁的「匯率」，確認顯示更新時間。正式環境的實測不帶 token，看不出 App 的請求能不能通過驗證。

### 常見的失敗

| 訊息 | 處理 |
| --- | --- |
| `查不到 environment …`、`沒有核准者`、`允許管理員略過核准`、`沒有以名稱限制可以部署的分支`、`允許了不該部署的分支或標籤` | 補上第 1 步的設定後重新執行 |
| `這些設定沒有值，或含有空白` | 重新輸入列出的 secret |
| `Anthropic 不接受 ANTHROPIC_API_KEY` | Key 打錯或已停用，重新輸入後重新執行。刻意停用時不要重新輸入，見「停止發放 Anthropic Key」 |
| 停在 Assume the deployment role | `AWS_DEPLOY_ROLE_ARN` 不對，或 repo 改過名稱。改名後重新部署兩個環境的 `bootstrap.yaml` |
| `… 是舊的版本`、`… 沒有 …`，並請你重新部署 `infra/bootstrap.yaml` | 依「修改 `bootstrap.yaml`」重新部署 |
| `… 環境的警報沒有人收到` | 執行第 4 步 |
| `目前的提交 … 不在 … 的歷史內` | 正式環境已有這次部署沒有的改動，先以 merge commit 把它合併進來。squash 與 rebase 會產生不同的提交，仍會被擋下 |
| `第一次建立就失敗時，要先刪除這個 stack` | 到 CloudFormation 主控台看原因，刪除狀態是 `ROLLBACK_COMPLETE` 的服務 stack 後重新執行。主機名稱不會改變 |
| 測試環境停在較舊的提交 | 部署依建置完成的先後排隊，兩次推送相隔很近時，較舊的可能後部署。重新執行最新那一次的 `Deploy Test` |
| stack 的狀態是 `UPDATE_ROLLBACK_FAILED` | 在 CloudFormation 主控台排除原因後選擇 Continue update rollback。不要刪除正式環境的 stack |
| `匯率更新失敗` 且分類是 `key-rejected` | ExchangeRate-API 的 Key 不對，重新輸入後重新執行 |
| 正式部署的狀態是 cancelled，或 `Canceling since a higher priority waiting request … exists` | 正式環境只保留最後排進來的一個，不一定是最新的提交。取消的那一次有較新的改動時，重新執行它的 `Deploy Production` |

## 修改模型選單

改 `internal/aimodels/models.json` 後重新部署，App 不需要更新。順序就是顯示順序，`defaultModel` 一定要在同一個供應商的 `models` 內。加入模型之前，先確認它能在 App 的時限內完成摘要。

## 持續整合

`.github/workflows/ci.yml` 的 `backend-tests` job 在 Linux 檢查格式、`go vet`、所有測試、arm64 編譯、部署腳本 (`shellcheck`) 與模板 (`cfn-lint`)。只在改到 `apps/backend/`、`shared/backend-contract/` 或 `.github/` 的 Markdown 以外的檔案時執行，不使用 repository secret。
