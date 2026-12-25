## Context

- 現況：iOS App 在建置時把 `EXCHANGE_RATE_API_KEY` 與 `ANTHROPIC_API_KEY` 從 `Config.xcconfig` 寫進 `Info.plist`，執行時讀回。匯率由 App 直接查 ExchangeRate-API，AI 摘要由 LKAIKit 直接呼叫 Anthropic。
- 現有規則：`api-key-handling` 接受內嵌 Key 的前提是「產品不散佈到開發者以外」。3.0.0 上架後這個前提不成立。`13-finalize-ios-3-0-0` 原本決定改寫前提、繼續內嵌，本 change 依使用者的新決定改走後端。
- 使用者的決定 (2026-12-24)：

| 主題 | 決定 |
| --- | --- |
| 後端語言 | Go |
| 匯率 | 後端帶 Key 查詢並存下結果，App 只向後端拿匯率與幣別清單，Key 不離開 AWS |
| AI 摘要 | 後端把 Anthropic Key 加密後交給 App，App 存進 Keychain，LKAIKit 照舊直接呼叫 Anthropic。使用者知道 Keychain 的內容仍可被取出後，仍選這個做法 |
| AI 模型 | 由後端提供可選擇的模型選單；保留 `13-finalize-ios-3-0-0` 的「使用者自填 AI 摘要金鑰」 |
| 驗證呼叫者 | Firebase App Check (iOS 用 App Attest，Android 用 Play Integrity) |
| AWS 帳戶 | 沿用現有帳戶 |

- 外部事實 (2026-12-24 查官方文件)：
  - Anthropic 的 API Key 文件要求 Key 不要放進用戶端程式；它提供工作區每月花費上限、各模型速率上限 (可設為 0)、停用與刪除 Key。
  - ExchangeRate-API 的認證文件建議由自己的伺服器定期查詢、存下來再提供給使用者。免費方案每月 1,500 次、資料每天更新一次。它的條款禁止把資料提供給「以程式自動取得匯率」的產品或服務，所以匯率路由也必須驗證呼叫者，不能成為公開的匯率 API。
  - App Check 沒有 OIDC discovery 文件，API Gateway 內建的 JWT 驗證器不能驗它的 token，要在 Lambda 內驗。官方有 Go、Python、Node.js 與 Java 的 SDK。
- 本機實驗 (2026-12-24，Go 1.27.5，macOS)：
  - Go 標準函式庫 `crypto/hpke` 封裝的資料，CryptoKit 的 `HPKE.Recipient` 能解開；`info` 不同時解不開。
  - 官方 App Check Go SDK 不需要 Google 的服務帳號就能驗 token；建立驗證器 67 ms (含下載公鑰)；`linux/arm64` 執行檔 32.5 MB，壓縮後 9.7 MB。

## Goals / Non-Goals

**Goals:**

- 一個可以在本機與 CI 完整測試的 Go 服務，提供匯率、幣別清單、AI 模型選單與加密後的 AI 摘要 Key。
- App 與後端之間的契約寫成檔案，Go、Swift 與 Kotlin 的測試讀同一份。
- 接受外部請求的程式拿不到 ExchangeRate-API 的 Key。

**Non-Goals:**

- AWS 資源、部署與後端使用的真 Key (`02-backend-deployment`)。
- iOS App 的改動 (`03-ios-backend-credentials`)。
- 後端代為呼叫 AI、使用者帳號、帳本資料的雲端功能。

## Decisions

### API Key 改由後端提供 (使用者決定)

**Supersedes**: 13-finalize-ios-3-0-0 / 內建金鑰與上架 (使用者決定)

- 原決定 (2026-12-22) 維持建置期注入的內建 Key，並寫明「日後可能改由後端提供金鑰，3.0.0 之後另開 change」。使用者把時點提前到 3.0.0，內容見 Context 的表。
- 各項未採用的做法：
  - 匯率：把 ExchangeRate-API 的 Key 也交給 App。所有使用者會共用每月 1,500 次的額度，使用者一多就用完。
  - AI 摘要：由 Lambda 代為呼叫 Anthropic (Key 不離開 AWS，但摘要的串流要經過後端，LKAIKit 也要改)；短效 token (Key 不會長期留在裝置上，但 LKAIKit 要改)。使用者了解差異後選擇發放 Key。
  - AI 摘要不經過後端：App 以 App Attest 直接向 Anthropic 換 1 小時有效的 token，由 Anthropic 的 Swift 套件 Claude for Foundation Models 提供。使用者審閱時提出並比較，仍選擇由 Lambda 提供：日後要支援 LKAIKit 的三家供應商 (Anthropic、OpenAI、Gemini)，這個做法只適用 Anthropic；它要求 iOS 27，而 iPhone 12 開發機會留在 iOS 26。它也只能在 Apple 的實機使用，套件仍是 beta。
  - 驗證呼叫者：自行驗證 App Attest 與 Play Integrity (兩個平台各寫一套伺服器驗證)；先不驗證、只設用量上限。
  - 帳戶：另開新的 AWS 帳戶。
- 已知的代價：能通過 App Check 的真實裝置仍可取出 Anthropic Key 使用。損失由 Anthropic 工作區的每月花費上限封頂 (`02-backend-deployment` 的上線條件)，外洩時直接停用舊 Key。
- 日後加入 OpenAI 與 Gemini (不在本次範圍)：契約以供應商代碼區分，路由與格式不用改；App 使用的 LKAIKit 0.1.0 已支援三家。屆時另開 change 加入各家的 Key、選單內容、App 的供應商選項與對應的 client，並出新版 App；已安裝的舊版會忽略不認得的供應商。
  - 發放 Key 的前提要逐家確認：每月花費達到上限後會停止請求，而且能限制可用的模型。2026-12-24 查官方文件：OpenAI 的專案兩者都有，花費上限要另外開啟強制；Gemini 的專案花費上限標示為實驗性功能，文件沒有寫明達到後會不會停止請求，也沒有提到限制模型。
  - 不符合前提的供應商不發放 Key，改由後端代為呼叫或使用短效憑證。
- 決策來源：使用者決定 (2026-12-24)。

### 後端語言用 Go (使用者決定)

| 語言 | App Check 官方 SDK | Lambda 執行方式 | 評估 |
| --- | --- | --- | --- |
| **Go** | 有 | 單一執行檔，`provided.al2023` | HPKE 在標準函式庫；使用者另一個專案已有 Go Lambda 與 CD 的做法可沿用；冷啟動 181 至 356 ms |
| Python | 有 | 內建 runtime | 開發快；冷啟動 546 至 606 ms；HPKE 要加套件 |
| TypeScript | 有 | 內建 runtime | 依賴數量多，要持續更新；沒有其他部分使用 |
| Kotlin (JVM) | 有 (Java) | 內建 runtime | 和 `shared/` 同語言，但 `shared/` 沒有 JVM 目標，不能直接共用；冷啟動要靠 SnapStart |
| Rust | 沒有 | 單一執行檔 | 最快，但要自己寫 App Check 驗證，維護成本高 |
| Swift | 沒有 | AWS 的 runtime 仍是實驗性 | 和 iOS 同語言，但支援不成熟，也要自己寫驗證 |

- 冷啟動數字取自使用者另一個專案的實測紀錄，兩者記憶體設定不同 (Go 2048 MB、Python 1024 MB)，只能當參考。本服務的冷啟動在 `02-backend-deployment` 的測試環境實測。
- 決策來源：使用者決定 (2026-12-24)，比較由主對話整理。

### 專案位置與模組劃分

```text
apps/backend/
├── CLAUDE.md                 # 後端的硬規則，第一個建立的檔案
├── README.md                 # 開發、測試與契約說明
├── go.mod
├── cmd/
│   ├── api/                  # 回應 App 請求的 Lambda
│   └── refresh-rates/        # 定時更新匯率的 Lambda
└── internal/
    ├── httpapi/              # 路由、把資料組成回應、錯誤格式、log；只依賴自己宣告的介面
    ├── appcheck/             # 驗證 App Check token
    ├── rates/                # 查上游、判斷是否更新、DynamoDB 讀寫
    ├── secret/               # Secrets Manager 讀取與快取
    ├── credential/           # HPKE 封裝
    └── aimodels/             # 模型選單 (models.json 以 go:embed 編入)
```

- 依賴方向：`cmd/*` 組裝 → `internal/httpapi` 只認得介面 → 其他套件互不引用。單元測試以替身取代介面，不需要 AWS 或 Firebase。
- 不引入 HTTP 框架：HTTP API 已把請求對應到 `RouteKey` (例如 `GET /v1/currencies`)，以 `switch` 對應處理函式即可。
- 時間由參數傳入 (`func() time.Time`)，符合根目錄 `CLAUDE.md` 的依賴注入規則。
- 決策來源：主對話代選。

### 兩個 Lambda 函式，各自只拿到需要的權限

| 函式 | 觸發 | 能讀的 Key | 匯率資料表 |
| --- | --- | --- | --- |
| `api` | App 的請求 | Anthropic | 只讀 |
| `refresh-rates` | 定時排程 | ExchangeRate-API | 讀寫 |

- 理由：接受外部請求的函式就算有漏洞，也拿不到 ExchangeRate-API 的 Key，也不能改匯率。
- 未採用：每條路由一個函式 (四個冷啟動、四份設定，權限沒有更細)；單一函式 (兩把 Key 在同一處)。
- 權限的實際設定在 `02-backend-deployment`；本 change 以各自的 `main.go` 只讀自己需要的環境變數呈現。
- 決策來源：主對話代選。

### API 契約與錯誤格式

- request 與 response body 的 JSON key 一律 camelCase，Swift 與 Kotlin 的屬性名稱可以直接對應，不必另寫轉換。
  - 資料表欄位、`models.json` 與 `sealed-key.json` 用同一種寫法。
  - 不受此限：`rates` 內的 key 是幣別代碼 (資料)，維持大寫；錯誤代碼是值，維持 snake_case；上游的欄位名稱照上游。
- `GET /v1/exchange-rates/TWD`：匯率是十進位字串，用戶端不會誤用浮點數解析 (匯率經過浮點數會讓報價差 1 元)。

```json
{ "base": "TWD", "updatedAt": 1766534401, "nextUpdateAt": 1766620801,
  "source": "ExchangeRate-API",
  "rates": { "JPY": "4.7123", "TWD": "1", "USD": "0.03174" } }
```

- 匯率字串只有一種寫法：1 至 15 位整數 (除了單獨的 `0` 之外不以 0 開頭)，可以再接小數點與 1 至 20 位小數，而且大於 0；沒有正負號、指數、千分位與空白。最多 35 位數字，低於 Swift `Decimal` 的 38 位有效數字，兩個平台讀到的值相同。
- `source` 是匯率供應商的顯示名稱，選填。App 有這個欄位才顯示來源，沒有時不指名：供應商寫在 App 裡的話，後端換供應商後，已安裝的 App 會顯示錯誤的來源。

- `GET /v1/currencies`：App 目前只用幣別代碼，不傳名稱。

```json
{ "updatedAt": 1766534401, "codes": ["AED", "JPY", "TWD", "USD"] }
```

- `GET /v1/ai-models`：

```json
{ "providers": [ { "id": "anthropic", "defaultModel": "claude-haiku-5-5",
    "models": [ { "id": "claude-haiku-5-5", "name": "Claude Haiku 5.5" } ] } ] }
```

- `POST /v1/ai-credentials`：`publicKey` 是 32 bytes X25519 公鑰的 Base64，`sealedKey` 是「32 bytes 封裝金鑰接密文」的 Base64。兩者都用標準字母表並以 `=` 補齊 (RFC 4648 第 4 節)，不換行；網址用的字母表或沒有補齊的寫法回 400。

```json
{ "provider": "anthropic", "publicKey": "<Base64>" }
{ "provider": "anthropic", "sealedKey": "<Base64>", "refreshAfter": 86400 }
```

- 錯誤一律是 `{"error":{"code","message"}}`，代碼表見 spec `backend-api-access`。API Gateway 自己回的錯誤 (429、404、5xx) 沒有這個格式，所以用戶端一律先看狀態碼。
- 所有回應帶 `Cache-Control: no-store`：App 有自己的快取與過期規則。
- 收到不認得的欄位時一律忽略，用戶端與後端都是。`/v1` 只增不改的前提就是舊版 App 讀得懂多出來的欄位：Swift 的 `Decodable` 本來就會忽略，Kotlin 的 kotlinx.serialization 預設會丟錯，要另外設定 (`15-android-feature-screens`)。
- 未採用 OpenAPI 加程式碼產生器：四條路由要替三種語言各維護一套產生工具，成本高於手寫；契約由樣本與測試固定。
- 決策來源：JSON key 用 camelCase 是使用者決定 (2026-12-24)，其餘由主對話代選；匯率寫法、`source`、Base64 寫法與忽略不認得的欄位依架構審查的建議加入，使用者同意寫進規格 (2026-12-25)。

### 契約樣本放 `shared/backend-contract/`

- 內容：
  - `README.md`：路由、欄位與命名規則、匯率字串的寫法、Base64 的寫法、錯誤代碼、HPKE 參數、相容規則 (包含忽略不認得的欄位)。
  - 每條路由的回應樣本、`ai-credentials-request.json` 與 `error.json`；另有沒有 `source` 的匯率與不認得的錯誤代碼兩份。
  - `rate-strings.json`：可以與不可以使用的匯率寫法，後端與每個用戶端的測試都讀同一份。
  - `future/`：每個回應樣本的「未來版」，每一層物件各多一個不認得的欄位，模型選單另多一個帶有不認得欄位的供應商。Go、Swift 與 Kotlin 的測試都要從兩份讀出相同的結果；Go 的測試另外確認，去掉多出來的內容後兩份相同，避免只改到其中一份。
  - `sealed-key.json`：測試用的私鑰、對應的公鑰、`info`、封裝後的內容與明文 (明文是明顯的假字串)。各用戶端的測試先以自己的函式庫從私鑰導出公鑰，和樣本相同才算通過，這樣公鑰的位元組順序與 Base64 寫法也有驗證。
- Go 的測試以固定輸入呼叫真的處理函式，和樣本比對；`sealedKey` 每次不同，改以 `sealed-key.json` 驗證能否解開。
- 匯率與幣別清單的比對走完整條路：假的上游回應 → `refresh-rates` 的更新 → 記憶體內的儲存 → 處理函式 → 樣本。只在處理函式注入固定資料的話，寫入與讀出的格式不一致時測試不會失敗。
- 模型選單的樣本由測試專用的假選單產生 (供應商 `anthropic`，模型名稱是明顯的假名稱)，實際的選單改變時樣本不用跟著改。
- 不放 `shared/fixtures/`：那裡的每個 `.json` 都必須剛好由一個 Gradle 模組驗證 (`checkParityFixtures`)，契約樣本則是由 Go、Swift 與 Kotlin 共用。
- 不放 `apps/backend/`：iOS 單元測試只在 `apps/ios/`、`shared/` 或 `.github/` 有變動時執行，放在 `shared/` 才會在契約改變時一起跑。代價是共用模組的 iOS 模擬器測試也會跟著跑。
- 決策來源：主對話代選。

### 以官方 SDK 驗證 App Check，另檢查 App ID

- 使用 `firebase.google.com/go/v4` 的 `appcheck`：以 `option.WithoutAuthentication()` 建立，不需要服務帳號。SDK 驗簽章、期限、簽發者與對象；它不檢查 App ID，所以另以設定的允許清單比對。
- 公鑰更新：SDK 在背景每 6 小時更新一次，但 Lambda 閒置時程式是暫停的，不能依賴它準時執行。因此 token 驗證失敗而公鑰已載入超過 10 分鐘時，重新建立驗證器並再驗一次；10 分鐘內不重複下載，亂送 token 的人不能讓後端一直下載公鑰。
- 建立驗證器失敗時回 503 `verification_unavailable`，至少隔 5 秒才再試。
- 建立驗證器時傳入的 context 只限制第一次下載，不用單一請求的 context：下載的公鑰由之後的請求共用，不該跟著一個請求取消。
- 未採用：以 `golang-jwt` 自行驗證 (相依少、執行檔小，但驗證規則要自己跟著 Firebase 更新)；一次性 token 防重放 (仍是 beta，而且需要 Google 服務帳號，會多一把要保管的憑證)。沒有防重放的影響是：被攔截的 token 在過期前 (預設 1 小時) 可以重複使用。
- 決策來源：主對話代選。

### 匯率由排程更新，請求只讀已存的資料

- `refresh-rates` 每小時執行一次，過了上游回報的下次更新時間 (`time_next_update_unix`) 才查詢；幣別清單每 24 小時查一次。公布超過 48 小時的匯率一律視為到期，上游給錯下次更新時間時不會永遠停在舊的匯率；公布時間在未來超過 1 小時的回應視為無法使用，不存下。
- 上游用量 (計算值)：正常情況每月約 62 次 (31 天，匯率與幣別清單各一次)。就算上游每次都失敗、每小時都重查，最多 31 × 24 × 2 = 1,488 次，仍低於免費方案的 1,500 次。日後升級到每小時更新的方案時不必改程式。
- 失敗時保留舊資料，並讓這次執行以失敗結束，監控才看得到。匯率與幣別清單各自處理，一項失敗不影響另一項。
- 失敗的執行回報每一項的分類 (見 spec `backend-exchange-rates` 的表) 與是否已有舊資料。部署流程靠它分辨「供應商暫時不能用」與「我們自己的設定或程式有錯」(`02-backend-deployment`)。
- 部署流程可以要求「一定查詢上游」的執行 (事件內容 `{"force": true}`)：平常的執行在資料還沒到期時不查上游，剛換上的 Key 有沒有效就看不出來。這種執行另外從 Secrets Manager 重新讀取 Key，並回報所用 Key 的版本識別碼 (`VersionId`)，供部署流程和剛寫入的版本比對。App 的請求碰不到這個函式。
- 保存在 DynamoDB 的一張表，以字串 `id` 為分割鍵：

| `id` | 欄位 |
| --- | --- |
| `rates#TWD` | `base`、`updatedAt`、`nextUpdateAt`、`source`、`rates` (幣別代碼對匯率字串) |
| `currencies` | `updatedAt` (取得清單的時間)、`codes` |

- 存的是資料，不是組好的回應，回應由 `httpapi` 組成。存回應文字的話，契約加一個欄位就要等下次更新 (最多一天) 才會出現，回復到舊版程式時也會回傳新版的內容。
- 匯率取上游的原始文字 (`json.Number`)，逐筆檢查是否符合契約的寫法。上游用指數表示時 (例如 `1.2e-5`) 以移動小數點的方式改寫文字，全程不轉成浮點數。
  - 改寫後仍不符合的 (例如 0、負數、位數過多) 略過那個幣別，並在 log 寫幣別代碼；其餘照存。App 對沒有匯率的幣別本來就顯示空狀態，報價頁顯示匯率無法使用，不會出現錯誤的數字。
  - 沒有任何一筆可用時，視為回應不完整。
- `api` 函式每個請求讀一次資料表，不另做記憶體快取。
- 未採用：App 請求時才查上游並加鎖 (第一個請求變慢，也多一種失敗情況)；只放在記憶體 (每次冷啟動都會查上游)；以 TWD 匯率換算其他基準幣別 (App 只用 TWD，換算會多出尾差)；一筆匯率不合格就整批放棄 (一個少用的幣別會讓所有匯率停止更新)。
- 決策來源：「後端查好並快取」是使用者決定 (2026-12-24)；排程、保存方式、略過不合格的匯率與強制查詢由主對話代選，其中保存欄位與失敗分類依架構審查的建議。

### AI 摘要金鑰以 HPKE 封裝後回傳

- App 每次請求產生一組 X25519 金鑰對，只把公鑰送出；後端以 HPKE (RFC 9180) 封裝 Key 後回傳，App 用留在記憶體的私鑰解開。
- 演算法：DHKEM(X25519, HKDF-SHA256)、HKDF-SHA256、AES-256-GCM。Go 的 `crypto/hpke`、iOS 的 CryptoKit (iOS 17 起) 與 Android 的 Tink 都支援；Go 與 CryptoKit 已實測互通，Android 由 `15-android-feature-screens` 以 `sealed-key.json` 驗證。
- `info` 綁定用途與供應商 (`buyledger/v1/ai-credentials/anthropic`)，封裝過的內容不能挪作他用。
- 這一層防什麼：Key 不會以明文出現在 API Gateway、log 或只能讀取流量的中間設備，錄下的回應也解不開。
- 這一層不防什麼：手機的主人取得 Key (App 最後一定要拿到明文)，以及能看到請求標頭的人。後者可以拿著還沒過期的 App Check token，用自己的公鑰再請求一次。降低這個風險的做法：後端不記錄標頭，App 取得 Key 時改用有效時間較短的 token (`03-ios-backend-credentials`)。這只縮短可以重複使用的時間，不能防止重複使用；要防止得採用上面沒有採用的防重放功能。
- 未採用：只靠 TLS (傳輸已加密，但使用者的構想是加密回傳，而且中間設備會看到明文)；App 與後端共用固定的對稱金鑰 (金鑰會在安裝檔裡)。
- 決策來源：「加密回傳、存 Keychain」是使用者決定 (2026-12-24)；演算法由主對話代選。

### 模型選單是版本庫內的設定檔

- `internal/aimodels/models.json` 以 `go:embed` 編進執行檔；改選單等於一個 PR 加一次部署。測試檢查預設模型在清單內、沒有重複與空白名稱；契約樣本用測試專用的假選單，不隨這個檔案改變。spec 只規定選單的規則，不寫死有哪些模型，換模型時不必改規格。
- 初始內容：Haiku 5.5 (預設)、Sonnet 5.6、Opus 5.6。費用由開發者付，每百萬 token 的單價 (輸入／輸出)：Haiku $0.10／$0.50、Sonnet $2／$10 (20 倍)、Opus $4／$20 (40 倍)。
- 模型要先以 App 的請求實測，能在 30 秒上限內產生完整摘要才放進選單：請求由 App 組成，模型可能不接受現有的格式，也可能因為思考較久而超過上限，使摘要被截斷。
  - 選單由所有平台共用，而每個平台各自組成請求，所以要以「每一個已經上架或即將上架的 App」實測。本 change 只有 iOS；Android 在 `15-android-feature-screens` 對選單內的每個模型再測一次，之後加模型時兩個平台都要測。
  - 目前只有 Haiku 5.5 有實測紀錄 (8 筆範例訂單，8.3 秒完成)。依官方遷移說明，App 的請求沒有用到 5.6 會拒絕的設定 (例如關閉思考或取樣參數)；但 5.6 不能關閉思考，App 使用的 LKAIKit 0.1.0 也不能調整思考程度，所以仍要實測。結果見 `decisions.md` 的 G2。
  - 三個模型各以 8 筆範例訂單與 200 個品項 (摘要提示的上限) 執行三次，六次都在上限內完成才算通過。沒通過的先不放進選單，由使用者決定要不開放、放寬 30 秒上限，或升級到能調整思考程度的 LKAIKit (0.3.2 已支援)。
  - 實測使用 App 現有的本機設定，費用由使用者的 Anthropic 帳號支付，最多約 US$3 (計算值：18 次都用滿 16,000 個輸出 token)。
- Opus 5.6 要求資料保留 30 天。Anthropic 帳號用標準保留設定時已經符合；採零資料保留 (ZDR) 的帳號可能收到 400。
- Key 本身不受選單限制，選單外的模型要靠 Anthropic 工作區的速率上限擋下 (以模型群組為單位，見 `02-backend-deployment`)；加新模型時先開放工作區的上限 (約一小時內生效)，再部署選單。
- 未採用：放進 DynamoDB 或 Parameter Store 即時修改 (可以不部署就換，但少了審查與版本紀錄)；由後端向 Anthropic 查詢模型清單 (會列出 App 不能用的模型)。
- 決策來源：「由後端提供選單」與選單內的三個模型是使用者決定 (2026-12-24)；存放方式與實測的通過條件由主對話代選，其中「每個平台都要實測」依架構審查的建議。

### 讀取金鑰的快取與失敗處理

- Secrets Manager 的 Key 在記憶體保留 5 分鐘，撤換後不必部署程式，5 分鐘內生效。
- 重新讀取失敗時沿用記憶體內的舊值並記錄；完全沒有值時回 503，隔 30 秒才再試，避免每個請求都等逾時 (單次逾時 5 秒)。
- 讀到空字串、空白、可列印 ASCII 以外的字元，或 JSON 的 `{` 與 `"` 時視為失敗，避免把複製錯誤或存錯格式的 Key 發給 App。
- 決策來源：主對話代選，參考使用者另一個專案的做法。

### Log 只記診斷需要的欄位

- 每個請求一筆 JSON log：Lambda 與 API Gateway 各自的請求識別碼、路由、狀態碼、耗時、平台、錯誤代碼。上游失敗另記分類。
- App Check 被拒時另記原因 (過期、別的專案、App ID 不在清單、簽章或格式不對)，設定寫錯和偽造的請求才分得開；回應不透露原因。重新載入公鑰失敗時，App 只會看到 401，所以一定要留下 log。
- 不記 token、公鑰、Key、請求與回應內容、IP 與裝置識別碼。測試以已知的假值搜尋 log 輸出。
- 決策來源：主對話代選，依 `api-key-handling`「Credentials never reach logs, messages, or diagnostics」。

### 後端檢查接在既有的 CI

- `.github/workflows/ci.yml` 新增 `backend-tests` job (ubuntu)，沿用 `changes` job 的 `report` 判斷路徑：`apps/backend`、`shared/backend-contract`、`.github`。`report` 不把 Markdown 算進變動，所以只改文件時後端檢查也會略過 (使用者 2026-12-25 要求所有平台的測試都這樣)。
- 步驟：`gofmt -l`、`go vet ./...`、`go test -race -count=1 ./...`、兩個指令以 `GOOS=linux GOARCH=arm64` 編譯。Go 版本讀 `go.mod`。
- 未採用把漏洞掃描設為必過：新公告會讓無關的 PR 失敗。
- 決策來源：只改 Markdown 時略過是使用者決定 (2026-12-25)，其餘由主對話代選。

## Implementation Contract

- **路由**：以替身驗證器、資料與 Key 呼叫 `httpapi` 的處理函式，四條路由的輸出和 `shared/backend-contract/` 的樣本相同；所有樣本的 key 都是 camelCase (`rates` 的幣別代碼除外)；錯誤代碼表的每一列都有測試。
- **契約樣本**：匯率與幣別清單從假的上游回應走到處理函式，輸出和樣本相同；`future/` 的每一份去掉多出來的內容後和基本樣本相同。
- **App Check**：以測試產生的 RSA 金鑰與本機的公鑰端點驗證有效、過期、錯誤簽章、錯誤對象、錯誤 App ID；輪替公鑰後的第一個有效 token 通過；10 分鐘內 100 個無效 token 不再下載公鑰。
- **匯率**：以假的上游端點涵蓋 spec「which provider calls a run makes」的每一列與「failure categories」的每一列；`4.7123` 與 `1262.0500` 原樣存入與回傳，`1.2e-5` 改寫成 `0.000012`；一筆 0 的匯率只少那個幣別，其餘照存。
- **資料表與 Secrets Manager**：以本機假端點檢查 AWS SDK 送出的請求內容，以及逾時、拒絕存取、不存在的分類。
- **加密**：Go 測試能以 `sealed-key.json` 的私鑰解開樣本；換私鑰、換 `info` 都解不開；同一公鑰兩次的結果不同。
- **Key 不外洩**：所有測試使用的假 Key 與假 token，在 log 與錯誤回應的輸出中搜尋不到。
- **模型選單**：部署到正式環境之前，選單內的每個模型都有實測紀錄，六次摘要都在 30 秒內完成。後端部署前沒有 App 會讀到選單，所以實測不擋合併，但擋正式部署 (`02-backend-deployment` 的 4.3)。
- **建置**：兩個指令都能編譯成 `linux/arm64` 執行檔。
- **範圍內**：`apps/backend/`、`shared/backend-contract/`、CI 的後端 job、根目錄與 `shared/` 的文件。
- **範圍外**：AWS 資源與部署、iOS 與 Android 的程式、後端使用的真 Key、ExchangeRate-API 條款的書面確認 (列在 `02-backend-deployment` 的使用者前置)。

## Risks / Trade-offs

- [發給 App 的 Anthropic Key 可以被取出] → 使用者已知情並接受；`02-backend-deployment` 以工作區花費上限、模型速率上限、發放量警報與撤換流程限制損失。
- [預設選單含 Opus，單價是預設模型的 40 倍，由開發者付費] → 選單是一個檔案，想先只開放 Haiku 時刪掉兩列即可；總額仍由工作區上限封頂。
- [Sonnet 5.6 與 Opus 5.6 可能超過 30 秒上限，摘要被截斷] → 放進選單前先實測，沒通過就先不開放，由使用者決定做法。
- [App Check 只能擋掉多數偽造請求] → 不把它當成唯一防線，另有 API Gateway 的請求上限與供應商的花費上限。
- [官方 SDK 讓執行檔到 32.5 MB] → 在測試環境實測冷啟動，超過 1.5 秒 (主對話代選的門檻) 時改以 `golang-jwt` 自行驗證，介面不變。
- [契約改變時三個用戶端要一起改] → `/v1` 只增不改，契約樣本由三邊的測試共用。
- [舊版 App 讀不懂新版後端多出來的欄位] → 契約要求忽略不認得的欄位，每個用戶端都以 `future/` 的樣本測試。
- [上游長時間失敗] → App 看到的是舊匯率與它的公布時間，不是假資料；連續失敗由 `02-backend-deployment` 的警報通知。

## Migration Plan

- 只新增檔案，合併後沒有任何東西會自動部署；App 行為不變。
- 分支：從 `features/kmp-3.0.0` 切出 `features/backend-service`，PR 目標是 `features/kmp-3.0.0`。
- 回退：還原 PR。
