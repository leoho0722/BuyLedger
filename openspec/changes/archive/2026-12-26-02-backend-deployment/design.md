## Context

- `01-backend-service` 提供兩個 Go 執行檔 (`api`、`refresh-rates`) 與契約，沒有任何雲端資源。
- 使用者的決定 (2026-12-24)：API Key 在部署時由 GitHub 的 secrets 上傳到 AWS Secrets Manager；沿用現有 AWS 帳戶，並先申請提高 Lambda 並行上限，避免被帳戶內另一個專案的長時間任務占滿。2026-12-25 另決定：自訂網域現在不決定，準備上架前再詢問一次。
- 帳戶現況 (2026-12-24 以唯讀指令查詢)：`ap-northeast-1` 的 Lambda 並行上限是 10 (AWS 預設是 1,000)；帳戶內已有 GitHub 的 OIDC provider，屬於別的專案的 stack；沒有任何 BuyLedger 的資源。
- GitHub 現況 (2026-12-24 查詢)：公開 repo，沒有 environment；OIDC 仍使用只含名稱的 subject。
- 外部事實 (2026-12-24 查官方文件)：
  - GitHub：公開 repo 在免費方案可以使用 environment secrets、限制部署分支與指定核准者；核准前 job 讀不到 environment secrets；**workflow 引用不存在的 environment 時會自動建立一個沒有保護規則的 environment**；`workflow_dispatch` 只在 workflow 檔已在預設分支時可用；重新執行限 30 天內，使用原本的提交；environment secrets 在引用它的 job 開始時讀取，所以重新執行會用到更新後的值 (2026-12-25 查 Secrets reference)。
  - Lambda：保留並行數之後，帳戶至少要留 100 給其他函式，所以上限提高前不能設定；保留並行同時是保證與上限；非同步呼叫失敗後預設再試 2 次，可以設成 0。
  - API Gateway：節流是盡力而為的目標值，不保證精確；文件沒有寫明預設節流是各路由分開或合併計算。HTTP API 不支援 AWS WAF、依用戶端限流、API key、資源政策與回應串流 (2026-12-25 查)；支援區域型自訂網域，憑證用同區域的 ACM。
  - CloudFormation (2026-12-25 查)：路由與 stage 的 `ApiId` 改變時會重建；更新時沒有傳入的參數沿用上一次的值，改模板的預設值不會生效；只有輸出值不同時，疑難排解文件說可能不算更新，資源的 `Metadata` 不同則一定算。
  - GitHub (2026-12-25 查)：`run_attempt` 計算整個 run 的次數，不是單一 job 的次數；含數字 ID 的 OIDC subject 仍帶有擁有者與 repo 的名稱，改名或移轉後會變；同一個 concurrency group 預設只保留最後排進來的一個，不看提交的新舊，`queue: max` 則依序保留最多 100 個。
  - Secrets Manager：不要持續以高於每 10 分鐘一次的頻率寫入新值。
- 東京區單價 (2026-12-24 取自 AWS 公開價目表)：HTTP API 每百萬次 US$1.29、Lambda (arm64) 每百萬次 US$0.20 加每 GB 秒 US$0.0000133334、DynamoDB 每百萬次讀取 US$0.1425、log 每 GB US$0.76、secret 每個每月 US$0.40、警報每個每月 US$0.10、自訂指標每個每月 US$0.30。

## Goals / Non-Goals

**Goals:**

- 從一次合併到正式環境更新，除了使用者的一次核准之外沒有人工步驟。
- Key 只存在 GitHub environment secrets 與 Secrets Manager，兩把 Key 都能在不出 App 新版的情況下撤換。
- 請求量、AI 費用與故障都有上限或通知。

**Non-Goals:**

- 改變後端的契約或行為 (`01-backend-service`)，或修改 iOS App (`03-ios-backend-credentials`)。
- 買自訂網域 (準備上架前再詢問使用者)、多區域、自動撤換 Key、第二個 AWS 帳戶。
- 管理帳戶內其他專案的資源與 OIDC provider。

## Decisions

### 測試與正式兩套環境，放在現有的 AWS 帳戶

| | 測試 | 正式 |
| --- | --- | --- |
| stack | `buyledger-backend-test` | `buyledger-backend-production` |
| 用途 | 部署驗證、Debug build | TestFlight 與 App Store 的 build |
| Anthropic Key | 測試工作區的 Key | 正式工作區的 Key |
| 接受的 App | iOS App、部署測試用的 App | 只有 iOS App |
| 匯率更新 | 每 12 小時 | 每小時 |
| `api` 的保留並行數 | 不保留 | 20 |
| 終止保護 | 沒有 | 兩個 stack 都開啟 |
| 部署 | 推送後自動 | 測試環境通過，並由使用者核准 |

- 兩套環境用同一份模板與同一份執行檔，差異只在參數與模板內的 `Mappings`。完整的清單與每一項定義的位置寫在 `apps/backend/README.md`。各自有 API、函式、角色、資料表、secret、log 與警報。
- 理由：App 裝到使用者手機後不能隨時改，後端的每次更新要先在一樣的環境實測。
- 未採用：只有正式環境 (部署錯誤會直接影響使用者)；每個分支一套環境 (目前只有一位開發者，用不到)。
- 決策來源：沿用帳戶是使用者決定 (2026-12-24)，兩套環境由主對話代選。

### 以純 CloudFormation 模板描述資源

| 模板 | stack | 內容 | 誰部署 |
| --- | --- | --- | --- |
| `apps/backend/infra/bootstrap.yaml` | `buyledger-backend-bootstrap-test`、`buyledger-backend-bootstrap-production` | 一個環境的 HTTP API、警報的 SNS topic、執行檔 bucket、部署角色、CloudFormation 執行角色、函式角色的權限邊界 | 使用者在本機為每個環境各部署一次 |
| `apps/backend/infra/service.yaml` | 兩個環境的 stack | API 的路由與節流、兩個函式與角色、DynamoDB、兩個 secret (不含內容)、排程、log、警報 | 部署流程 |

- 分界：部署流程不可以改的，或換掉就回不來的資源放 `bootstrap.yaml` (API 的主機名稱、警報的訂閱、部署身分的權限)，其餘放 `service.yaml`。
- `bootstrap.yaml` 帶有版本號，部署腳本寫明至少需要第幾版。內容不夠新時，部署在改動任何東西之前失敗，並請使用者重新部署它。用最低版本而不是比對內容的雜湊：回復到較舊的提交時，新的 bootstrap 仍然可用，不應該被擋下。
  - 這個做法的前提是輸出值、權限與資源只增不減：30 天內的舊部署都還能重新執行。要移除時分兩次改，等 30 天。
  - 測試另外釘住 `bootstrap.yaml` 內容的摘要 (不含註解)，改了就失敗，提醒重新部署並判斷要不要增加版本。
- 所有資源名稱以 `buyledger-backend-` 開頭 (secret 是 `buyledger/backend/<環境>/`)，並以 stack 的標籤加上 `Project=BuyLedger` 與 `Environment`，CloudFormation 會套用到支援標籤的資源。
- `bootstrap.yaml` 每個環境各一個 stack：兩個環境共用 bucket 或執行角色時，測試環境的部署就能替換正式環境要用的執行檔，或修改正式環境的資源。
- 執行檔以內容的 SHA-256 命名，已存在就不覆寫；同一份原始碼編譯出的 zip 相同，所以只改模板的部署不會更換函式的程式。
- CI 以 `uvx` 執行釘選版本的 `cfn-lint`，不需要任何憑證。
- S3 bucket 不設過期刪除：部署失敗時 CloudFormation 要取回上一版的執行檔才能復原。每次約 20 MB，100 次部署約 2 GB。
- 未採用：SAM (多一層轉換，這裡只有兩個函式)、CDK (要引入 Node.js 或另一套執行環境)、Terraform (要另外保管 state)。
- 決策來源：主對話代選，與使用者另一個專案的做法相同。

### 部署身分以 OIDC 取得，權限分環境

- 部署角色只信任本 repo 對應 environment 的 workflow (`…:environment:backend-test`、`…:environment:backend-production`)，憑證是短期的，GitHub 不存 AWS 的長期金鑰。
- repo 的 OIDC subject 改用含數字 ID 的格式：GitHub 對改名或移轉後的 repo 會自動換成這種格式，先改好可以避免舊名稱被別人取用後冒充。subject 仍帶有擁有者與 repo 的名稱，所以改名或移轉後要重新部署 `bootstrap.yaml`，在那之前部署會停在取得 AWS 身分的步驟，不會改動任何東西。本 repo 沒有其他 workflow 使用 OIDC，不受影響。
- 部署角色能做的事：更新自己環境的服務 stack、讀取 bootstrap stack 的輸出值、上傳執行檔、寫入 (不能讀取) 自己環境的兩個 secret、執行匯率更新、查詢警報有幾個收件人、開啟服務 stack 的終止保護。不能修改 bootstrap stack。
- 函式的角色都套用權限邊界，部署流程不能建立權限更大的角色。
- 部署角色把更新 stack 的工作交給 CloudFormation 的執行角色。執行角色只能操作名稱屬於自己環境的資源，也沒有讀取 secret 內容的權限。它建立的警報只能通知自己環境的 topic (條件鍵 `cloudwatch:AlarmActions`)，否則警報可以觸發別的環境或其他專案的動作。
- OIDC provider 的 ARN 由帳號 ID 推導：同一個帳戶對同一個網址只能有一個，格式固定，不需要另一個參數。
- HTTP API 的識別碼由 AWS 產生，沒辦法用名稱限制，所以 API 建立在同一份 `bootstrap.yaml`，執行角色的權限直接寫這個 API 的識別碼 (見「API 不可被取代或刪除」)。
- 測試逐條比對部署角色的權限與腳本實際使用的指令，少了會部署失敗，多了就是不需要的權限。
- 已知限制：
  - 部署角色雖然不能直接讀 secret，但它能部署新程式，而程式讀得到。所以正式環境的每次部署都要由使用者核准。
  - log 的指標篩選器可以寫入任何名稱的自訂指標，AWS 沒有條件可以限制，所以測試環境的部署仍可能影響正式環境警報的計數。影響只有誤報，讀不到也改不了正式環境的內容。
  - 測試環境的執行角色能設定函式的保留並行數，IAM 沒有條件可以限制數量，所以工作分支的模板理論上能占用帳戶共用的額度。模板的值由 workflow 傳入並有測試固定，不為此修改 `bootstrap.yaml`。
- 決策來源：主對話代選。

### 先部署測試環境並實測，使用者核准後才部署正式環境

```text
push (改到 apps/backend/ 或這個 workflow)
  → build：檢查兩個 environment 的保護、測試、編譯 linux/arm64、記下 SHA-256 (沒有任何 secret 與 AWS 權限)
  → deploy-test：環境 backend-test
  → deploy-production：環境 backend-production，等待使用者核准
```

- 觸發：`main`、`features/kmp-3.0.0` 與 `features/backend-*` 的 push；PR 不觸發。`deploy-production` 只在前兩個分支執行。workflow 檔合併到 `main` 後另可手動執行。
- 兩個環境部署同一份執行檔，部署前比對 SHA-256。
- 每個部署 job 的順序：檢查 environment 的保護 → 檢查設定與兩把 Key → 檢查 bootstrap 的版本與警報的收件人 → 檢查正式環境目前的提交 → 上傳執行檔 → 更新 stack → 寫入兩把 Key → 執行一次匯率更新 → 冒煙測試。更新 stack 之前的檢查失敗時，環境完全沒有改變。任何一步失敗就停止，stack 更新失敗時由 CloudFormation 自動復原；只有匯率供應商暫時不能用時例外 (見「部署後的匯率更新一定查詢供應商」)。重新執行同一次部署時 stack 沒有變更，視為成功並繼續後面的步驟。
- 不讓正式環境少掉已經上線的改動：每次部署把提交寫進 stack 的輸出值，更新失敗時會和其他內容一起復原。同一個值也寫進一個資源的 `Metadata`：只有輸出值不同時 CloudFormation 可能不更新，記下的提交就會停在舊的。正式環境目前的提交必須是這次提交的祖先，否則直接失敗。
  - 擋下兩種情況：較舊的部署後來才輪到核准 (例如測試環境失敗後重新執行)，以及從另一個分支部署而少了對方的改動 (`main` 與 `features/kmp-3.0.0` 都能部署正式環境)。
  - 所以 `features/kmp-3.0.0` 與 `main` 之間一律用 merge commit：squash 或 rebase 會產生不同的提交，祖先關係就斷了。
  - 比「分支上有更新的提交就失敗」準確：較新的提交還沒上線或測試沒過時，已核准的這一版仍可以部署。
  - 第一次部署沒有紀錄，不檢查。
  - 重新執行「曾經成功部署正式環境」的那一次視為刻意回復，不擋，但在 job 摘要寫明從哪個提交換成哪個提交。不能只看嘗試的次數 (`run_attempt`)：測試環境失敗後重新執行時，正式環境第一次部署就已經是第 2 次，會略過檢查。
- 回復不可越過已有 App 依賴的契約與設定：App 用到的路由、欄位、資源與接受的 App ID 都要在回復後的版本裡。回復會一起換回舊的模板、腳本與 workflow，讀到的是現在的 secret 與 environment 保護，所以回復前先比對兩個提交的契約、`infra/`、接受的 App 與 workflow，會少掉 App 用到的內容時，改以新的提交修正；environment secret 的名稱只增不減。寫進操作手冊與 `apps/backend/CLAUDE.md`。
- 同一個環境一次只跑一個部署，新的部署不會中斷進行中的部署。排隊的方式兩個環境不同：
  - 測試環境用 `queue: max`，依序全部執行。預設只保留最後排進來的一個，工作分支的推送會取消 `features/kmp-3.0.0` 合併後正在排隊的測試部署，正式環境就不會出現核准。
  - 正式環境用預設值，只保留最後排進來的一個：全部保留的話，每個被取代的提交都要從最舊的開始各自核准或拒絕。最後排進來的不一定是最新的提交，較舊的提交由祖先檢查擋下，被取消的那一次可以重新執行。
  - 等待核准的部署會占住順序：較新的部署要等它被核准、拒絕或取消，30 天後才會自動失敗。GitHub 文件沒有寫明，依據是公開 repo 上相同設定的實際紀錄 (2026-12-25 查)，在 4.2 再確認一次。所以要部署較新的提交或回復時，先拒絕較舊的那一個，寫進操作手冊。
- stack 更新失敗時，公開的 log 只列出失敗的資源名稱與狀態，原因 (可能帶有 ARN 與主機名稱) 到 AWS 主控台查看。第一次建立就失敗的 stack 不能再更新，要由使用者刪除後重新部署。
- 所有第三方 action 釘選提交雜湊；`id-token: write` 只給兩個部署 job。
- 核准只由使用者在 GitHub 操作。主對話與其他 agent 不代為核准，這條寫進 `apps/backend/CLAUDE.md`。
- 兩個 GitHub environment 必須在 workflow 第一次執行之前建立並設好保護，否則 GitHub 會自動建立沒有保護的 environment。流程以 GitHub API 檢查，任何一項不符就失敗，日後設定被改掉時也擋得住：
  - 兩個環境都只接受列出名稱的分支，不接受標籤。測試環境是 `main`、`features/kmp-3.0.0` 與 `features/backend-*`，正式環境只有前兩個。不接受「受保護的分支」這個選項：repo 沒有受保護的分支時，它等於全部開放。
  - 正式環境有核准者，而且不允許管理員略過核准。
  - `build` 檢查兩個環境，部署 job 再各自檢查一次：只重新執行一個 job 時不會經過 `build`。
- 正式環境的執行檔編譯時不使用快取，因為其他 workflow 也能寫入快取。
- 未採用：合併後直接部署正式環境 (沒有人把關)；以 tag 觸發 (多一個發版步驟，目前只有一位開發者)。
- 決策來源：主對話代選，其中以祖先關係檢查與回復的限制依架構審查的建議。

### 只改部署流程時不跑 App 與共用模組的測試 (使用者決定)

- `ci.yml` 判斷 iOS 與共用模組要不要測試時，排除 `.github/workflows/backend-deploy.yml`。這個檔案只部署後端，App 與共用模組的建置都不使用它；後端檢查不排除，因為 `TestWorkflowNeverRunsForAPullRequest` 等測試會讀它。
- `.github/` 的其他檔案維持全部執行：`ci.yml` 與 `setup-shared-build` 是 iOS 與共用模組的測試本身，日後新增的流程也先當成有影響。
- 規則由 `TestChangedFilesDecideWhichTestsRun` 執行 `ci.yml` 的同一段指令驗證，不另外複製一份條件。
- `14-android-app-foundation` 新增的 Android job 使用同樣的排除。
- 未採用：把後端檢查拆成另一個 workflow (`ci.yml` 的後端步驟改動也不會觸發 iOS，但判斷改動的邏輯要複製一份)；只列出有影響的檔案 (日後新增的檔案會被漏掉)。
- 決策來源：不跑 iOS 與共用模組的測試是使用者決定 (2026-12-25)，排除的寫法由主對話代選。

### 部署後的匯率更新一定查詢供應商

- 部署流程以「一定查詢上游」的方式執行 `refresh-rates` (`01-backend-service`)。平常的執行在資料還沒到期時不查上游，剛寫入的 Key 是錯的也會顯示成功，之後照流程停用舊 Key，匯率就停止更新。
- 執行結果帶有所用 Key 的版本識別碼，要等於這次寫入的版本。不同時隔 10 秒再執行，最多 3 次，避免剛寫入就讀到舊版本。
- 結果的處理：

| 匯率更新的結果 | 已有舊的匯率與幣別清單 | 部署 |
| --- | --- | --- |
| 成功 | 不論 | 繼續 |
| 供應商連不上、回 5xx 或額度用完 | 有 | 繼續，摘要寫明匯率沒有更新、新的 Key 還沒有驗證 |
| 供應商連不上、回 5xx 或額度用完 | 沒有 | 失敗 |
| 其他 (Key 被拒絕、回應無法使用、我們自己的錯誤) | 不論 | 失敗 |

- 第二列放行的理由：供應商停擺時，App 照樣讀得到舊匯率；擋下部署的話，那段時間連不相關的修正都不能上線。
- 每次部署在每個環境多用 2 次查詢，和每月約 124 次的正常用量相加仍遠低於免費方案的 1,500 次。
- 未採用：在寫入之前直接向匯率供應商確認 Key (會多用一次有限的查詢額度，而且匯率更新本來就會確認)。寫入錯誤的 Key 後部署會失敗並指出原因，改正後重新執行即可，期間 App 讀到的是舊匯率。
- 決策來源：主對話代選，「供應商停擺時只警告」依架構審查的建議。

### Key 由部署流程寫入 Secrets Manager (使用者決定)

- 使用者的構想是部署時由 GitHub secrets 上傳到 Secrets Manager，由它統一管理 (2026-12-24)。以下細節由主對話代選：
  - Anthropic 的 Key 在寫入前以不計費的模型清單 (`GET /v1/models`) 確認供應商接受它：後端只負責發放，發出錯誤的 Key 時仍回應 200，沒有任何警報，正式環境的冒煙測試也看不出來。供應商回應 401 或 403 就失敗；連不上或其他錯誤只警告，並在摘要寫明還沒有驗證。
  - 存放在 GitHub 的 **environment** secrets，不用 repository secrets：後者任何 workflow 都讀得到，也不受核准限制。
  - 寫入前檢查，規則和後端讀取時相同：空值、可列印 ASCII 以外的字元，或 JSON 的 `{` 與 `"` 就失敗，並指出 secret 名稱。GitHub 對沒設定的 secret 會給空字串，不檢查就會把 Key 清掉。
  - 以權限受限的暫存檔交給 AWS CLI (`file://`)，不放在指令列參數 (同一台機器的其他程式看得到)、模板參數 (會留在 CloudFormation 的紀錄) 或 log，寫完即刪除。
  - 每次部署都寫入，不先比對：要比對就得讓部署角色讀得到 Key。
- 後端最多 5 分鐘後換用新 Key (`01-backend-service` 的快取時間)。
- 未採用：直接在 AWS 主控台輸入 (和使用者的構想不同，也沒有流程檢查)；Parameter Store (免費，但使用者指定 Secrets Manager)。
- 決策來源：使用者決定 (2026-12-24)，細節由主對話代選。

### 冒煙測試使用只屬於測試環境的身分

- `apps/backend/cmd/smoke` 在每次部署後執行：不帶 token 呼叫四條路由，必須都得到 401。
- 測試環境另以 App Check 的 debug token 換取 token，走完四條路由並解開加密後的 Key，確認它和這次部署寫入的 Key 相同。後端最多保留舊值 5 分鐘，所以不同時重試，最多 6 分鐘。這讓每次部署都證明「新的 Key 已生效」，不需要人看到 Key。
- 只輸出「通過」或失敗的步驟，不輸出 token 與 Key。
- debug token 屬於 Firebase 裡另外登記的 App，只有測試環境接受它的 App ID。Firebase 沒有提供分辨 debug token 的欄位，所以共用 iOS App 的 App ID 時，外流的 debug token 也能用在正式環境；分開登記就不會。
- 正式環境的完整流程沒有自動測試，由 `03-ios-backend-credentials` 的 TestFlight build 在實機驗證。有 App 使用正式環境之後，每次正式部署後以已安裝的 App 開一次「更多」分頁的「匯率」，確認顯示更新時間；這一步寫進操作手冊。
- 決策來源：主對話代選，部署後以 App 確認依架構審查的建議。

### 先用 API Gateway 的預設網址，上架前再詢問一次 (使用者決定)

- 使用者決定 (2026-12-25)：現在不決定要不要買自訂網域，先用預設網址，準備上架前再詢問一次。詢問安排在 `13-finalize-ios-3-0-0`，在送審用的 build 之前。
- 期限在上架之前的理由：正式環境的主機名稱會寫進 App。上架前只有 TestFlight 的 build 使用它，換掉之後重新出 build 就好；上架後換掉它，等於讓所有已安裝的 App 失去後端。
- 一直用預設網址的代價：這個名稱綁定這個帳戶、這個區域與這一個 HTTP API。日後要搬帳戶、換成 REST API，或在前面加上 CloudFront 與 WAF，都得先讓使用者更新 App。
- 改用自訂網域的費用 (2026-12-25 查 AWS 的價目表)：`.com` 每年 US$16、`.app` 每年 US$20，DNS 託管每月 US$0.50，ACM 的公開憑證免費；已有網域時可以用它的子網域，不必另外買。
- 在那之前不需要先準備：App 的主機名稱只有一個建置設定 (`03-ios-backend-credentials` 的 `BACKEND_HOST`)，到時候在模板加上網域與憑證、改這個設定即可。網域與憑證放 `bootstrap.yaml` (換掉就回不來)，對應到 stage 的 mapping 放 `service.yaml`；執行角色只多那個網域的 mapping 權限，bootstrap 的版本加 1。重新執行更早的部署會用舊模板刪掉 mapping，使用自訂網域的 App 全部連不上，所以同時改掉一個舊腳本一定會讀的輸出值名稱，讓更早的部署在讀取 bootstrap 時就停止；這是「只增不減」的刻意例外。
- 決策來源：使用者決定 (2026-12-25)；事實與費用由主對話查證。

### API 不可被取代或刪除

- 不論用哪一種網址，部署都不能換掉 API。四層保護：
  1. API 放在只由開發者部署的 `bootstrap.yaml`，部署流程更新的 `service.yaml` 只有它底下的路由、整合與 stage。
  2. CloudFormation 的執行角色只能操作自己環境那個 API 底下的資源 (`/apis/<API ID>/*`)，沒有權限建立、修改或刪除任何 API。
  3. API 資源在 stack 刪除或取代時保留 (`DeletionPolicy` 是 `RetainExceptOnCreate`，`UpdateReplacePolicy` 是 `Retain`)。前者只在第一次建立失敗時刪除，否則會留下沒有人管理的 API。
  4. 正式環境的兩個 stack 都開啟終止保護。
- 好處是服務的 stack 可以整個刪除再部署，路由回到同一個主機名稱。在測試環境演練這件事。
- `ApiId` 的來源固定是 bootstrap 的輸出值，不是可以填的設定，所以不會把路由建到別的 API。
- 未採用：
  - API 留在 `service.yaml`，以 stack policy 拒絕取代與刪除 (審查前的做法)。執行角色仍要有建立與刪除 API 的權限，而 API 的識別碼由 AWS 產生，只能用標籤限制：帳戶內其他專案的 API 仍在權限範圍內，測試環境的角色能不能碰到正式環境的路由也沒有官方依據。另外，stack 第一次建立失敗或被刪除時，主機名稱就換掉了。
  - 先建立變更集、讀取內容再決定要不要執行 (檢查由部署流程自己做，改流程就能繞過)。
- 代價：改 API 本身或 `bootstrap.yaml` 的其他內容時，要由開發者在本機部署。流程以版本號檢查，內容不夠新就在改動任何東西之前失敗。
- 決策來源：主對話代選，依實作後架構審查的建議。

### 每個平台的 App ID 各自一個 secret

- GitHub 的 secret 是 `FIREBASE_IOS_APP_ID` (必填) 與 `FIREBASE_ANDROID_APP_ID` (選填，由 `15-android-feature-screens` 填入)，部署流程組成後端接受的清單；測試環境另外加上 `SMOKE_APP_ID`。
- 部署前檢查每個值的平台：iOS 的 App ID 要有 `:ios:`，Android 的要有 `:android:`，不符時失敗並指出 secret 名稱。job 摘要列出接受的平台，不列出 App ID。
- 理由：放在同一個 secret 時，加入 Android 要把整份清單重填一次。漏掉或打錯 iOS 的 App ID，會讓所有 iPhone 使用者的請求立刻被拒絕，而正式環境的冒煙測試不帶 token，看不出來。
- 決策來源：主對話代選，依架構審查的建議。

### 請求量、並行數與費用的上限

- 每條路由各自設定節流，四條加起來每秒 10 個請求 (數值見 spec 的表)。文件沒寫明預設節流如何計算，逐條設定後不論哪種算法，總量都不超過每秒 10 個；沒有列到的路由套用最低的預設值。
- 正式環境的 `api` 函式保留 20 個並行數，前提是帳戶上限先提高到 1,000。測試環境不保留。
  - 申請提高上限不需要等任何程式完成，現在就可以送出。
  - 正式部署時仍沒有核准的話，由使用者決定繼續等，或先不保留就上線 (保留並行的模板參數留空；設成 0 會停用函式)。後者的風險是帳戶內另一個專案用滿並行數時，App 的請求會失敗。核准後補上保留並重新部署。
- 排程與 Lambda 的自動重試都設為 0，下一次排程就是重試。
- 兩個環境共用同一把 ExchangeRate-API Key：正常情況各約每月 62 次，合計約 124 次 (計算值)，免費方案的額度是 1,500 次。上游連續失敗時正式環境每小時重查，第 3 次就有警報，不會等到額度用完。
- 函式設定：arm64、512 MB (2026-12-25 在測試環境量測：冷啟動加第一個請求的中位數，256 MB 是 0.91 秒、512 MB 是 0.51 秒、1,024 MB 是 0.41 秒)、`api` 逾時 12 秒 (下載公鑰與讀取 Key 各最多 5 秒，並小於 App 的 15 秒)、`refresh-rates` 逾時 60 秒 (最壞約 50 秒)。
- 費用 (以 Context 的單價計算)：固定費用每月最多約 US$4.80 (4 個 secret US$1.60、14 個警報 US$1.40、6 個自訂指標 US$1.80)。有人以每秒 10 個請求連續打一個月 (2,592 萬次) 約 US$62，其中 API Gateway US$33、log US$16、Lambda US$9、DynamoDB US$4。每次 0.82 KB 的 log 是測試環境的實測值；單次執行 20 ms 是偏高的估計，實測沒有 token 的請求約 2 ms。
- AWS 沒有「到達金額就停」的功能，所以靠節流封住速度、靠警報通知；必要時把函式的保留並行設為 0 立即停用。
- 節流在驗證 App Check 之前計數，不帶 token 的請求也會用掉額度，所以有人持續亂送請求時，App 可能暫時收到 429。這是使用 HTTP API 與預設網址的已知限制，由請求量警報發現；要改善時在前面加上 CloudFront 與 WAF，那時才需要自訂網域。
- 未採用：AWS WAF (HTTP API 不支援)、API Gateway 的存取 log (會記下 IP)。
- 決策來源：主對話代選。

### 警報寄到使用者訂閱的 email

| 警報 | 條件 | 測試環境 |
| --- | --- | --- |
| 匯率更新失敗 | 連續 3 次執行失敗 | 有 |
| 匯率更新停擺 | 連續 3 個排程週期沒有執行 (正式環境 3 小時) | 有 (36 小時) |
| 後端錯誤 | 5 分鐘內 5 次以上 5xx | 有 |
| 憑證發放量異常 | 1 小時超過 200 次 | 有 |
| 請求量異常 | 1 小時超過 20,000 次 | 有 |
| App 驗證被拒異常 | 1 小時有 20 次以上 `app_check_invalid` | 有 |
| 沿用舊資料 | 1 小時有 3 次以上讀不到新的 Key 或驗證公鑰 | 有 |

- 發放量與驗證被拒都以 log 的指標篩選器計算：前者是成功的 `POST /v1/ai-credentials`，後者是錯誤代碼 `app_check_invalid`。
- App 驗證被拒的警報補上其他警報看不到的情況：App ID 設錯或 App Attest 失效時，App 的請求全部得到 401，沒有任何 5xx。完全沒帶 token 的請求 (例如掃描網路的程式) 是另一個代碼，不計入。門檻 20 的依據是每次開啟匯率頁失敗會產生 2 至 4 次，上線初期使用者少，設太高就不會觸發。
- 沿用舊資料的警報：讀不到新的 Key 時後端會繼續發放舊的，App 得到 200；下載不到新的驗證公鑰時 App 得到 401。兩種都不是 5xx，只有 log 看得出來。計算的是 `request` 以外的 ERROR。
- 警報以 log 的欄位名稱計算，欄位改名時模板不會報錯，警報只是不再觸發。所以測試讀取 `service.yaml` 的篩選條件，以處理函式實際輸出的 log 確認計入的筆數；同一組測試也確認模板的路由、環境變數與排程輸入和程式一致。
- 門檻的依據：每台裝置每天取一次憑證，200 次約等於 200 台裝置在同一小時內更新；上線初期遠低於這個量。使用者變多時調整參數。
- 收件地址由使用者在 AWS 主控台訂閱 SNS topic，不寫進 repo。topic 在 `bootstrap.yaml`，第一次部署之前就能訂閱，服務的 stack 重建時訂閱也還在。
- 每次部署都確認至少有一個已確認的收件人，沒有就在改動任何東西之前失敗：訂閱被取消時沒有任何錯誤，警報只是沒有人看到。
- 決策來源：主對話代選。

### 正式的 Anthropic Key 上傳前先設好花費上限

- 發出去的 Key 可以被取出 (使用者已知情並接受)，真正封住損失的是 Anthropic 工作區的設定，所以它是正式環境第一次部署的必要條件：
  1. 工作區只給 BuyLedger 的正式環境使用。
  2. 設定每月花費上限與通知，金額由使用者決定。
  3. 不含選單模型的模型群組，速率上限設為 0。Anthropic 的上限以模型群組為單位：Sonnet 5.6 與 5.5 同一組，Opus 5.6 與 5.5 同一組，所以偷到 Key 的人還能用 Sonnet 5.5 與 Opus 5.5。它們的單價和 5.6 相同，損失仍由每月花費上限封住。
- 這三項就是「可以把 Key 發給 App」的前提，只在 spec `backend-deployment`「A production provider key is uploaded only after its spending limit is confirmed」定義一次，`03-ios-backend-credentials`、`13-finalize-ios-3-0-0` 與 `15-android-feature-screens` 都引用它。前提在發放期間要一直成立，不是只在上傳那天。
- 前提不再成立時 (例如花費上限被移除)，由開發者在 Anthropic 停用 Key，條件恢復後才重新啟用或換新。後端不另外做停止發放的開關：開關只能擋住還沒發出的 Key，停用對已經在裝置上的 Key 也有效。
- 選單內的每個模型也要先通過 `01-backend-service` 定義的實測，使用者才核准第一次正式部署：三個模型在 2026-12-25 都通過 (六次都在 30 秒內完成)。Haiku 5.5 處理 200 個品項時三次有兩次數量算錯，處理方式見「預設模型改成 Sonnet 5.6 (使用者決定)」。
- 到達上限時 AI 摘要對所有使用者停止，App 顯示「API 配額已用罄，請稍後再試。」；自填 Key 的使用者不受影響。
- 決策來源：主對話代選，依據使用者「發放原始金鑰」的決定；只定義一次與「停止發放等於停用 Key」依架構審查的建議。

### 預設模型改成 Sonnet 5.6 (使用者決定)

- 選單的預設模型從 `claude-haiku-5-5` 改成 `claude-sonnet-5-6`。選單仍是原本的三個模型，順序不變，使用者仍可選 Haiku 5.5。
- 理由：`01-backend-service` 的實測中，Haiku 5.5 處理 200 個品項時三次有兩次把 500 件寫成 200 件；Sonnet 5.6 的六次都正確，最慢 10.1 秒，Haiku 是 25.6 秒。
- 代價：每百萬 token 的單價是 Haiku 的 20 倍 (輸入 US$2、輸出 US$10)，由開發者付費。設定正式工作區的每月花費上限時以 Sonnet 的單價估計。
- 只取代 `01-backend-service`「模型選單是版本庫內的設定檔」初始內容裡的預設模型，那項決定的其他規則繼續有效，所以不標示為整項被取代。
- 後端先改。現在的 App 還沒有讀這份選單，內建的預設模型由 `03-ios-backend-credentials` 一起改成 Sonnet 5.6；在那之前 App 仍以 Haiku 5.5 產生摘要。
- 未採用：由程式先加總再交給模型 (要改 App 送出的提示，使用者沒有選)；維持 Haiku (品項多時數量不可信)；把 Haiku 移出選單 (8 筆範例訂單三次都正確，而且最便宜)。
- 決策來源：換成 Sonnet 5.6 是使用者決定 (2026-12-25)；保留 Haiku 在選單內與分兩個 change 修改由主對話代選。

### 撤換與疑似外洩的處理

- **定期撤換 Anthropic Key** (兩個環境的 Key 不同，只處理要換的那個環境)：建立新 Key → 更新那個環境的 secret → 重新執行那個環境目前提交的部署 job，正式環境要核准 → 那個 job 成功，而且它自己的摘要寫明供應商已接受、Key 已寫入 → 24 小時後停用舊 Key (App 每天更新一次憑證)。
  - 「供應商已接受」在寫入之前就會出現，測試環境的摘要也有同一句。只看這一句時，正式環境可能還在發放舊的 Key，停用後 AI 摘要就全部失敗。
  - 摘要是還沒有驗證時先不停用，之後再重新執行一次。
- **疑似外洩**：先停用舊 Key，再建立與部署新 Key。中間 AI 摘要會失敗；App 收到 Anthropic 的 401 後會重新取一次憑證。
- **ExchangeRate-API Key**：更新兩個環境的 secret → 重新執行兩個環境的部署 → 兩份摘要都寫明新的 Key 已驗證 → 停用舊 Key。摘要是警告 (供應商暫時不能用) 時先不停用，等供應商恢復後再重新執行一次。
- **停止發放 Anthropic Key**：在 Anthropic 停用正式的 Key。刪除 AWS 的 secret 或收回讀取權限沒有立即的效果，執行中的後端會沿用記憶體內的 Key。使用發放 Key 的 AI 摘要會顯示驗證失敗，匯率與帳本不受影響。
  - 停用期間正式環境不能部署也不能回復，因為部署會先確認供應商接受 Key。未採用「停用期間略過這項檢查」的開關：需要它的情況還沒有出現，而忘記關掉時，錯誤的 Key 會悄悄發給 App。
- 重新執行會讀到更新後的 secret (GitHub 的 Secrets reference)，在測試環境演練確認。最近一次部署超過 30 天時，改以只修改模板註解的 PR 觸發；合併到 `main` 之後可以手動執行。
- 決策來源：主對話代選。

### 帳號資訊不進公開 repo

- 部署角色的 ARN、Firebase 專案與 App ID 都放在 environment secrets (不用 variables，因為公開 log 會顯示)，GitHub 會自動遮蔽；帳號 ID 與 API 主機名稱由 workflow 另外遮蔽。
- 操作手冊以 `<AccountId>`、`<API 主機>` 表示。
- 決策來源：主對話代選。

## Implementation Contract

- **模板**：`cfn-lint` 對兩份模板 0 個錯誤；`service.yaml` 以參數建立兩套環境。
- **部署流程的輸入**：environment secrets `AWS_DEPLOY_ROLE_ARN`、`ANTHROPIC_API_KEY`、`EXCHANGE_RATE_API_KEY`、`FIREBASE_PROJECT_ID`、`FIREBASE_IOS_APP_ID`；`backend-test` 另有 `SMOKE_APP_ID`、`SMOKE_DEBUG_TOKEN`、`SMOKE_FIREBASE_API_KEY`。缺少任何一個時，在更新 stack 之前失敗並指出名稱。`FIREBASE_ANDROID_APP_ID` 選填，沒有時只接受 iOS。
- **部署流程的輸出**：job 摘要列出環境、提交、執行檔的 SHA-256、接受的平台、兩把 Key 是否已驗證、匯率更新的結果、兩把 Key 已寫入、冒煙測試的結果，不含帳號 ID、主機名稱、App ID、token 與 Key。
- **驗收**：
  - 測試環境：`cmd/smoke` 四條路由無 token 皆 401、有 token 皆 200，解開的憑證和部署寫入的 Key 相同；歷次部署的主機名稱相同。
  - 正式環境：無 token 皆 401；接受的 App ID 只有 iOS App 一個；匯率更新成功；兩個 stack 的終止保護開啟。
  - 演練：撤換 Key、缺少 secret、stack 更新失敗的復原、操作別的 API 被拒絕、刪除並重建測試環境的服務 stack 後主機名稱不變、退回前一版、警報通知，各有一次實際執行的紀錄。
- **範圍內**：`apps/backend/infra/`、`apps/backend/scripts/`、`apps/backend/cmd/smoke/`、`apps/backend/internal/aimodels/models.json` 的預設模型、`.github/workflows/backend-deploy.yml`、`ci.yml` 的模板檢查與改動判斷、操作手冊，以及使用者前置清單上的設定。
- **範圍外**：後端契約、iOS App、帳戶內其他專案的資源、Android 的 App ID (由 `15-android-feature-screens` 填入)、自訂網域 (由 `13-finalize-ios-3-0-0` 詢問使用者)。

## Risks / Trade-offs

- [Lambda 並行上限還沒提高] → 現在就送出申請；測試環境不受影響可以先做；正式環境的部署在沒有提高時會失敗，不會悄悄跳過保留並行，要不要先不保留就上線由使用者決定。
- [主機名稱綁定這一個 API Gateway，上架後不能換] → 使用者決定上架前再詢問要不要改用自訂網域 (`13-finalize-ios-3-0-0`)；在那之前只有 TestFlight 的 build 使用它。
- [OIDC provider 屬於別的專案，那個 stack 被刪除時會無法部署] → 已上線的後端不受影響；操作手冊寫明這個關係。
- [節流不保證精確] → 警報以實際請求數計算；費用以每秒 10 個請求估算。
- [撤換時太早停用舊的 Key] → 以發放那把 Key 的環境的 job 與摘要為準；在測試環境先停用舊的 Key 再重新執行，演練確認讀到的是新值。
- [`bootstrap.yaml` 的改動不會隨部署生效] → 版本號不夠新時部署失敗並請使用者重新部署；`apps/backend/CLAUDE.md` 寫明這條規則。
- [部署流程能更換程式，間接讀到 Key] → 正式環境需要使用者核准，action 釘選提交，PR 不觸發。
- [冷啟動太慢] → 量測後先調整記憶體；仍超過 1.5 秒時依 `01-backend-service` 改用較小的驗證程式庫。
- [花費上限到達時所有使用者都不能用 AI 摘要] → 通知先於上限發出；使用者可以提高上限，或撤換 Key。

## Migration Plan

**使用者要做的事** (Key 的值只由使用者輸入，不貼進對話或檔案)：

| 時點 | 服務 | 動作 |
| --- | --- | --- |
| 現在就可以 | AWS | 申請把 `ap-northeast-1` 的 Lambda 並行上限提高到 1,000 |
| 第一次部署前 | GitHub | 建立 `backend-test` 與 `backend-production` 兩個 environment 並限制分支；後者另外指定自己為核准者、不勾選 Prevent self-review、不允許管理員略過 |
| 第一次部署前 | GitHub | 把 repo 的 OIDC subject 改成含數字 ID 的格式 |
| 第一次部署前 | AWS | 在本機部署 `bootstrap.yaml` 兩次 (測試與正式各一次，正式的另外開啟終止保護)，或明確同意由主對話以使用者的 AWS 身分執行 |
| 第一次部署前 | AWS | 訂閱兩個環境的警報 email，並點選確認信裡的連結 |
| 第一次部署前 | Firebase | 登記部署測試用的 App 與它的 debug token |
| 第一次部署前 | Anthropic | 提高現有 Key 的用量限制 (使用者 2026-12-25 決定，取代另建測試工作區) |
| 第一次部署前 | GitHub | 輸入 `backend-test` 的 secrets；ExchangeRate-API 沿用現有的 Key |
| 測試環境部署後 | Anthropic、GitHub | 建立第二把 Key 並更新 `backend-test` 的 secret，供撤換的演練使用。第一把仍內建在已安裝的 App 內，不停用 |
| 正式部署前 | Anthropic、GitHub | 建立測試工作區，花費上限、通知與模型速率上限比照正式工作區 (金額較小)，建立 Key 並更新 `backend-test` 的 secret (使用者 2026-12-25 決定)。App 內建的第一把不停用。沒有執行，移交 `04-ai-access-tokens` |
| 正式部署前 | Anthropic | 建立正式工作區，設定花費上限、通知與模型速率上限，建立 Key。沒有執行，移交 `04-ai-access-tokens` |
| 正式部署前 | GitHub | 輸入 `backend-production` 的 secrets；上面各列都完成後，核准正式部署 |
| App 送審前 | ExchangeRate-API | 寫信確認條款 (見 Open Questions) |

**順序**：模板與流程在 `features/backend-deployment` 分支完成並通過審查 → 測試環境部署、量測與演練 → 合併到 `features/kmp-3.0.0` → 正式環境前置 → 使用者核准正式部署。`03-ios-backend-credentials` 的開發只需要測試環境，出 TestFlight build 前才需要正式環境。

**回退**：重新執行前一次成功的正式部署 job (30 天內)，或還原 PR。整個後端要停用時，把函式的保留並行設為 0；在 `03-ios-backend-credentials` 的 build 發出之前沒有任何 App 使用它。

## Open Questions

- ExchangeRate-API 的認證文件建議由自己的伺服器查詢、存下後提供給使用者，但條款也寫明不可再散佈資料。本設計只提供給自己的 App 並驗證呼叫者，判斷符合用途；書面確認由使用者在 App 送審前寫信取得，不阻擋開發與測試。對方不同意時要改用其他方案或供應商，契約 (`/v1/exchange-rates`) 不變。
