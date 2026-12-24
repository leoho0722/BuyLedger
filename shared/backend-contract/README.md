# App 與後端的契約

App 與 `apps/backend` 之間的 HTTP API 契約。這個目錄的 JSON 是樣本：後端的測試確認處理函式的輸出和樣本相同，iOS 與 Android 的測試確認自己讀得懂同一份樣本。

## 路由

| 路由 | 用途 | 回應樣本 |
| --- | --- | --- |
| `GET /v1/exchange-rates/{base}` | 以 `base` 為基準的匯率，目前只提供 `TWD` | [`exchange-rates.json`](exchange-rates.json) |
| `GET /v1/currencies` | 可用的幣別代碼 | [`currencies.json`](currencies.json) |
| `GET /v1/ai-models` | AI 摘要可以選擇的供應商與模型 | [`ai-models.json`](ai-models.json) |
| `POST /v1/ai-credentials` | 取得加密後的 AI 摘要 Key | [`ai-credentials.json`](ai-credentials.json)，請求是 [`ai-credentials-request.json`](ai-credentials-request.json) |

- 每個請求都要以 `X-Firebase-AppCheck` 標頭帶 Firebase App Check 的 token。
- 所有回應都帶 `Cache-Control: no-store`：App 有自己的快取與過期規則。

## 欄位

JSON 的欄位名稱一律 camelCase。`rates` 內的 key 是幣別代碼 (資料)，維持大寫；錯誤代碼是值，用 snake_case。

| 欄位 | 內容 |
| --- | --- |
| `updatedAt` | 匯率是供應商公布的時間，幣別清單是後端取得的時間，Unix 秒 |
| `nextUpdateAt` | 後端預計有新匯率的時間，Unix 秒，由後端決定。已經過期的匯率仍會回傳，`updatedAt` 維持原本的時間 |
| `source` | 匯率供應商的顯示名稱，**選填**。有這個欄位才顯示來源，沒有時不要自己補名稱 |
| `rates` | 幣別代碼對匯率字串：1 單位的 `base` 等於多少該幣別。供應商沒有提供可用匯率的幣別不會出現 |
| `codes` | 幣別代碼，由小到大排序。和 `rates` 的幣別不保證一致，兩邊都可能有對方沒有的代碼 |
| `providers` | AI 摘要的供應商，`defaultModel` 一定在自己的 `models` 內，順序就是顯示順序 |
| `refreshAfter` | 幾秒後要重新取得 Key，介於 3,600 (1 小時) 與 604,800 (7 天) 之間 |

沒有標明選填的欄位一定會有。[`exchange-rates-without-source.json`](exchange-rates-without-source.json) 是沒有 `source` 的樣本。

### 匯率字串

匯率是字串，不是 JSON 數字，用戶端才不會誤用浮點數解析。只有一種寫法：

- 1 至 15 位整數，除了單獨的 `0` 之外不以 0 開頭。
- 可以再接小數點與 1 至 20 位小數。
- 大於 0，沒有正負號、指數、千分位與空白。

最多 35 位數字，低於 Swift `Decimal` 的 38 位有效數字，兩個平台讀到的值相同。

[`rate-strings.json`](rate-strings.json) 列出可以使用 (`valid`) 與不可以使用 (`invalid`) 的寫法，後端與每個用戶端的測試都讀同一份。

### Base64

`publicKey` 與 `sealedKey` 用標準字母表並以 `=` 補齊 (RFC 4648 第 4 節)，不換行。網址用的字母表或沒有補齊的寫法，後端會回 400。

## AI 摘要 Key 的加密

App 每次請求都產生一組新的 X25519 金鑰對，只送出公鑰，再以私鑰解開 `sealedKey`。

| 項目 | 內容 |
| --- | --- |
| 標準 | HPKE (RFC 9180)，base mode |
| KEM | DHKEM(X25519, HKDF-SHA256) |
| KDF | HKDF-SHA256 |
| AEAD | AES-256-GCM，沒有額外的驗證資料 (AAD) |
| `info` | UTF-8 文字 `buyledger/v1/ai-credentials/<provider>`，例如 `buyledger/v1/ai-credentials/anthropic` |
| `publicKey` | 32 bytes 公鑰的 Base64 |
| `sealedKey` | 32 bytes 封裝金鑰接密文 (含驗證標籤) 的 Base64 |

[`sealed-key.json`](sealed-key.json) 是測試用的一組資料：私鑰、公鑰、`info`、封裝後的內容與明文，都不是真的 Key。各用戶端的測試先以自己的函式庫從 `privateKey` 導出公鑰，確認和 `publicKey` 相同，再解開 `sealedKey`，確認和 `plaintext` 相同。

## 錯誤

後端產生的錯誤都是同一個格式，樣本見 [`error.json`](error.json)。`message` 是固定的英文句子，只供診斷，不要顯示給使用者。

| 狀態碼 | 代碼 | 情況 |
| --- | --- | --- |
| 400 | `invalid_request` | 內容不是合法的 JSON、超過 4 KB，或欄位缺少、格式不對 |
| 400 | `unsupported_provider` | 供應商不在模型選單內 |
| 401 | `app_check_required` | 沒有帶 App Check token |
| 401 | `app_check_invalid` | App Check token 沒有通過驗證 |
| 404 | `unsupported_base` | 沒有提供這個基準幣別的匯率 |
| 500 | `internal` | 沒有預期到的失敗 |
| 503 | `verification_unavailable` | 還沒有取得驗證 App Check 用的公鑰 |
| 503 | `rates_unavailable` | 還沒有存下任何匯率或幣別清單 |
| 503 | `credential_unavailable` | 讀不到供應商的 Key |

**先看狀態碼，再看內容**：API Gateway 在請求到達後端之前自己產生的錯誤 (例如請求過多的 429、路徑不存在的 404) 沒有這個格式，內容可能不是 JSON。

## 相容規則

- `/v1` 已經公布的欄位不改名稱、型別與意義，只會增加選填的欄位、新的路由與新的錯誤代碼。舊版 App 讀不懂的改動會用新的版本前綴。
- **遇到不認得的錯誤代碼時只看狀態碼**，樣本是 [`error-unknown-code.json`](error-unknown-code.json)。
- **後端可以停止對舊版 App 發放 AI 摘要的 Key**：模型選單沒有 App 支援的供應商，或取得 Key 時收到 `unsupported_provider`，代表這個版本不再提供。App 要告訴使用者 AI 摘要目前無法使用，不要重試，也不要當成網路或驗證錯誤。
- **用戶端要忽略不認得的欄位 (不論在哪一層) 與模型選單內不認得的供應商**。Swift 的 `Decodable` 預設就會忽略；Kotlin 的 kotlinx.serialization 預設會丟錯，要設定 `ignoreUnknownKeys`。
- 後端也會忽略請求內不認得的欄位。

[`future/`](future/) 是每個回應樣本的「未來版」：每一層物件各多一個不認得的欄位，模型選單另外多一個不認得的供應商。用戶端的測試要從兩份讀出相同的結果。

## 修改樣本

1. 同時改樣本與 `future/` 內的同名檔案，只改一份時後端的測試會失敗。
2. 後端的測試：`cd apps/backend && go test ./...`。
3. 改到這個目錄時，CI 也會執行 iOS 單元測試與後端檢查。
