三個後端 change 的第二個，把 `01-backend-service` 的程式部署到 AWS。會用到使用者的 AWS、GitHub、Firebase 與 Anthropic 帳號，標示「使用者」的 task 只能由使用者操作，主對話提供步驟並核對結果。

**分工**：實作者為主對話。審查者為沒有參與實作的 agent，依當下 `hc ls` 或子代理挑選。

**分支、提交與 PR**：從 `features/kmp-3.0.0` 切出 `features/backend-deployment`，PR 目標是 `features/kmp-3.0.0`。比照 `kmp-migration-governance`「Decisions made on the user's behalf are recorded for later review」：審查與測試通過後直接提交、推送與開 PR，CI 與審查都通過後由主對話合併；代選的決定寫進本目錄的 `decisions.md`。**正式環境的部署核准不在授權範圍內，只由使用者操作。**

**Key 的處理**：Key 的值只由使用者在 GitHub 或供應商的網頁輸入。主對話不要求使用者把值貼進對話，也不讀取、不印出。紀錄不寫帳號 ID、含帳號 ID 的 ARN 與 API 主機名稱。

**task 數超過 15 的理由**：共 18 個。其中 4 個只能由使用者操作，和主對話的工作分開，各自有完成的證據。

**平行組**：1.1 完成後，2.1 (`infra/bootstrap.yaml`)、2.2 (`infra/service.yaml`、`infra/stack-policy.json`、`ci.yml`)、2.3 (`cmd/smoke/`) 改的檔案不重疊，可以平行。3.4 是使用者操作，可以和 3.3 同時進行。其餘依序進行。

## 1. 開工確認

- [ ] 1.1 開工確認：`01-backend-service` 已合併 (它的模型實測還在等 Anthropic 額度，所以不等歸檔)、`features/kmp-3.0.0` 是最新、`.github/workflows/ci.yml` 沒有其他進行中的 PR 在改；以唯讀指令核對 design「測試與正式兩套環境，放在現有的 AWS 帳戶」的前提 (帳戶內沒有 `buyledger-` 開頭的資源、GitHub 的 OIDC provider 仍存在、Lambda 並行上限)；上限還沒提高而且使用者還沒送出申請時，先提醒使用者送出。切出 `features/backend-deployment`。驗證：紀錄寫下基底提交與三項查詢結果，不含帳號 ID。

## 2. 模板、冒煙測試與部署流程

- [x] 2.1 [after: 1.1] (要先有分支) 依 design「以純 CloudFormation 模板描述資源」與「部署身分以 OIDC 取得，權限分環境」撰寫 `apps/backend/infra/bootstrap.yaml` (每個環境各部署一次)：執行檔的 S3 bucket (不公開、加密、不設過期)、部署角色、執行角色與權限邊界；OIDC provider 只引用、不建立。驗證：`uvx cfn-lint` 0 個錯誤；以 `aws iam simulate-custom-policy` 或逐條檢查確認部署角色沒有 `secretsmanager:GetSecretValue`，測試角色不能操作正式環境的 stack、secret 與函式。
  - spectra-exclude: backend-deployment / The request function tries to read the exchange rate key | 權限由 AWS 判斷；3.2 以 IAM 政策模擬確認被拒絕
- [ ] 2.2 [after: 1.1] (要先有分支) 撰寫 `apps/backend/infra/service.yaml`：HTTP API 與四條路由、兩個函式與各自的角色、DynamoDB、兩個不含內容的 secret、排程、保留 30 天的 log、警報與 SNS topic；依 design「先用 API Gateway 的預設網址，上架前再詢問一次 (使用者決定)」不設定自訂網域，依「請求量、並行數與費用的上限」設定節流、並行與重試，依「警報寄到使用者訂閱的 email」設定七個警報，並依「API 不可被取代或刪除」撰寫 `infra/stack-policy.json`。模板的參數包含接受的 App ID 清單、這次部署的提交 (同時是 stack 的輸出值) 與保留並行數 (留空代表不保留)。`ci.yml` 的 `backend-tests` 加上釘選版本的 `cfn-lint`。讓 spec「Backend infrastructure is described by templates and separated by environment」與「The public address of the backend survives deployments」成立。驗證：`cfn-lint` 0 個錯誤；故意寫錯一個屬性名稱時 CI 失敗，還原後通過；stack policy 明確拒絕 API 與 `$default` stage 的取代與刪除，其他資源的更新都允許；模板內沒有帳號 ID 與主機名稱；`api` 的角色只有 Anthropic secret 的讀取與資料表的讀取權限；以處理函式實際輸出的 log 測試三個指標篩選器的計入筆數，以測試確認模板的路由、環境變數與排程輸入和程式一致。
  - spectra-exclude: backend-deployment / A template has an error | 由 CI 的 `cfn-lint` 檢查；已在本機以故意寫錯的屬性名稱確認會失敗，CI 在 4.2 的 PR 實測
  - spectra-exclude: backend-deployment / Deploying a new version | 部署的結果；3.3 比對歷次部署的主機名稱
  - spectra-exclude: backend-deployment / A template change would replace the API | 由 stack policy 判斷；3.3 把 API 的 logical ID 改名後部署
  - spectra-exclude: backend-deployment / A burst of credential requests | 節流由 API Gateway 執行；3.3 一分鐘送出 600 個請求
  - spectra-exclude: backend-deployment / Another project uses many concurrent executions | 保留並行數由 Lambda 執行；4.4 以唯讀指令確認設定
  - spectra-exclude: backend-deployment / Another project uses many concurrent executions / initial settings | 模板的設定值；3.2 與 4.4 以唯讀指令核對兩個環境
  - spectra-exclude: backend-deployment / The exchange rate provider rejects the key | 警報由 CloudWatch 觸發；3.5 以設定警報狀態確認通知
  - spectra-exclude: backend-deployment / Credentials are issued at an unusual rate | 同上，計入的筆數由 `TestAlarmsCountTheLogOfTheProgram` 測試；3.5 實際觸發一次
  - spectra-exclude: backend-deployment / The backend keeps using a previous key | 同上，計入的筆數由 `TestAlarmsCountTheLogOfTheProgram` 測試；3.5 以設定警報狀態確認通知
  - spectra-exclude: backend-deployment / Genuine apps are rejected | 同上
- [x] 2.3 [after: 1.1] (要先有分支) 依 design「冒煙測試使用只屬於測試環境的身分」實作 `apps/backend/cmd/smoke`：沒有 token 的檢查、以 debug token 換取 App Check token、走完四條路由、解開憑證並和這次部署寫入的 Key 比對；另有重複請求憑證的次數參數，預設 1 次，供警報演練使用。驗證：以本機假端點與注入的時間測試通過與每一種失敗 (路由沒有拒絕、換 token 失敗、解不開憑證、6 分鐘後仍是舊的 Key)，失敗時指出步驟；前 5 分鐘是舊 Key、之後換成新 Key 時通過；所有輸出搜尋不到假的 token 與 Key。
- [x] 2.4 [after: 2.2] (要用模板的參數與輸出值，並且都改 `ci.yml`) 在 `apps/backend/scripts/` 撰寫部署用的檢查，每一項一個腳本，測試接進 `backend-tests`：
  - 依 design「Key 由部署流程寫入 Secrets Manager (使用者決定)」檢查並寫入兩把 Key。
  - 依「先部署測試環境並實測，使用者核准後才部署正式環境」檢查正式環境目前的提交是否為祖先。
  - 依「部署後的匯率更新一定查詢供應商」執行匯率更新並處理結果。
  - 依「每個平台的 App ID 各自一個 secret」檢查平台並組成接受的清單。

  驗證：以假的 AWS CLI 與暫時的 git repo 測試，全部 0 失敗：Key 涵蓋空值、含換行、正常值三種情況，值沒有出現在指令列參數與輸出；祖先檢查涵蓋沒有紀錄、相同、祖先、不是祖先、重新執行五種情況；匯率更新涵蓋 design 表中的四列、版本識別碼第二次才相同，以及三次都不同；App ID 涵蓋缺少 iOS、iOS 填成 Android、沒有 Android 三種情況，輸出沒有 App ID。
- [ ] 2.5 [after: 2.1, 2.3, 2.4] (流程要用到兩份模板的輸出、冒煙測試與檢查腳本) 依 design「先部署測試環境並實測，使用者核准後才部署正式環境」撰寫 `.github/workflows/backend-deploy.yml`：建置一次、核對正式 environment 有核准者、兩個部署 job，並依 design 寫明的順序呼叫 2.4 的檢查、更新 stack、套用 stack policy、執行冒煙測試，加上遮蔽與摘要。讓 spec「Continuous integration requires no repository secrets」(MODIFIED) 成立。驗證：`actionlint` 0 個錯誤；所有第三方 action 都是提交雜湊；`id-token: write` 只出現在兩個部署 job；開 PR 時這個 workflow 沒有執行。
  - spectra-exclude: backend-deployment / A change to the backend is merged | workflow 的觸發與核准；4.2 合併後確認
  - spectra-exclude: backend-deployment / A deployment from a working branch | 同上；3.2 推送分支時確認
  - spectra-exclude: backend-deployment / A pull request from a fork | workflow 沒有 `pull_request` 觸發，以檢查觸發條件確認
  - spectra-exclude: ci-guardrails / The deployment workflow is kept apart | 同上；4.2 開 PR 時確認沒有執行
  - spectra-exclude: ci-guardrails / Fresh clone builds the test host | 本 change 沒有改動；由 CI 的 iOS 單元測試確認
  - spectra-exclude: ci-guardrails / Templates never ship | 本 change 沒有改動 App 的內容；`01` 之前就有的檢查
  - spectra-exclude: ci-guardrails / Real configuration is never committed | 本 change 沒有改動；提交前以 `git status --short` 確認
- [ ] 2.6 [after: 2.5] (動用帳號之前先審查) 由未參與實作的審查者審查模板、權限、部署流程與冒煙測試，重點是權限範圍、Key 是否可能進到 log、正式環境能否被略過核准；另跑 `/spectra-audit`。驗證：審查者、每項發現與處理結果寫進 `decisions.md`，必修項目全部修正。

## 3. 測試環境

- [ ] 3.1 [after: 2.6] (審查通過的模板才部署到帳號) **使用者**：完成 design「使用者要做的事」表中「第一次部署前」的各列。主對話先提供每一步的畫面位置與指令，`bootstrap.yaml` 由使用者部署，或在使用者明確同意後由主對話執行。驗證：主對話以唯讀指令確認 bootstrap stack 完成、兩個 environment 存在且 `backend-production` 有核准者與分支限制、`backend-test` 的 secret 名稱齊全 (GitHub 只顯示名稱，不顯示值)、OIDC subject 已改格式；並行上限的申請已送出。
- [ ] 3.2 [after: 3.1] (要有帳號設定) 推送分支，部署測試環境，讓 spec「Deployments use short-lived credentials and production waits for the developer」與「A deployment proves itself before it counts as done」在測試環境成立。驗證：匯率更新成功，冒煙測試四條路由無 token 皆 401、有 token 皆 200，解開的憑證和部署寫入的 Key 相同；分支的部署沒有執行正式環境的 job；以 `api` 函式的角色讀取 ExchangeRate-API 的 secret 被拒絕 (以 IAM 政策模擬確認)；量測 256、512、1024 MB 的冷啟動各 10 次，選定記憶體並把數字寫進紀錄，超過 1.5 秒時依 `01-backend-service` 的做法處理；每次請求的 log 大小寫進紀錄並更新費用估計。
- [ ] 3.3 [after: 3.2] (要有已部署的測試環境) 在測試環境演練失敗與復原並記錄實際結果：在分支上暫時引用不存在的 secret 名稱後部署，確認在更新 stack 之前失敗而原本的 Key 不變；部署一個會失敗的 stack 變更，確認自動復原，而且記錄的提交也復原；依 design「API 不可被取代或刪除」把 API 的 logical ID 改名後部署，確認被 stack policy 擋下並復原；退回前一版；一分鐘送出 600 個憑證請求。讓 spec「Provider keys reach the secret store only through a deployment」與「Load and cost of the backend are bounded」成立。驗證：每項演練的結果與時間寫進紀錄，暫時的修改都已還原；歷次部署後主機名稱相同，四條路由在每次失敗的部署後都照常回 401；stack policy 沒有擋下改名時，改用 design 寫明的變更集檢查再演練一次；抵達函式的憑證請求少於 150 個；以 `sk-ant-` 開頭的文字與 24 位十六進位的樣式搜尋部署 log 與產物，沒有符合。
- [ ] 3.4 [after: 3.2] (SNS topic 由第一次部署建立) **使用者**：完成 design「使用者要做的事」表中「測試環境部署後」的兩列 (訂閱警報 email、建立第二把測試用的 Anthropic Key 並更新 `backend-test` 的 secret)。驗證：主對話以唯讀指令確認訂閱狀態是已確認，GitHub 顯示該 secret 的更新時間晚於 3.2 的部署。
- [ ] 3.5 [after: 3.3, 3.4] (使用同一個測試環境，避免和節流演練互相干擾；要有新的 Key 與訂閱) 依 design「撤換與疑似外洩的處理」重新執行最近一次部署，確認重新執行是否讀到新的 secret，讀不到時改用只修改模板註解的提交觸發；接著在分支上暫時把冒煙測試的次數參數設為 201，實際觸發一次發放量警報，其餘的警報以設定警報狀態確認通知內容。讓 spec「A provider key is replaced without an app release」與「Problems raise an alarm」成立。驗證：冒煙測試確認發放的是新的 Key；部署的摘要寫明 ExchangeRate-API 的 Key 已驗證；以格式正確但無效的 token 請求一次，App 驗證被拒的指標出現資料點；每個警報的指標名稱與維度確實有資料點，SNS 的送達數量等於觸發次數；紀錄寫下每個警報的觸發方式與時間。
  - spectra-exclude: backend-deployment / Replacing the AI provider key | 在測試環境實際撤換一次

## 4. 正式環境

- [ ] 4.1 [after: 3.5] (操作手冊要寫演練後確認的做法) 更新 `apps/backend/README.md` (環境、部署、撤換、疑似外洩、停止發放、停用、回復與回復前的契約比對、正式部署後以 App 開一次匯率頁、與 OIDC provider 的關係)、`apps/backend/CLAUDE.md` (正式部署只由使用者核准、Key 不進指令列與 log、API 資源不可取代、回復不可越過已有 App 依賴的契約、依 design「帳號資訊不進公開 repo」的規則) 與根目錄 `README.md`。讓 spec「Cloud identifiers stay out of the public repository」成立。驗證：以 12 位數字與 `execute-api` 搜尋整個 repo 沒有真實值；操作手冊的每個步驟都在 3.2 至 3.5 執行過，沒執行過的標明；未登入 GitHub 開啟一次部署 log，看不到帳號 ID 與主機名稱。
  - spectra-exclude: backend-deployment / The key is suspected to have leaked | 操作手冊的步驟，由人執行
  - spectra-exclude: backend-deployment / The new exchange rate key could not be confirmed | 同上
  - spectra-exclude: backend-deployment / Searching the repository | 以搜尋整個 repo 確認
- [ ] 4.2 [after: 4.1] (文件和程式一起合併) 開 PR (`features/backend-deployment` → `features/kmp-3.0.0`)，由未參與實作的審查者審查完整差異，CI 與審查都通過後合併。驗證：合併後的部署在測試環境通過，正式環境的 job 停在等待核准，主對話沒有核准它。
- [ ] 4.3 [after: 4.2] (正式環境的部署從合併後的分支執行) **使用者**：完成 design「使用者要做的事」表中「正式部署前」的各列，依 design「正式的 Anthropic Key 上傳前先設好花費上限」設定工作區，最後在 GitHub 核准正式部署。讓 spec「A production provider key is uploaded only after its spending limit is confirmed」成立。驗證：在 GitHub 輸入正式的 Key 之前，使用者回覆確認三項 (工作區只給正式環境使用、每月上限與通知、不含選單模型的模型群組速率上限為 0)，日期寫進 `decisions.md`；主對話以唯讀指令確認 Lambda 並行上限已提高、`backend-production` 的 secret 名稱齊全；`01-backend-service` 的紀錄有選單內每個模型的實測結果，每個模型六次都通過，沒通過的已依使用者的決定處理，在那之前主對話不請使用者核准。上限還沒核准時先問使用者要繼續等，或先不保留並行就上線，決定與日期寫進 `decisions.md`；選後者時把核准後補上保留並行列為待辦。
  - spectra-exclude: backend-deployment / The spending limit is missing | 開發者在供應商網站的確認，寫進 `decisions.md`
  - spectra-exclude: backend-deployment / The spending limit is removed later | 同上，操作手冊寫明處理方式
  - spectra-exclude: backend-deployment / A stolen key is used with a model outside the menu | 由 Anthropic 工作區的速率上限執行；核准前由開發者確認設定
- [ ] 4.4 [after: 4.3] (使用者核准後才有正式環境) 驗證正式環境。驗證：部署流程的冒煙測試確認四條路由無 token 皆 401；匯率更新成功；以唯讀指令確認終止保護開啟、stack policy 已套用、`api` 函式保留 20 個並行數 (使用者決定先不保留時，確認紀錄有這個決定)、接受的 App ID 只有 iOS App 一個。
  - spectra-exclude: backend-deployment / Deleting the production stack by mistake | 終止保護由 AWS 執行；以唯讀指令確認已開啟
  - spectra-exclude: backend-deployment / The debug token of the workflow is used against production | 正式環境的清單不含測試用的 App ID，由 `TestAppIDsMustMatchTheirPlatform` 測試；4.4 以唯讀指令確認
- [ ] 4.5 [after: 4.4] (正式環境的 SNS topic 由部署建立) **使用者**：訂閱正式環境的警報 email，並寄信向 ExchangeRate-API 確認條款 (design「Open Questions」)。驗證：主對話以唯讀指令確認訂閱狀態是已確認；使用者回覆寄出日期。對方的答覆不阻擋本 change 結束，記為 App 送審前的待辦。
- [ ] 4.6 [after: 4.5] (兩個環境都驗證完成) 以 `/spectra-archive` 歸檔 (短命分支加自己的 PR)。驗證：`spectra list` 不再列出本 change；最後的回覆指向 `decisions.md`，並列出仍待使用者完成的事 (ExchangeRate-API 的答覆；自訂網域在 `13-finalize-ios-3-0-0` 上架前再詢問)。
