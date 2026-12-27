把發給 App 的 Anthropic 憑證從長期有效的 Key 改成短效 access token，並接手 `02-backend-deployment` 還沒做的正式環境上線。會用到使用者的 AWS、Anthropic 與 GitHub 帳號，標示「使用者」的 task 只能由使用者操作，主對話提供步驟並核對結果。

**分工**：實作者為主對話。審查者為沒有參與實作的 agent，依當下 `hc ls` 或子代理挑選；動到對外契約，所以另由 `fable-arch-reviewer` 審查。

**分支、提交與 PR**：從 `features/kmp-3.0.0` 切出 `features/backend-access-tokens`，PR 目標是 `features/kmp-3.0.0`。代選的決定寫進本目錄的 `decisions.md`。**正式環境的部署核准、`bootstrap.yaml` 的部署、AWS 帳戶設定與 Anthropic 帳號設定不在授權範圍內，只由使用者操作，或在使用者明確同意後由主對話執行。**

**識別碼的處理**：規則、組織、工作區、service account 的識別碼與 issuer 網址只輸入 GitHub 或供應商的網頁。主對話不要求使用者貼進對話，也不寫進 repo、PR 與紀錄。

**超過 15 個 task 的理由**：後端 6 個、測試環境 5 個、正式環境 4 個，中間隔著使用者的帳號設定與核准，無法合併；拆成兩個 change 時，正式環境會在兩者之間停在不能用的狀態。

**推送時機**：2.1 至 2.6 只提交、不推送。`features/backend-*` 一推送就會部署測試環境，而帳號設定完成之前函式缺少識別碼，部署會失敗。第一次推送在 3.2。

**平行組**：4.1 改的是另一個 repo，可以和第 2、3 節同時進行。其餘依序進行：2.1 至 2.5 都會改到 `cmd/api` 的組裝或互相檢查的測試，3 與 5 用的是同一組雲端環境。

## 1. 開工確認

- [x] 1.1 開工確認：使用者已確認規格；依 design「正式環境上線移到這個 change」把 `02-backend-deployment` 還沒做的 3.6、4.3 至 4.5 對應到本 change 的 3.1、3.2、5.1 至 5.3：在它的 tasks.md 把這四項改成不含核取方塊的說明，寫明由哪一項接手，再歸檔 (短命分支加自己的 PR)；更新 `03-ios-backend-credentials` 第 3 節以後的憑證規則，它引用的 24 小時與 `refreshAfter` 不適用於短效 token；確認沒有任何離開開發者裝置的 build 含有呼叫後端的程式，並以正式環境沒有服務的 stack、測試環境最近 30 天的 log 佐證，直接修改 `/v1` 的前提成立。前提不成立時停止，改用新的版本路徑並先修改規格。切出 `features/backend-access-tokens`。驗證：`spectra list` 不再列出 `02-backend-deployment`；`spectra validate` 對本 change 與 `03-ios-backend-credentials` 都通過；`decisions.md` 寫下基底提交、兩項查詢的結果 (不含帳號 ID)、移除 `refreshAfter` 是「已公布的欄位不改」的例外，以及發放量警報維持每小時 200 次的理由 (每台裝置每小時最多正常取得約 1 次，200 台同時使用才會達到)。

## 2. 後端

- [x] 2.1 [after: 1.1] (要先有分支) 依 design「以 `api` 函式的角色換 token，用標準函式庫送請求」與「token 保留在記憶體，剩不到一半時更新」新增 `apps/backend/internal/accesstoken` (沒有狀態的換發，與包住它的保留)，讓 spec「The backend exchanges its cloud identity for a short-lived provider credential」成立；`internal/failure` 的 AWS 分類依 design 的分類表補齊。驗證：先寫失敗的測試，以替身的 STS (`internal/awstest` 只支援 JSON 協定，另外寫一個回傳 Query 協定 XML 的替身) 與本機的假端點涵蓋 spec 範例表的每一列、同時的十個請求只換一次、失敗後 30 秒內不再嘗試、重試時用新的 JWT、送出的對象與期限與演算法、請求內容的四個欄位、不跟隨轉址、權限不同的 token 被捨棄、執行個體暫停一段時間後過期的 token 不再發放，以及分類表中取得 JWT 與換發的每一列；每次換發失敗都有一筆 log；以已知的 JWT、token 與識別碼執行後，在所有輸出與錯誤文字都搜尋不到；`go test -race ./...` 0 失敗。
- [x] 2.2 [after: 2.1] (要用換到的 token 與剩餘時間) 依 design「憑證回應說明種類與剩餘時間」修改 `POST /v1/ai-credentials` 的處理函式與 `shared/backend-contract/` 的憑證樣本、`future/` 版本與說明，讓 spec「The provider credential leaves the backend only sealed to the requesting app instance」「The credential response states how the credential is sent and how long it lasts」「A credential request is validated before a credential is obtained」「Errors have one documented shape and reveal no internals」「Field names in JSON bodies are camelCase」與「Backend logs carry only diagnostic fields」成立。新增 `ai-credentials-api-key.json` 與 `ai-credentials-unknown-type.json` 以及各自的 `future/` 版本。說明寫明 App 要支援兩種 `credentialType`、不認得時怎麼處理、三份樣本都要測試、`expiresAfter` 從送出請求的時刻起算、判斷還能不能用的門檻要小於 300 秒，以及供應商拒絕時重新取得一次。引用舊 requirement 名稱的 `spectra-scenario` 標註 (`internal/secret`、`cmd/api`、`internal/httpapi`、`cmd/smoke` 的測試) 在改到該檔案的 task 一起改名，全部在 2.5 完成。驗證：樣本測試先失敗後通過；格式不正確的請求沒有呼叫 STS 與供應商；`sealed-key.json` 沒有改動，它的測試照樣通過；`go test -race ./...` 0 失敗。
  - spectra-exclude: backend-ai-service / The backend returns to API keys later | App 的行為；由 `03-ios-backend-credentials` 與 `15-android-feature-screens` 讀取這裡新增的樣本
  - spectra-exclude: backend-ai-service / A credential type that the app does not know | 同上
  - spectra-exclude: backend-ai-service / Swift and Kotlin read the shared sealed sample | 樣本與加密方式沒有改動；由 `03-ios-backend-credentials` 與 `14-android-app-foundation` 的 App 測試讀取
- [x] 2.3 [after: 2.2] (兩個 task 都改 `cmd/api` 的組裝) 依 design「部署後直接呼叫函式，確認換得到 token」讓 `api` 函式處理檢查事件：重新換一個 token 並讀取供應商的模型清單，只回傳結果與分類。驗證：測試涵蓋成功，以及分類表中函式回報的每一列；檢查之前與之後，記憶體內的 token 與 30 秒等待都沒有改變；讀模型清單最多等 5 秒，這段程式放在 `cmd/smoke` 也能使用的套件；處理過程 panic 時回報失敗而且 log 沒有內容；事件帶有 `routeKey` 或 `requestContext`，或以 API Gateway 格式的請求在內容、標頭與查詢參數放入同樣的文字時，都走原本的路由而沒有執行檢查；回傳與 log 沒有 token。
- [x] 2.4 [after: 2.3] (要知道函式讀取的環境變數) 依 design「權限只開放給 Anthropic 一個對象」修改 `infra/bootstrap.yaml` (權限上限、部署角色可呼叫自己環境的 `api` 函式、版本改為 2)、`scripts/bootstrap-outputs.sh` 的 `required_version` 與 `infra/service.yaml` (`api` 角色、兩個識別碼參數與環境變數、警報的說明文字)，讓 spec「Backend infrastructure is described by templates and separated by environment」與「Problems raise an alarm」成立。存放 Anthropic Key 的 secret 這時還留在模板，由 3.3 移除。會因此失敗、要一起改的測試：`TestPermissionsStayInsideTheEnvironment` (`Resource` 為 `*` 只多允許這一個動作，而且必須帶三個條件)、`TestChangingTheBootstrapTemplateIsDeliberate`、`TestRequiredBootstrapVersionMatchesTheTemplate`、`TestDeployRoleCoversTheSecretsAndTheRefreshFunction`。驗證：`cfn-lint` 0 個錯誤；測試確認 `api` 角色沒有 `secretsmanager` 動作、三個條件的運算子與鍵與值在角色與權限上限都和 design 的表相同、識別碼參數設為 `NoEcho`；以處理函式實際輸出的 log 測試：換發失敗而回應是 200 或 503 時都計入一筆，檢查事件的失敗不計入；逐一拿掉或改錯每個條件的運算子時測試失敗。
  - spectra-exclude: backend-deployment / The request function tries to read the exchange rate key | 權限由 AWS 判斷；3.2 以 IAM 政策模擬確認被拒絕
  - spectra-exclude: backend-deployment / The request function asks for a token for another recipient | 同上
  - spectra-exclude: backend-deployment / The request function asks for a token for two recipients | 同上，範例表的每一列都模擬
  - spectra-exclude: backend-deployment / The request function asks for a token for two recipients / identity token requests of the request function | 同上
  - spectra-exclude: backend-deployment / The test environment uses the rule of production | 由 Anthropic 判斷；5.2 確認
  - spectra-exclude: backend-deployment / A template has an error | 由 CI 的 `cfn-lint` 檢查，本 change 沒有改動
  - spectra-exclude: backend-deployment / The exchange rate provider rejects the key | 警報由 CloudWatch 觸發，本 change 沒有改動
  - spectra-exclude: backend-deployment / Credentials are issued at an unusual rate | 同上
  - spectra-exclude: backend-deployment / Genuine apps are rejected | 同上
  - spectra-exclude: backend-deployment / The backend keeps using a previous credential | 同上，計入的筆數由測試確認；3.2 實際觸發一次
  - spectra-exclude: backend-deployment / The backend has no credential and few apps ask for one | 同上
- [x] 2.5 [after: 2.4] (要用模板的參數與檢查事件) 修改部署流程：`provider-keys.sh` 只檢查並寫入匯率的 Key、新增 `check-ai-credential.sh`、冒煙測試的憑證請求改用 App Check 的 limited-use token，解開後以 bearer token 讀取模型清單，`credentialType` 是其他值時失敗、`backend-deploy.yml` 傳入並遮蔽兩個識別碼，並依 design 的順序在更新匯率之後、冒煙測試之前執行檢查。讓 spec「Provider keys reach the secret store only through a deployment」與「A deployment proves itself before it counts as done」成立。會因此失敗、要一起改的測試：`TestEveryCheckRunsBeforeTheStackChanges` (加入新步驟的位置) 與 `workflow_test.go` 中 secret 名稱的清單。驗證：以替身的 `aws` 測試分類表「部署」欄的每一種結果、`access-denied` 最多重試 3 次、`FunctionError` 與讀不懂的回應以失敗結束、缺少識別碼時在更新 stack 前失敗；冒煙測試涵蓋供應商接受、拒絕、暫時不能用，以及檢查沒有結果時憑證路由回 503；以 workflow 測試確認檢查失敗時仍執行冒煙測試、整個 job 仍然失敗、`deploy-production` 依賴 `deploy-test`；所有輸出沒有 token 與識別碼；`shellcheck` 與 `actionlint` 沒有新的錯誤。
  - spectra-exclude: backend-deployment / The debug token of the workflow is used against production | 正式環境的清單不含測試用的 App ID，由既有的測試確認
  - spectra-exclude: backend-deployment / Looking for a key of the AI provider | 雲端設定的查詢；3.5 與 5.2 確認
- [x] 2.6 [after: 2.5] (動用帳號之前先審查) 更新 `apps/backend/README.md` 與 `apps/backend/CLAUDE.md`：第一次設定與規則每一欄的值、依 design「沒有 Key 要撤換，外洩時停止換發」改寫撤換與疑似外洩、暫停與永久停用以及各自怎麼恢復、停止發放期間部署會以失敗結束、檢查失敗時的處置 (先在供應商主控台的 authentication history 看原因，修正設定後重新部署)、一個環境暫停發放期間的部署行為、「secret 的名稱只增不減」的這次例外，以及 `CLAUDE.md` 中「`cmd/api` 不讀 ExchangeRate-API 的 Key，`cmd/refresh-rates` 不讀 Anthropic 的 Key」改成現在的分工，讓 spec「A provider key is replaced without an app release」與「Cloud identifiers stay out of the public repository」成立。由兩個未參與實作的審查者審查完整差異 (正確性與安全、架構與契約)，並跑 `/spectra-audit`。驗證：以 12 位數字、`execute-api`、`tokens.sts` 與規則識別碼的開頭文字搜尋整個 repo 沒有真實值；每項發現與處理寫進 `decisions.md`，必修項目都修正並由沒有寫修正的審查者複查。
  - spectra-exclude: backend-deployment / The exchange rate key is suspected to have leaked | 操作手冊的步驟，由人執行
  - spectra-exclude: backend-deployment / The new exchange rate key could not be confirmed | 同上
  - spectra-exclude: backend-deployment / A single access token leaked | 期限由 Anthropic 執行；3.2 實測
  - spectra-exclude: backend-deployment / Searching the repository | 以搜尋整個 repo 確認

## 3. 測試環境

- [x] 3.1 [after: 2.6] (審查通過的模板才部署到帳號) **使用者**：完成 design「使用者要做的事」表中「現在就可以」與「程式通過審查後」的各列，測試工作區依 design「發放憑證的三個條件不變，改成停止換發」設定，規則依欄位表設定。主對話先提供每一步的畫面位置與指令。驗證：使用者回覆三項條件已設好，並逐項核對規則：工作區就是剛設定的那一個、權限只有 `workspace:inference`、期限 3600、身分是完整的角色 ARN 且結尾沒有 `*`、service account 只加入這個工作區；日期寫進 `decisions.md`；主對話以唯讀指令確認 outbound web identity federation 已開啟、兩個 bootstrap stack 的版本是 2、`backend-test` 的 secret 名稱齊全。
- [x] 3.2 [after: 3.1] (要有帳號設定) 推送分支部署測試環境，讓 spec「The backend issues credentials only while the workspace of the AI provider is limited」在測試環境成立，並實測 design Context 列出的六個文件沒寫的事項。驗證：部署流程的檢查回報 `ok`；冒煙測試通過；以 IAM 政策模擬執行 spec 範例表的六列，並確認 `api` 角色讀取任何 secret 都被拒絕；以取得的 token 送出一次最小的 Messages 請求成功，以選單外的模型請求一次被拒絕 (速率上限設定滿 1 小時後)；使用者在供應商網站確認用量記在測試工作區；角色憑證的剩餘時間在部署後與執行個體存活 1 小時以上時各量一次。暫停演練由使用者操作並和警報一起做：移除 service account 的工作區成員資格，等記憶體內的 token 剩不到 30 分鐘後，送出三次各隔 30 秒以上的請求，確認發放記憶體內的 token 並收到警報；token 到期後回 503；加回後不必部署就恢復。期間的憑證請求總數少於 200 次。需要持有 token 超過 1 小時的項目 (過期的狀態碼、過期前開始的請求、暫停後的舊 token) 在演練用的分支 `features/backend-rehearsal-token` 進行：暫時的冒煙測試模式把同一個 token 留在 job 的記憶體，在指定的時間各用一次，只印出狀態碼與經過的秒數，job 的逾時暫時調高；角色憑證的剩餘時間也在這個分支只印出秒數。結束後刪除分支。演練前先確認 `03-ios-backend-credentials` 沒有正在使用測試環境。六項結果與花費上限最低能設成多少寫進 `decisions.md` 與操作手冊，和規格不同時先修改規格。
  - spectra-exclude: backend-deployment / The rule belongs to another workspace | 開發者在供應商網站的核對，由 3.1 與 5.1 要求
  - spectra-exclude: backend-deployment / Production is deployed while its issuing is paused | 順序與結果由 2.5 的 workflow 測試確認；3.3 以測試環境實際執行一次
  - spectra-exclude: backend-deployment / The spending limit is missing | 開發者在供應商網站的確認，寫進 `decisions.md`
  - spectra-exclude: backend-deployment / The spending limit is removed later | 由 Anthropic 執行；本 task 實測
  - spectra-exclude: backend-deployment / Issuing resumes after a pause | 同上
  - spectra-exclude: backend-deployment / A credential is used with a model outside the menu | 由工作區的速率上限執行；本 task 以選單外的模型請求一次
- [x] 3.3 [after: 3.2] (新的做法確定可行後才移除舊的) 演練設定錯誤並從模板移除 Anthropic Key。演練：在演練用的分支 `features/backend-rehearsal-rule` 把傳給函式的規則識別碼改成格式正確但不存在的值後部署，確認檢查以 `exchange-rejected` 失敗、冒煙測試仍然執行、整個部署以失敗結束。接著從 `infra/service.yaml` 移除存放 Anthropic Key 的 secret、相關參數，以及 `scripts_test.go` 對它的引用，重新部署。`internal/secret` 只剩 `refresh-rates` 使用，它的 5 分鐘保留、30 秒等待與鎖是為了 `api` 函式設計的：移除，或保留並把註解改成現在的理由，決定寫進 `decisions.md`。驗證：演練的結果寫進 `decisions.md`，演練用的分支已刪除；Secrets Manager 的名稱清單沒有 Anthropic 的 Key；重新部署後檢查與冒煙測試都通過。
- [x] 3.4 [after: 3.3] (測試環境通過後才合併) 開 PR (`features/backend-access-tokens` → `features/kmp-3.0.0`)，CI 與獨立審查都通過後合併。驗證：審查後新增的差異由沒有寫這些修正的審查者看過；合併後的部署在測試環境通過，正式環境的 job 停在等待核准，主對話沒有核准它；確認新的部署在等待合併 `02` 時產生的那一次，由使用者拒絕舊的之後才輪到它；`13-finalize-ios-3-0-0`、`14-android-app-foundation` 與 `15-android-feature-screens` 引用的 requirement 名稱與契約欄位都已是新的 (規格確認後通知負責的對話更新)。
- [x] 3.5 [after: 3.4] (合併之前，`features/kmp-3.0.0` 的流程仍需要這個 secret) **使用者**：刪除 GitHub `backend-test` 的 `ANTHROPIC_API_KEY`，並在 Anthropic 停用演練用的第二把 Key。App 內建的第一把 Key 不停用。驗證：GitHub 與 Secrets Manager 的名稱清單都沒有 Anthropic 的 Key；之後重新執行一次測試部署，檢查與冒煙測試都通過。

## 4. LKAIKit

- [x] 4.1 [after: 1.1] (規格確認後才動另一個 repo) 依 design「LKAIKit 在自己的 repo 支援 access token」在 LKAIKit 以它自己的 Spectra 流程完成 Swift 版與 Kotlin 版，先不發佈。驗證：兩個版本的測試都確認使用 access token 時送出 `Authorization: Bearer`、沒有 `x-api-key`，錯誤文字與描述搜尋不到 token；以 API Key 建立的既有測試沒有改動而且通過。
- [x] 4.2 [after: 3.2, 4.1] (要有真的 token 才能確認供應商接受這種呼叫) 在 `03-ios-backend-credentials` 的分支暫時改用本機的 LKAIKit，在模擬器以測試環境換到的 token 完成一次 AI 摘要，使用者確認版號後發佈；那個 change 的憑證部分還沒完成時先等它。驗證：摘要的文字完整出現，log 與畫面都沒有 token；Kotlin 版的測試確認送出的標頭和 Swift 版相同；發佈的版號寫進 `decisions.md`，`03-ios-backend-credentials` 與 `15-android-feature-screens` 改用這個版本，暫時的設定沒有提交。

## 5. 正式環境

- [x] 5.1 [after: 3.5] (測試環境確定不再需要 Key) **使用者**：完成 design「使用者要做的事」表中「正式部署前」的各列，正式工作區依 design「發放憑證的三個條件不變，改成停止換發」設定，規則依欄位表設定，最後在 GitHub 核准正式部署。驗證：建立正式環境的規則之前，使用者回覆三項條件都已確認，建立之後照 3.1 逐項核對規則，日期寫進 `decisions.md`；主對話以唯讀指令確認 Lambda 並行上限已提高、`backend-production` 的 6 個 secret 名稱齊全、兩個 bootstrap stack 的內容和 repo 的模板相同；先在演練用的分支把 workflow 的保留並行數與 `TestInitialSettings` 一起改成有保留，在測試環境部署一次，並在有保留時演練停用與恢復後端 (沒有保留時已演練過)，之後改回不保留並重新部署；選單的每個模型六次實測都通過，沒通過的已依使用者的決定處理，在那之前主對話不請使用者核准 (2026-12-25 以 API Key 做的實測沿用：憑證的種類不影響模型的輸出)。上限還沒核准時，先問使用者要繼續等，或先不保留並行就上線；選後者時以新的 PR 修改 workflow 與 `TestInitialSettings`，先拒絕原本等待核准的那一次，並把決定與日期寫進 `decisions.md`，核准後補上保留並行列為待辦。
- [x] 5.2 [after: 5.1] (使用者核准後才有正式環境) 驗證正式環境，讓 design「改發短效 token，不再發原始 Key (使用者決定)」在兩個環境都成立。驗證：部署流程的檢查回報 `ok`、四條路由沒有 token 時都回 401、匯率更新成功；以唯讀指令確認兩個 stack 都開啟終止保護、`api` 函式保留 20 個並行數 (使用者決定先不保留時，確認紀錄有這個決定)、接受的 App ID 只有 iOS App 一個、GitHub 與 Secrets Manager 都沒有 Anthropic 的 Key；讓測試環境改用正式環境的規則識別碼部署一次 (由使用者暫時更新 `backend-test` 的 secret，期間不推送其他 `features/backend-*` 分支)，確認以 `exchange-rejected` 失敗，並由使用者在 authentication history 確認原因是身分不符，之後改回 secret 並重新部署；檢查意外回報 `ok` 時代表規則太寬，立刻改回並先修正規則。正式環境的檢查不會產生用量，所以由 `03-ios-backend-credentials` 的 5.6 在 TestFlight 第一次摘要之後，請使用者確認用量記在正式工作區。操作手冊中「尚未演練」的項目、「正式環境特有的核准與祖先檢查還沒有實際做過」一句與停止發放一節依實際結果更新。
- [x] 5.3 [after: 5.2] (正式環境確定可用後才需要確認) **使用者**：決定要不要寄信向 ExchangeRate-API 確認條款，以及向 Anthropic 確認短效 token 可以交給裝置；主對話先重新查兩家的公開文件，說明不詢問的風險。原本規劃寄出兩封信，使用者 2026-12-27 決定都不寄。驗證：`decisions.md` 寫明決定、依據的文件與風險。
- [x] 5.4 [after: 4.2, 5.3] (兩個環境與 LKAIKit 都完成) 以 `/spectra-archive` 歸檔 (短命分支加自己的 PR)。驗證：`spectra list` 不再列出本 change；最後的回覆指向 `decisions.md`，並列出仍待使用者完成的事。
