三個後端 change 的第一個，只新增後端程式與契約，全部在本機與 CI 驗證，不需要任何帳號操作。只有 1.4 會用到真的 Key：以使用者本機已設定的 Anthropic Key 實測模型，費用最多約 US$3 (計算值)。後面兩個是 `02-backend-deployment` 與 `03-ios-backend-credentials`。

**分工**：實作者為主對話。審查者為沒有參與實作的 agent，依當下 `hc ls` 或子代理挑選；架構面另由 `fable-arch-reviewer` 審查 (新的模組與跨平台契約)。

**分支、提交與 PR**：從 `features/kmp-3.0.0` 切出 `features/backend-service`，PR 目標是 `features/kmp-3.0.0`。比照 `kmp-migration-governance`「Decisions made on the user's behalf are recorded for later review」：審查與測試通過後直接提交、推送與開 PR，CI 與審查都通過後由主對話合併；代選的決定寫進本目錄的 `decisions.md`。

**TDD**：每個 task 先寫會失敗的測試，再寫實作。

**平行組**：
- `apps/backend/go.mod` 是熱點檔，只有 2.1、3.2、4.3 會加相依，依序進行。
- 1.3 完成後，2.1 (`internal/appcheck/`)、3.1 (`internal/rates/` 的上游與判斷)、4.1 (`internal/aimodels/`)、4.2 (`internal/credential/`) 改的檔案不重疊，可以平行。
- `cmd/api/main.go` 只在 5.1 組裝。
- 1.4 不留下任何檔案改動，可以和 1.2、1.3 同時進行。

## 1. 骨架與契約

- [x] 1.1 開工確認：`features/kmp-3.0.0` 是最新、`.github/workflows/ci.yml` 沒有其他進行中的 PR 在改 (有的話先等它合併)，而且 `changes` job 的 `report` 已排除 Markdown (`':(exclude)*.md'`)，本機 `go version` 為 1.27 以上；切出 `features/backend-service`。依 design「API Key 改由後端提供 (使用者決定)」與「後端語言用 Go (使用者決定)」核對使用者的決定沒有改變。驗證：紀錄寫下基底提交、Go 版本與 CI 檔案的狀態。
- [x] 1.2 [after: 1.1] (要先有分支) 依 design「專案位置與模組劃分」建立 `apps/backend/`，第一個檔案是 `CLAUDE.md` (硬規則：每條路由都要驗證 App Check、`/v1` 只增不改、錯誤與 log 不含 Key 與雲端資源名稱、只有排程能查上游、匯率不轉浮點數、改契約要同時改樣本與它的 `future/` 版本、收到不認得的欄位要忽略、JSON key 一律 camelCase、帳號 ID 與 ARN 不進 repo)，再建立 `README.md`、`go.mod` 與可以編譯的兩個 `main.go`；`.gitignore` 加上建置產物；依 design「後端檢查接在既有的 CI」在 `ci.yml` 加 `backend-tests` job，以 `changes` job 新增的 `report backend apps/backend shared/backend-contract .github` 判斷要不要執行。讓 spec「Backend checks run in continuous integration」成立。驗證：`cd apps/backend && go vet ./... && go test -race ./...` 0 失敗；兩個指令以 `GOOS=linux GOARCH=arm64` 編譯成功；PR 上故意加入一個會失敗的測試時 `backend-tests` 失敗，移除後通過；只改 `apps/ios/`，以及只改 `apps/backend/README.md` 的提交，都會略過這個 job。
  - spectra-exclude: ci-guardrails / A backend test fails | workflow 的行為無法在專案的測試內執行；在 PR 上以故意失敗的測試實測
  - spectra-exclude: ci-guardrails / A contract sample changes | 同上；以拋棄式 clone 執行 workflow 的判斷步驟，改到樣本時後端檢查會執行，輸出和樣本不同時失敗由 `TestRoutesMatchContractSamples` 等測試負責
  - spectra-exclude: ci-guardrails / A pull request changes only iOS code | 同上；判斷步驟的結果是略過，另在 PR 上實測
  - spectra-exclude: ci-guardrails / A pull request changes only backend documents | 同上；判斷步驟的結果是略過，另在 PR 上實測
  - spectra-exclude: ci-guardrails / Running on a fork without secrets | `ci.yml` 沒有讀取任何 secret，以搜尋 `secrets.` 確認
  - spectra-exclude: backend-api-access / A sample is changed | workflow 的行為無法在專案的測試內執行；判斷步驟在只改樣本時回報後端與 iOS 都要執行
- [x] 1.3 [after: 1.2] (要先有 Go module) 依 design「契約樣本放 `shared/backend-contract/`」與「API 契約與錯誤格式」新增 `shared/backend-contract/` (README、樣本與 `future/` 的未來版樣本)，並實作 `internal/httpapi`：四條路由、把資料組成回應、錯誤格式、`Cache-Control: no-store`、4 KB 的請求上限，以及依 design「Log 只記診斷需要的欄位」寫的 log；驗證器、匯率、選單與憑證都以介面注入，介面交換的是資料，不是組好的 JSON 文字。README 寫明匯率字串的寫法、Base64 的寫法，以及用戶端要忽略不認得的欄位與供應商。讓 spec「Errors have one documented shape and reveal no internals」、「Field names in JSON bodies are camelCase」、「Published routes stay compatible with released apps」、「Backend logs carry only diagnostic fields」與「Backend responses are not stored by HTTP caches」成立。驗證：以替身呼叫四條路由，輸出和樣本相同；`future/` 的每一份去掉多出來的欄位與供應商後和基本樣本相同，只改其中一份時測試失敗並指出檔案；多帶一個不認得欄位的憑證請求照常處理；錯誤代碼表的九列各有一個測試；把任一欄位改名時測試失敗；樣本的 key 都是 camelCase (`rates` 的幣別代碼除外)，故意放入 `updated_at` 時測試失敗並指出檔案與欄位；以 `public_key` 取代 `publicKey` 的請求回 400 `invalid_request`；以已知的假 token、假公鑰與假 Key 搜尋 log 與錯誤回應，沒有結果。
- [x] 1.4 [after: 1.1] (要先確認基底) 依 design「模型選單是版本庫內的設定檔」實測 `claude-haiku-5-5`、`claude-sonnet-5-6` 與 `claude-opus-5-6`：以量完即刪的探針測試，在 iPhone 17 模擬器的單元測試 host 呼叫 `AISummaryService.liveValue`，每個模型各用 8 筆範例訂單與 200 個品項的提示執行三次，記錄第一段文字與完成的秒數、字數，以及有沒有失敗。Key 由 App 自己從本機設定讀取，主對話不讀取也不印出它。驗證：18 次的結果寫進紀錄；一個模型六次都在 30 秒內完成而且沒有失敗才算通過；有模型沒通過時，先把 design 列出的三種做法交給使用者決定，再以 `/spectra-ingest` 依結果更新 design 的初始內容 (spec 不寫死有哪些模型)；`git status --short` 沒有探針測試。
  - 2026-12-25 執行 18 次，全部在 0.5 秒內以額度已用完被 Anthropic 拒絕，沒有量到速度。等使用者處理帳號額度後重跑；提示內容與測試程式都已確認可用。
  - PR 不等這一項就合併，改為擋下第一次正式部署 (`02-backend-deployment` 的 4.3)；理由見 `decisions.md` 的 G2。
  - 2026-12-25 使用者提高用量限制後重跑，18 次都完成，三個模型都通過，最慢的一次是 25.6 秒；數字見 `decisions.md` 的 G2。

## 2. 驗證呼叫者

- [x] 2.1 [after: 1.3] (實作 1.3 宣告的介面，並修改 `go.mod`) 依 design「以官方 SDK 驗證 App Check，另檢查 App ID」實作 `internal/appcheck`：官方 SDK、允許的 App ID 清單、超過 10 分鐘才重新載入公鑰、建立失敗至少隔 5 秒再試、設定為空時拒絕啟動。讓 spec「Every backend route accepts only requests that carry a valid App Check token」成立。驗證：以測試產生的 RSA 金鑰與本機公鑰端點涵蓋「verification outcomes」的七列；公鑰輪替後的有效 token 通過；一分鐘內 100 個無效 token 的公鑰下載次數為 0；以注入的時間測試，不等待真實時間。

## 3. 匯率與幣別清單

- [x] 3.1 [after: 1.3] (輸出格式要和契約樣本一致) 依 design「匯率由排程更新，請求只讀已存的資料」實作 `internal/rates` 的上游查詢 (`Authorization` 標頭、10 秒逾時、以原始文字保留匯率)、匯率寫法的檢查與改寫、更新判斷、強制查詢，以及失敗分類。讓 spec「Exchange rates are refreshed on a schedule and never by an app request」、「A failed refresh keeps the stored data」與「Rates keep the exact decimal text of the provider」成立。驗證：以本機假上游涵蓋「which provider calls a run makes」的五列、「failure categories」的每一列、空清單、缺少公布時間、基準幣別不符；「provider number to returned text」的六列結果相同；0、負數、16 位整數與 21 位小數的匯率各自只少那個幣別，log 有幣別代碼；全部不合格時舊資料不變而且執行失敗；請求網址不含 Key。
- [x] 3.2 [after: 2.1, 3.1] (與 2.1 都改 `go.mod`；要用 3.1 的型別) 實作 DynamoDB 的讀寫 (存欄位，不存組好的回應) 與 `cmd/refresh-rates`，並接上兩條查詢路由。讓 spec「The rates route returns stored rates with their publication time」與「The currency list is served from stored data」成立。驗證：以本機假端點檢查 AWS SDK 送出的表名、鍵與欄位，寫入後讀回的資料相同；匯率與幣別清單從假的上游回應經更新、記憶體內的儲存到處理函式，輸出和契約樣本相同；沒有資料時兩條路由回 503 `rates_unavailable`；兩天前的資料照常回傳並帶原本的 `updatedAt`；一項更新失敗時另一項仍寫入，而且該次執行回報失敗、每一項的分類與是否已有舊資料。

## 4. AI 模型選單與憑證

- [x] 4.1 [after: 1.3, 1.4] (輸出格式要和契約樣本一致；只放 1.4 通過的模型) 依 design「模型選單是版本庫內的設定檔」實作 `internal/aimodels`。讓 spec「The backend provides the menu of selectable AI models」成立。驗證：`models.json` 的模型等於 1.4 通過的模型，預設是 `claude-haiku-5-5`；以測試專用的假選單經處理函式的輸出和契約樣本相同，改動 `models.json` 時這個測試不受影響；以錯誤的選單 (未知的預設、重複的識別碼、空白名稱、沒有模型) 測試，每種都回報供應商名稱。
  - spectra-exclude: backend-ai-service / A candidate model is too slow for one app | 這是把模型放進選單之前的人工實測規則，結果寫在紀錄；程式沒有對應的分支
- [x] 4.2 [after: 1.3] (輸出格式要和契約樣本一致) 依 design「AI 摘要金鑰以 HPKE 封裝後回傳」實作 `internal/credential`，並產生 `shared/backend-contract/sealed-key.json`。讓 spec「The provider key leaves the backend only sealed to the requesting app instance」成立。驗證：從樣本內的私鑰導出的公鑰和樣本的公鑰相同，並以這把私鑰解出明文；換私鑰或換 `info` 都解不開；同一公鑰兩次的結果不同；用一次性的 Swift 程式以 CryptoKit 導出公鑰並解開同一份樣本，結果寫進紀錄。
- [x] 4.3 [after: 3.2, 4.1, 4.2] (與 3.2 都改 `go.mod`；路由要用選單與封裝) 依 design「讀取金鑰的快取與失敗處理」實作 `internal/secret`，並接上 `POST /v1/ai-credentials`。讓 spec「A credential request is validated before the key is read」與「The provider key is read from the secret store with a bounded cache」成立。驗證：「request validation」的七列都有測試，被拒絕的請求沒有讀取 Secrets Manager；以注入的時間涵蓋 5 分鐘快取、重新讀取失敗時沿用舊值、沒有值時 30 秒內只讀一次；強制查詢的匯率更新在快取有效時仍重新讀取，並回報所用 Key 的版本識別碼；空字串與含換行的 Key 視為失敗。

## 5. 組裝與收尾

- [x] 5.1 [after: 4.3] (所有套件完成才能組裝) 依 design「兩個 Lambda 函式，各自只拿到需要的權限」組裝 `cmd/api` 與 `cmd/refresh-rates`，缺少必要環境變數時啟動失敗並指出變數名稱。驗證：以 API Gateway 的事件樣本呼叫組裝後的 handler (含 Base64 編碼的內容與小寫的標頭名稱)，四條路由走完全程；`cmd/api` 的程式沒有引用 ExchangeRate-API 的 Key 設定，`cmd/refresh-rates` 沒有引用 Anthropic 的 (以測試或 `grep` 確認)；兩個執行檔的大小寫進紀錄。
- [x] 5.2 [after: 5.1] (文件描述完成後的內容) 依根目錄 `CLAUDE.md`「文件同步」更新 `README.md` (專案結構與平台導覽加上 `apps/backend/`)、`shared/README.md` (`backend-contract/`)、`apps/backend/README.md`。讓 spec「Deployable units are rooted under apps/」(MODIFIED) 與「Reserved future directories are documented, not stubbed」(MODIFIED) 成立。驗證：`ls apps` 只有 `backend` 與 `ios`；逐列檢查 `git status --short`，結論寫進紀錄。
  - spectra-exclude: monorepo-layout / Locating the Apple project after restructure | 目錄位置，路徑不對時 iOS 的建置與 CI 會失敗
  - spectra-exclude: monorepo-layout / Locating the Apple project after restructure / directory relocation mapping | 同上，本 change 沒有移動這些目錄
  - spectra-exclude: monorepo-layout / iOS and iPadOS both build after relocation | 建置結果由 CI 的 iOS 工作確認，本 change 沒有改 Xcode 專案
  - spectra-exclude: monorepo-layout / Locating the backend service | 目錄位置，CI 的後端檢查以 `apps/backend/go.mod` 執行，契約測試讀取 `shared/backend-contract/`
  - spectra-exclude: monorepo-layout / Reading the layout contract | 文件內容，以人工核對 README
  - spectra-exclude: monorepo-layout / No placeholder directories on disk | 目錄狀態，以 `ls apps shared` 確認
- [x] 5.3 [after: 5.2] (審查完整的改動) 由未參與實作的審查者以 `/code-review` 審查完整差異，`fable-arch-reviewer` 審架構，另跑 `/spectra-audit` 檢查驗證、加密與 log。驗證：審查者、每項發現與處理結果寫進 `decisions.md`；必修項目修完後受影響的測試 0 失敗。
- [x] 5.4 [after: 5.3] (審查通過才能合併；1.4 與 4.1 完成後才歸檔) 開 PR (`features/backend-service` → `features/kmp-3.0.0`)，CI 與審查都通過後合併；接著以 `/spectra-archive` 歸檔 (短命分支加自己的 PR)。驗證：合併後的提交 CI 全部通過；`spectra list` 不再列出本 change；最後的回覆指向 `decisions.md`。
  - PR #42 於 2026-12-25 合併，合併後的提交 `d9e4fb83` CI 全部通過。歸檔放在自己的 PR，合併後才算全部完成。
