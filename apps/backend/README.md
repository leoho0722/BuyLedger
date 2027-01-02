# BuyLedger 後端

App 使用的後端服務，以 Go 撰寫，在 AWS Lambda 執行。它提供匯率、幣別清單、AI 摘要的模型選單，以及加密後的 AI 摘要憑證；帳本資料不經過這裡。

和 App 之間的路由、欄位、錯誤代碼與加密方式見 [`shared/backend-contract/README.md`](../../shared/backend-contract/README.md)，AI 協作的硬規則見 [`CLAUDE.md`](CLAUDE.md)。

## 開發與測試

只需要 Go，版本見 `go.mod`；本機的 Go 版本較舊時，`go` 指令會自動下載指定的版本。所有測試都在本機執行，AWS、Firebase、匯率與 AI 供應商以假端點取代，不需要任何帳號或 Key。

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
    ├── accesstoken/         # 以函式的 AWS 身分向 Anthropic 換取短效 token，並保留在記憶體
    ├── providerprobe/       # 以 token 讀取 AI 供應商的模型清單，確認供應商接受它
    ├── credential/          # 把憑證加密給提出請求的 App
    ├── secret/              # 讀取 Secrets Manager 的匯率 Key
    ├── failure/             # 可以寫進 log 的失敗分類
    ├── lambdaenv/           # 兩個函式共用的啟動設定：環境變數與 log 格式
    └── contracttest/、appchecktest/、awstest/、providertest/、templatetest/   # 只給測試使用：契約樣本、假的公鑰端點、假的 AWS 端點、假的 AI 供應商、部署模板
```

功能套件互不引用，由 `cmd/` 內的 `wiring.go` 組裝。

## 環境變數

缺少任何一項，或內容含有空白時，函式拒絕啟動，log 會指出名稱。

| 名稱 | `api` | `refresh-rates` | 內容 |
| --- | --- | --- | --- |
| `RATES_TABLE` | 必要 | 必要 | 存匯率與幣別清單的 DynamoDB 資料表名稱，分割鍵是字串 `id` |
| `ANTHROPIC_FEDERATION_RULE_ID` | 必要 | 不使用 | 換取 token 時使用的 federation rule 識別碼 |
| `ANTHROPIC_ORGANIZATION_ID` | 必要 | 不使用 | Anthropic 的組織識別碼 |
| `FIREBASE_PROJECT_ID` | 必要 | 不使用 | 驗證 App Check token 的 Firebase 專案 ID |
| `FIREBASE_APP_IDS` | 必要 | 不使用 | 允許的 Firebase App ID，以逗號分隔，不留空白 |
| `EXCHANGE_RATE_SECRET_ID` | 不使用 | 必要 | ExchangeRate-API Key 在 Secrets Manager 的名稱或 ARN |

Secret 的內容就是 Key 本身，不是 JSON，不含空白與換行。

## 更新匯率的執行方式與結果

排程以 `{}` 執行：資料還沒到期就不查詢供應商。以 `{"force": true}` 執行時一定查詢供應商，用來確認剛換上的 Key 能用。需要查詢供應商的每次執行都重新讀取一次 Key，不在記憶體保留；讀不到時這次執行以失敗結束。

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

## 發給 App 的 AI 摘要憑證

後端沒有 Anthropic 的 Key。`api` 函式以自己的 AWS 身分取得一張 30 分鐘的 JWT，向 Anthropic 換取 1 小時的 token，加密後發給 App：

- token 保留在函式的記憶體，剩不到 30 分鐘時才換新的，所以多台裝置會收到同一個。
- 換不到新的時繼續發放目前的，直到剩不到 5 分鐘，之後回 503。失敗後 30 秒內不再嘗試。
- Anthropic 以 federation rule 決定哪個 AWS 角色可以換 token、token 屬於哪個工作區。

直接以 `{"check":"ai-credential"}` 執行 `api` 函式時，它重新換一個 token 並確認 Anthropic 接受，不影響正在發放的那一個。App 的請求經過 API Gateway，碰不到這項檢查。結果是 `{"status":"ok"}`，或 `{"status":"failed","category":"<分類>"}`，分類與處理方式見「AI 供應商的憑證檢查失敗」。

## Log

每行一筆 JSON。執行期間的每一筆都有 `requestId`，和 Lambda 平台自己的紀錄 (例如逾時) 相同。

| `message` | 意義與欄位 |
| --- | --- |
| `request` | App 的一個請求：`gatewayRequestId` (和 App 收到的 `apigw-requestid` 標頭相同)、`route`、`status`、`durationMs`，通過驗證時有 `platform`，失敗時有 `errorCode` 與 `category` |
| `refresh` | 匯率更新的一項資料：`item`、`forced`、`outcome`、`updatedAt` (目前資料的時間)，失敗時有 `category` 與 `cause` |
| `startup failed` | 設定不完整所以沒有啟動，`reason` 指出原因 |
| `access token exchange failed` | 換不到新的 AI 摘要 token，`category` 是原因。記憶體內的還能用時請求仍是 200，**只有這裡看得出來** |
| `ai credential check failed` | 部署流程的檢查失敗，`category` 是原因。不計入警報，部署會自己失敗 |
| `app check key reload failed, using previous keys` | 下載不到新的驗證公鑰。Firebase 剛好更換簽章金鑰時，真的 App 也會被拒絕 |
| `unusable rates skipped` | 供應商給了不能用的匯率，`currencies` 是略過的幣別 |
| `malformed stored data ignored` | 已存的資料損壞，這次執行會查詢並覆寫 |

`errorCode` 是 `credential_unavailable` 時，`category` 是 `no-token` (沒有 token 可以發放) 或 `token-expiring` (記憶體內的剩不到 5 分鐘)。換不到新 token 的原因在同一個執行個體、30 秒內較早的那筆 `access token exchange failed`。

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
| 觸發 | HTTP API，payload 格式 2.0，四條路由的寫法見 `internal/httpapi/handler.go` 的 `route`；部署流程另外直接執行，內容是 `{"check":"ai-credential"}` | 排程，內容是 `{}` |
| 逾時 | 至少 12 秒，並小於 App 的 15 秒：下載公鑰與換取 token 各最多 5 秒 | 至少 50 秒：每個基準幣別最多 20 秒，讀取 Key 5 秒，幣別清單 20 秒 |
| AWS 權限 | `dynamodb:GetItem`、`sts:GetWebIdentityToken` (只限 Anthropic 一個對象，期限最長 1,800 秒)，不能讀取任何 secret | `dynamodb:GetItem`、`dynamodb:PutItem`、讀取 ExchangeRate-API 的 secret |

逾時設得太短時，函式會直接被終止：App 收不到契約格式的錯誤，更新匯率也不會留下失敗的報告。

## 部署

`.github/workflows/backend-deploy.yml` 在 `main`、`features/kmp-3.0.0` 與 `features/backend-*` 有後端的改動時執行，改動只有 Markdown 時不執行：

1. 確認兩個 GitHub environment 的保護還在，編譯一次，兩個環境使用同一份執行檔。
2. 部署測試環境，寫入匯率的 Key 並更新一次匯率，確認換得到 AI 供應商的 token，再實測四條路由。
3. `main` 與 `features/kmp-3.0.0` 接著等待開發者在 GitHub 核准，核准後才部署正式環境。

任何一步失敗，整個部署就失敗。AI 供應商的憑證檢查失敗時仍會執行冒煙測試，摘要分別寫出兩者的結果；其他步驟失敗時停在那裡。更新 stack 之前先檢查設定、匯率的 Key、bootstrap 的版本、警報的收件人與正式環境目前的提交，這些檢查失敗時環境完全沒有改變。log 是公開的，所以只寫出步驟、資源的名稱與錯誤代碼；stack 更新失敗的原因要到 AWS 主控台的 CloudFormation 查看那個 stack 的事件與變更集。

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
| Anthropic 的工作區、service account 與規則 | 測試專用 | 正式專用 | Anthropic 主控台，規則的識別碼在 environment secrets |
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
5. **AWS 的對外身分**：允許這個帳戶簽發 JWT，並查出帳戶專屬的 issuer 網址。它對整個帳戶生效，只需要做一次；網址不要貼到公開的地方：

   ```bash
   aws iam enable-outbound-web-identity-federation
   aws iam get-outbound-web-identity-federation-info
   ```

6. **Anthropic**：需要組織的 admin 角色。每個環境各做一次。issuer 兩個環境共用，名稱在組織內不能重複，所以第二個環境的做法不同。
   1. 建立只給這個環境使用的工作區，並確認三件事，發放期間都要一直成立：**工作區沒有其他用途、設好每月花費上限與通知、選單以外的模型群組速率上限是 0**。token 會發給 App，也就可能被取出，能用掉多少由這三件事限制。速率上限約 1 小時後才生效。
   2. 建立這個環境專用的 service account 與規則，名稱都用 `buyledger-backend-<環境>`。service account 只加入這個環境的工作區，角色是 Workspace Developer。
      - **還沒有登記 issuer 時**：在 Workload identity 頁面選 Connect workload → AWS，精靈會一次建立 issuer (第 5 步的網址)、service account (選新增) 與規則。要求確認的兩件事都勾選：帳戶已啟用對外身分 (第 5 步)、角色已附加設定指南的政策 (`bootstrap.yaml` 與 `service.yaml` 已包含)。權限與對象在進階選項裡，要展開才看得到。
      - **已經登記時** (第二個環境，或重建規則)：不用精靈。先在 Service accounts (服務帳戶) 頁面建立 service account，再到 Workload identity (工作負載身分) 頁面的「規則」分頁選「新增規則」，issuer (簽發者) 選已登記的那一個。重建規則時沿用原本的 service account，不必再建立。
   3. 規則的每一欄都照下表填，不要沿用畫面預填的值。兩種做法預填的權限都是 `workspace:developer`；精靈預填的期限是 600 秒；「新增規則」預填的工作區是預設工作區，對象是空的，標成選填也要填：

      | 欄位 | 值 |
      | --- | --- |
      | 對象 (`audience`) | `https://api.anthropic.com` |
      | 身分 (`subject_prefix`) | `arn:aws:iam::<AccountId>:role/buyledger-backend-<環境>-api`，結尾不加 `*`，加了會變成只比對開頭 |
      | 權限 (`oauth_scope`) | `workspace:inference` |
      | 期限 (`token_lifetime_seconds`) | `3600` |
      | 工作區 | 這個環境的工作區，只選一個。不可以選組織的預設工作區：每個 service account 都自動屬於它，暫停會沒有作用 |
      | service account | 上面建立的那一個 |

   4. 使用精靈時，最後會等待第一次換發，最多 15 分鐘。還沒部署時一定等不到，可以直接離開，建立的東西都會保留。
   5. 記下規則的識別碼 (`fdrl_` 開頭)，下一步要輸入。
   6. 再逐項核對一次規則，尤其是工作區：綁錯工作區時照樣換得到 token，部署的檢查看不出來，但花費上限不會生效。
   7. 確認 service account 已加入這個環境的工作區，沒有時手動加入，否則換不到 token。
7. **secret**：在每個 environment 的 Environment secrets 輸入。不要放在 repository secrets，那裡任何 workflow 都讀得到，也不受核准限制。

   | 名稱 | `backend-test` | `backend-production` | 內容 |
   | --- | --- | --- | --- |
   | `AWS_DEPLOY_ROLE_ARN` | 必要 | 必要 | 第 3 步的輸出值 `DeployRoleArn`，兩個環境不同 |
   | `ANTHROPIC_FEDERATION_RULE_ID` | 必要 | 必要 | 第 6 步的規則識別碼，開頭是 `fdrl_`，兩個環境不同 |
   | `ANTHROPIC_ORGANIZATION_ID` | 必要 | 必要 | Anthropic 主控台 Organization 頁面的組織識別碼 |
   | `EXCHANGE_RATE_API_KEY` | 必要 | 必要 | 兩個環境可以相同 |
   | `FIREBASE_PROJECT_ID` | 必要 | 必要 | Firebase 專案 ID |
   | `FIREBASE_IOS_APP_ID` | 必要 | 必要 | iOS App 的 App ID，含有 `:ios:` |
   | `FIREBASE_ANDROID_APP_ID` | 選填 | 選填 | Android App 的 App ID，含有 `:android:` |
   | `SMOKE_APP_ID` | 必要 | **不可設定** | 部署測試專用的 App ID |
   | `SMOKE_DEBUG_TOKEN` | 必要 | 不使用 | 上面那個 App 的 debug token |
   | `SMOKE_FIREBASE_API_KEY` | 必要 | 不使用 | Firebase 的 Web API Key，換取 token 時使用 |

   - secret 的名稱只增不減，值可以更新：30 天內的舊部署仍可能重新執行，它需要原本的名稱。唯一的例外是 `ANTHROPIC_API_KEY`：後端已經不使用 Anthropic 的 Key，留著只會多一把可能外洩的 Key。需要它的舊部署重新執行時，會在更新 stack 之前失敗。
   - Anthropic 的識別碼不是密碼，但會指出是哪個組織，不要貼到公開的地方。
   - `DeployRoleArn` 帶有帳號 ID，不要貼到公開的地方：

     ```bash
     aws cloudformation describe-stacks --region ap-northeast-1 \
       --stack-name buyledger-backend-bootstrap-test \
       --query "Stacks[0].Outputs[?OutputKey=='DeployRoleArn'].OutputValue" --output text
     ```

   - 部署測試專用的 App 在 Firebase 主控台另外新增，不可以和真正的 App 共用：Firebase 分不出 token 是不是用 debug token 換來的，共用時外流的 debug token 也能用在正式環境。debug token 在 Security → App Check → Apps → ⋮ → Manage debug tokens 建立。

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

寫著「尚未演練」的步驟是依設計寫成的，還沒有實際執行過。其餘的都在測試環境執行過，正式環境只做過第一次的核准與部署，以及部署後以 App 查詢匯率、產生 AI 摘要，並確認用量記在正式環境的工作區。停用舊的 Key 在兩個環境都還沒有實際做過。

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

先確認還有沒有 App 直接使用這把 Key：

- **改用後端的 App 不含 Key**，後端換成新的之後不受影響。
- **內建同一把 Key 的 iOS App (3.0.0 (427) 與更早) 都已經不存在**，停用時不必等它們；現有的 3.0.0 (430)、(431)、(432) 都改用後端。之後要重新上傳 2.7.0 時 (見 [`apps/ios/README.md`](../ios/README.md) 的「回退用的 build」)，改填新的 Key。

#### 撤換 ExchangeRate-API Key (尚未演練)

1. 更新兩個環境的 `EXCHANGE_RATE_API_KEY`，並確認更新時間是剛才：

   ```bash
   gh api "repos/<擁有者>/<repo>/environments/backend-production/secrets" \
     --jq '.secrets[] | [.name, .updated_at] | @tsv'
   ```

2. 重新執行兩個環境的部署。
3. 兩個 job 都成功，而且各自的摘要都寫明「Key 已寫入這個環境」與「Key 已驗證」之後，才停用舊的 Key。寫的是還沒有驗證時，先不要停用，之後再重新執行一次。先確認「停用舊的 Key 之前」的條件。

還沒有確認 ExchangeRate-API 的後台能不能同時保留兩把 Key。產生新的就會撤銷舊的時，更換後立刻更新兩個環境並重新部署；期間後端仍以已存的匯率回應。

#### ExchangeRate-API Key 疑似外洩 (尚未演練)

先停用舊的 Key，再依上面的步驟換新，不必等新的通過驗證。期間後端沿用已存的匯率，改用後端的 App 不受影響。內建同一把 Key 的舊版 App 都已經不存在，不必處理。

#### AI 摘要的 token 疑似外洩

單一 token 不必處理：它最多 1 小時後失效，過期後 Anthropic 一律回 401，到期前開始的請求仍會完成；而且它只能呼叫模型，用量受工作區的花費與速率上限限制。

懷疑有人不經過 App 持續取得 token 時，暫停發放。

#### 暫停或停用 AI 摘要的憑證

第一次設定第 6 步的三件事有任何一件不成立時，也要立刻暫停。

| 情況 | 做法 | 恢復 |
| --- | --- | --- |
| 暫停 | 在 Anthropic 主控台的 Service accounts 頁面 (`platform.claude.com/keys/service-accounts`) 點選這個環境的帳戶，在工作區清單那一列的選單選「從工作區移除」 | 確認三件事都成立後，在同一頁選「新增至工作區」，角色選 Workspace Developer，不必部署。暫停期間部署過時 (尚未演練)，另外重新執行最後那一次，它成功之後才能回復到那個版本 |
| 永久停用 (尚未演練) | 在 Anthropic 封存這個環境的規則 | 依第一次設定第 6 步「已經登記時」的做法建立新的規則，更新 `ANTHROPIC_FEDERATION_RULE_ID`，再重新部署 |

- 移出工作區後，已發出的 token 約 1 至 2 分鐘內就會被 Anthropic 以 403 拒絕；加回後約 1 分鐘恢復，還沒到期的 token 也能繼續使用。主控台的說明寫已發出的 token 在到期前仍有效，所以確定全部失效的時間以移出後 1 小時為準。
- 後端最慢約 30 分鐘後才會發現：在那之前它照常發放記憶體內的 token，App 從 Anthropic 得到 403。之後每次換發都以 `exchange-rejected` 失敗，1 小時內第三次失敗時寄出警報，屬於正常；記憶體內的 token 剩不到 5 分鐘時改回 503，之後 5 分鐘內有 5 次以上時，後端錯誤的警報也會寄出，同樣屬於正常。
- 期間 AI 摘要會失敗，匯率與帳本不受影響。在 App 設定自己金鑰的使用者仍可使用：他們的金鑰直接送到 Anthropic，不經過後端。
- 花費上限涵蓋這種 token，但不當成停用方式：它只接受整數，最低 US$1，達到上限的回應與多久生效還沒有實測。
- 期間部署的結果如下，部署最後失敗不代表新版沒有上線。還沒有在暫停期間實際部署過，測試環境的結果是以填錯規則識別碼的部署確認的，「不會出現核准」由 workflow 的設定與測試確認，正式環境的結果依兩個環境共用的步驟推得：

| 暫停的環境 | 測試環境的部署 | 正式環境的部署 |
| --- | --- | --- |
| 正式 | 不受影響 | 新版會上線，匯率也會更新，最後以 `exchange-rejected` 失敗 |
| 測試 | 新版會上線，最後失敗 | 不會出現核准，要先恢復測試環境 |

#### AI 供應商的憑證檢查失敗

部署的摘要與 `api` 函式的 log 都有分類。這時新版已經上線，重新執行舊的部署讀的是同一份設定，救不回來：修正原因之後，重新執行這次的部署。

| 分類 | 處理 |
| --- | --- |
| `exchange-rejected` | 刻意暫停時屬於正常，不要改設定。其他情況到 Anthropic 的 Workload identity 頁面查看 authentication history：`match_subject_prefix` 是規則的身分和函式的角色不符，先確認 `ANTHROPIC_FEDERATION_RULE_ID` 沒有填成另一個環境的，改過 `ApiRole` 的名稱時才建立新的規則；service account 沒有加入規則的工作區時也換不到；完全沒有紀錄時，通常是 `ANTHROPIC_FEDERATION_RULE_ID` 不存在，或 `ANTHROPIC_ORGANIZATION_ID` 填錯 |
| `wrong-scope`、`short-lifetime` | 規則的權限或期限和第一次設定第 6 步的表不同。規則已經設成 3600 仍出現 `short-lifetime` 時，是 JWT 的期限太短，從程式查起 |
| `credential-rejected` | 換得到 token，但 Anthropic 不接受它。確認規則的工作區，以及 service account 還在這個工作區 |
| `federation-disabled` | 執行第一次設定的第 5 步 |
| `access-denied` | 函式的角色不能簽發 JWT。確認 `bootstrap.yaml` 已部署最新的版本 |
| `session-too-short` | 函式的 AWS 憑證剩不到 30 分鐘，重新執行一次。實測時剛啟動的執行個體約有 12 小時，之後等速遞減，正常情況不會發生。一再發生時要縮短 JWT 的期限：token 的期限最多是它的兩倍，所以規則的期限、更新的門檻與檢查要求的 3,500 秒也要一起縮短，先修改規格再改程式與 `ApiRole`。`FunctionBoundary` 維持原值，它也套用在執行中的舊版 |
| `malformed-token`、`aws-…`、`panic`、`unknown`、`internal` | 程式的問題或 Anthropic 改了格式，從 log 與程式查起 |
| `無法判斷` | 函式逾時或沒有正常回應，看 `api` 函式的 log |
| `cloud-unavailable`、`exchange-unavailable`、`provider-unavailable`、`timeout`、`unreachable` | AWS 或 Anthropic 暫時不能用，部署照常成功，摘要寫明**還沒有驗證**。之後重新執行一次來確認 |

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

#### 正式環境部署後

以已安裝的 App 開啟「更多」分頁的「匯率」，確認顯示更新時間。正式環境的實測不帶 token，看不出 App 的請求能不能通過驗證。

第一次產生 AI 摘要之後，在 Anthropic 確認用量記在正式環境的工作區。

### 常見的失敗

| 訊息 | 處理 |
| --- | --- |
| `查不到 environment …`、`沒有核准者`、`允許管理員略過核准`、`沒有以名稱限制可以部署的分支`、`允許了不該部署的分支或標籤` | 補上第 1 步的設定後重新執行 |
| `這些設定沒有值，或格式不對` | 重新輸入列出的 secret。常見原因是填到別的欄位，或複製時帶到看不見的空白 |
| `AI 供應商的憑證檢查失敗` | 見「AI 供應商的憑證檢查失敗」 |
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
