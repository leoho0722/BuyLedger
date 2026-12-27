## Context

- 現況：`backend-test` 的 Anthropic Key 由部署流程寫進 Secrets Manager，`api` 函式讀出後以 HPKE 加密發給 App。正式環境只有 `bootstrap.yaml` 的 stack，沒有服務，也沒有 Key。沒有任何 App 呼叫過後端。
- 使用者在 2026-12-24 知道 Key 可以從手機取出後，仍選擇發放原始 Key；2026-12-26 看過比較後，改成由 Lambda 換發短效 token。
- 下列事實於 2026-12-26 查自官方文件：
  - **換發**：後端把 AWS 簽發的 JWT 送到 `POST https://api.anthropic.com/v1/oauth/token`，換回 `sk-ant-oat01-` 開頭的 access token，請求模型時放在 `Authorization: Bearer`。回應的 `expires_in` 是剩餘秒數，`scope` 是規則授予的權限。
  - **期限**：取「規則的 `token_lifetime_seconds` (60 至 86,400，預設 3,600)」與「JWT 剩餘時間的兩倍」較短的一個。
  - **權限**：規則的 `workspace:inference` 只允許 Messages (含計算 token)、Models 與相容 OpenAI 的對話端點；每個 token 只屬於一個工作區，速率上限與用量歸屬和 API Key 相同。不能限制到個別模型。
  - **失敗**：規則不存在、已封存或 JWT 不符合時，一律回同一個 401；識別碼格式不對時回 400。實際原因只在主控台的 authentication history 看得到。同一張 JWT 只能用一次。
  - **停用**：封存規則後，換發立刻停止，已發出的 token 有效到過期為止；封存的規則不能修改，也沒有還原的 API。規則對工作區的啟用，以及 service account 的工作區成員資格，都可以移除後再加回。
  - **建立規則**：主控台的精靈預填 `workspace:developer` 與 600 秒，兩個值都要改。service account 不是工作區成員時，規則仍然建得起來，換發才失敗。
  - **速率上限**：工作區的模型速率上限最低可以設成 0，約 1 小時內生效。
  - **AWS**：`sts:GetWebIdentityToken` 要先在帳戶開啟 outbound web identity federation，這是整個帳戶的設定。JWT 期限是 60 至 3,600 秒，只能向區域端點請求，每個帳戶每個區域每秒 200 次。要求的期限超過角色憑證的剩餘時間時，請求直接被拒絕，不會縮短。一次請求可以指定 1 至 10 個對象。
  - **揭露**：JWT 含帳戶 ID、角色 ARN 與函式 ARN，Anthropic 會收到這些值。
  - Anthropic 的商業條款沒有禁止把憑證交給使用者裝置，並寫明客戶要為帳號下的所有活動負責。Anthropic 自己的 App Attest 也把 1 小時有效的 token 發給裝置。Workload Identity Federation 的文件沒有提到把 token 交給裝置。
- 下列事項文件沒有寫，由測試環境實測：
  1. 過期的 token 得到什麼狀態碼。
  2. 過期前開始的請求能不能完成。
  3. 移除 service account 的工作區成員資格後，多久停止換發、已發出的 token 還能不能用；加回之後，先前發出的 token 能不能用。
  4. 工作區花費上限是否涵蓋這種 token，達到上限時得到什麼回應。
  5. Lambda 角色憑證的剩餘時間 (JWT 的 `original_session_exp`)。
  6. AWS 是否收費。

## Goals / Non-Goals

**Goals:**

- GitHub、AWS 與 App 都沒有長期有效的 Anthropic 憑證。
- 從手機取出的憑證最多 1 小時後失效，而且只能呼叫模型。
- 部署完成時，已經確認這個環境換得到 token，而且供應商接受它。
- 後端短暫連不上 AWS 或 Anthropic 時，已經拿到 token 的 App 不受影響；記憶體內還有 token 的後端也能繼續發放。

**Non-Goals:**

- 改由後端代為呼叫模型。商品明細仍由 App 直接送到 Anthropic。
- ExchangeRate-API 的 Key。供應商只提供 API Key，維持由部署流程寫入 Secrets Manager。
- 使用者自填的 AI 摘要 Key (`13-finalize-ios-3-0-0`)，它仍是 API Key。
- App 端取得、保存與更新憑證的實作 (`03-ios-backend-credentials`、`15-android-feature-screens`)。
- OpenAI 與 Gemini 的憑證。

## Decisions

### 改發短效 token，不再發原始 Key (使用者決定)

- 反轉 `01-backend-service` Context 表中「後端把 Anthropic Key 加密後交給 App」的憑證種類。加密方式、App 直接呼叫 Anthropic、以 App Check 驗證呼叫者都不變。
- 理由：外流的 Key 要等人發現並撤換才會失效，token 到期就失效；也少了一把要保管、上傳與撤換的 Key。
- 代價：後端停擺超過 token 的剩餘時間後，沒有自填 Key 的使用者不能用 AI 摘要。原本的做法可以繼續使用已存的 Key。
- 未採用：
  - 只在 GitHub Actions 使用 Workload Identity Federation：部署流程只上傳 Key，需要憑證的是 App。
  - App 以 App Attest 直接向 Anthropic 換 token：`01-backend-service` 已評估，要求 iOS 27，也不支援 Android。
  - 由後端代為呼叫模型：App 完全拿不到憑證，但商品明細會經過後端，每次摘要都占用一個執行中的函式，隱私揭露與逾時設計都要重做。
- 決策來源：使用者決定 (2026-12-26)。

### 以 `api` 函式的角色換 token，用標準函式庫送請求

```text
App ── App Check token、公鑰 ──▶ api 函式
                                   │ 記憶體內的 token 還有 30 分鐘以上 → 直接用
                                   ├─▶ AWS STS：GetWebIdentityToken
                                   │     對象 https://api.anthropic.com、30 分鐘、RS256
                                   ├─▶ Anthropic：POST /v1/oauth/token
                                   │     federation_rule_id、organization_id
                                   ▼
App ◀── 加密的 token、剩餘秒數 ─────┘
```

- 新套件 `internal/accesstoken` 分成兩部分，失敗時都回傳分類：
  - **換發**：沒有狀態，每次呼叫都取得新的 JWT 並換一個 token，回傳 token 與到期時間。
  - **保留**：包住換發，負責記憶體內的 token、30 秒等待與鎖，只給憑證路由使用。
- `httpapi` 原本只取得 Key 文字的介面改成也取得到期時間；「至少 300 秒」只在它組出回應時檢查一次。
- 「以憑證讀取供應商的模型清單」放進 `internal/` 的套件，由部署後的檢查與 `cmd/smoke` 共用。
- 規則的期限設 3,600 秒，和 Anthropic 的 App Attest 相同。JWT 的期限用 1,800 秒，兩倍正好是 3,600；用更長的只會增加被 AWS 拒絕的機會。
- 每次換發都取得新的 JWT，失敗後重試也一樣。
- 回應的 `scope` 不等於 `workspace:inference` 時視為失敗，不發放這個 token。規則設錯時，權限過大的 token 因此不會送到手機。
- 到期時間是「送出換發請求之前的時刻」加上 `expires_in`，比實際略早。目前時間一律由 `lambdaenv.Now` 取得，它不帶單調時鐘：Lambda 暫停期間單調時鐘不一定前進，過期的 token 會被當成有效。
- 換發的請求以 `net/http` 送出，不跟隨轉址，回應最多讀 64 KB。未採用 Anthropic 的 Go SDK：只用到一個請求，SDK 會自己保留與更新 token，而我們要把剩餘時間告訴 App。
- STS 的用戶端固定使用區域端點。
- 決策來源：主對話代選。

規則的每一欄都要照下表設定，主控台預填的值不同時改掉：

| 欄位 | 值 |
| --- | --- |
| 對象 (`audience`) | `https://api.anthropic.com` |
| 身分 (`subject_prefix`) | 這個環境 `api` 函式角色的完整 ARN，結尾不加 `*`；有 `*` 時只比對開頭 |
| 權限 (`oauth_scope`) | `workspace:inference` |
| 期限 (`token_lifetime_seconds`) | 3600 |
| 工作區 | 這個環境的工作區，只選一個；不可以選組織的預設工作區，每個 service account 都自動屬於它，移出工作區的暫停方式會沒有作用 |
| service account | 這個環境自己的一個。精靈會和規則一起建立它，建立後確認它已加入上面的工作區，而且沒有加入另一個環境的工作區 |

### token 保留在記憶體，剩不到一半時更新

| 收到請求時，記憶體內的 token | 處理 |
| --- | --- |
| 剩餘 30 分鐘以上 | 直接發放 |
| 剩餘不到 30 分鐘，或沒有 | 換新的，成功時發放新的 |
| 換發失敗，產生回應時目前的還剩 5 分鐘以上 | 發放目前的 |
| 換發失敗，產生回應時目前的剩不到 5 分鐘，或沒有 | 回 503 `credential_unavailable` |

- 5 分鐘一律在換發結束、產生回應時判斷，新的 token 也一樣，所以回應的 `expiresAfter` 不會低於 300。
- 換發的總時限是 5 秒，和原本讀取 Key 相同，所以函式的 12 秒逾時不變。失敗後 30 秒內不再嘗試，也沿用上表判斷。
- 每次換發失敗都寫一筆 ERROR，不論那次請求最後成功或失敗。只記錄「沿用舊 token」時，記憶體沒有 token 的失敗只會算進 5xx 警報，用量低時不會有任何通知。
- 多台裝置會收到同一個 token。它不含使用者或裝置的資訊，用量本來就記在同一個工作區；每次請求都換一個，只會讓後端更依賴供應商。
- 5 分鐘是一次摘要時限 (30 秒) 的十倍，App 不會拿到馬上過期的 token。
- 決策來源：主對話代選。

### 憑證回應說明種類與剩餘時間

```json
{
  "provider": "anthropic",
  "credentialType": "access_token",
  "sealedKey": "<Base64>",
  "expiresAfter": 3540
}
```

- `credentialType` 決定 App 怎麼送出憑證：`access_token` 放在 `Authorization: Bearer`，`api_key` 放在供應商的 API Key 標頭。後端目前只發 `access_token`。
  - 保留 `api_key` 是給已安裝的 App 用：Workload Identity Federation 日後不能用時，後端可以改發 API Key，不必等使用者更新。App 本來就要支援兩種，因為使用者自填的是 API Key。
  - App 遇到不認得的種類時，視為這個版本不再提供 AI 摘要。
  - `shared/backend-contract/` 另外新增 `ai-credentials-api-key.json` 與 `ai-credentials-unknown-type.json` (和其他樣本一樣各有 `future/` 版本)，兩個平台的 App 都要讀取測試。後端目前不會送出這兩種，沒有樣本的話，日後改發時才會發現已安裝的 App 處理不了。
- `expiresAfter` 是從後端產生回應起算的秒數，至少 300：過了之後 App 不可再使用這個憑證，要重新取得。它對兩種憑證的意義相同；`access_token` 的值另外不會超過供應商接受它的時間。App 從送出請求的時刻起算，會比實際略早，不會用到過期的 token。App 判斷「還能不能用」的門檻要小於 300 秒，否則剛取得的憑證會被當成不能用而一直重取。用秒數而不是時刻，手機時鐘不準時也正確。
- 移除 `refreshAfter`：token 在到期前都能用，到期後一定不能用，只需要一個時間。
- `sealedKey` 不改名。它的加密方式與 `info` 都不變，`sealed-key.json` 可以繼續使用。
- 直接修改 `/v1`，不新增版本。「已公布的欄位不改」保護的是已安裝的 App；開工時確認沒有任何離開開發者裝置的 build 含有呼叫後端的程式，並以正式環境沒有服務、測試環境的 log 佐證；這次例外寫進 `decisions.md`。
- 決策來源：主對話代選。

### 權限只開放給 Anthropic 一個對象

- `api` 函式的角色只能呼叫 `sts:GetWebIdentityToken`，它不再有 Secrets Manager 的權限。這個動作沒有資源可以指定，`Resource` 是 `*`，所以由三個條件限制，角色與權限上限都要寫：

| 條件 | 作用 |
| --- | --- |
| `ForAllValues:StringEquals`，`sts:IdentityTokenAudience` 等於 `https://api.anthropic.com` | 請求的每一個對象都必須是 Anthropic。用 `ForAnyValue` 時，同時指定另一個服務也會通過 |
| `Null`，`sts:IdentityTokenAudience` 等於 `false` | 沒有指定對象時拒絕。只有上一個條件時，缺少這個值也會通過 |
| `NumericLessThanEquals`，`sts:DurationSeconds` 等於 1800 | 期限超過 1,800 秒或沒有指定時拒絕。不可加 `IfExists` |

- `bootstrap.yaml` 的版本改為 2，並允許每個環境的部署角色呼叫自己環境的 `api` 函式。這個角色本來就能更換函式的程式碼，增加的風險低。這份模板只由使用者部署。
- 每個環境各用一個 federation rule 與 service account，規則比對角色的完整 ARN 與對象，並指定那個環境的工作區。測試環境的角色換不到正式工作區的 token。
- 兩個環境在同一個 AWS 帳戶，issuer 相同，只登記一次。
- 開啟 outbound web identity federation 會影響整個帳戶：帳戶內其他有這項權限的身分也能取得 JWT。那些身分的 ARN 不符合我們的規則，換不到 token。
- 規則與組織的識別碼不是密碼，但能指出開發者的 Anthropic 組織，所以存成 GitHub 的 environment secrets，經模板參數傳給函式，不寫進 repo。
- 決策來源：主對話代選。

### 部署後直接呼叫函式，確認換得到 token

修改 `02-backend-deployment`「冒煙測試使用只屬於測試環境的身分」中確認憑證的方式，其餘不變。

- 設定錯誤時，後端對每個請求回 503，但正式環境的冒煙測試沒有 App Check token，看不到這個結果。因此部署流程在更新 stack 後，以部署角色直接呼叫 `api` 函式：

| 事件 | 回傳 |
| --- | --- |
| `{"check": "ai-credential"}` | 成功是 `{"status": "ok"}`；失敗是 `{"status": "failed", "category": "<分類>"}` |

- 函式只使用上面沒有狀態的換發，再以換到的 token 讀取供應商的模型清單 (不計費，最多 5 秒)，兩步加起來小於函式的 12 秒逾時。它不讀也不改記憶體內的 token 與 30 秒等待。回傳與 log 都不含 token。
- 每一種失敗都有分類，並決定部署要不要繼續：

| 步驟 | 結果 | 分類 | 部署 |
| --- | --- | --- | --- |
| 取得 JWT | 帳戶沒有開啟 (`OutboundWebIdentityFederationDisabled`) | `federation-disabled` | 失敗 |
| 取得 JWT | 期限超過角色憑證 (`SessionDurationEscalation`) | `session-too-short` | 失敗 |
| 取得 JWT | 沒有權限 (`AccessDenied` 或 `AccessDeniedException`) | `access-denied` | 每 5 秒重試，最多 3 次，仍然如此就失敗 |
| 取得 JWT | 節流、5xx、`RegionalSignerUnavailable` | `cloud-unavailable` | 警告並繼續 |
| 取得 JWT | 其他 AWS 錯誤 | `aws-<代碼>` | 失敗 |
| 換發 | 408、429、5xx | `exchange-unavailable` | 警告並繼續 |
| 換發 | 其他不是 2xx 的狀態碼 | `exchange-rejected` | 失敗 |
| 換發 | 缺少欄位、種類不是 Bearer、內容有空白或非 ASCII 字元、剩餘秒數不是正數 | `malformed-token` | 失敗 |
| 換發 | `scope` 不是 `workspace:inference` | `wrong-scope` | 失敗 |
| 換發 | 剩餘時間不到 300 秒；檢查時改成不到 3,500 秒 | `short-lifetime` | 失敗 |
| 讀模型清單 | 408、429、5xx | `provider-unavailable` | 警告並繼續 |
| 讀模型清單 | 其他不是 2xx 的狀態碼 | `credential-rejected` | 失敗 |
| 任何一步 | 逾時、連不上 | `timeout`、`unreachable` | 警告並繼續 |
| 腳本 | 函式回報錯誤 (`FunctionError`)、逾時或讀不懂回應 | 寫明無法判斷 | 失敗 |

- `access-denied` 要重試，因為剛更新的角色權限不一定立刻生效。
- 檢查的失敗以另一種訊息寫進 log，不計入警報：部署本身已經會通知。
- App 碰不到這條路：API Gateway 把請求包進固定的格式，使用者不能決定事件最外層的欄位。事件帶有 `routeKey` 或 `requestContext` 時，函式一律當成 App 的請求。檢查的路徑自己接住 panic，內容不會進 log。
- 順序是更新 stack、更新匯率、這個檢查、冒煙測試。檢查失敗時仍執行冒煙測試，兩個結果都寫進摘要，任一個失敗部署就失敗。
- 測試環境的冒煙測試照常走完四條路由，解開憑證後改以它讀取模型清單，不再和部署寫入的 Key 比對；`credentialType` 不是 `access_token` 時失敗。憑證請求改用 App Check 的 limited-use token，和 App 相同 (由 `03-ios-backend-credentials` 移來)。檢查的結果是「暫時不能用」時，憑證路由回 503 `credential_unavailable` 記為還沒有驗證，不算失敗。
- 設定錯誤在新版上線後才會發現，重新執行舊的部署也讀同一份 secret，救不回來。處置是修正 GitHub 的 secret 或 Anthropic 的規則後，重新部署。
- 一個環境暫停發放期間的部署 (取代 `02-backend-deployment`「停用期間不能部署」的做法)：

| 暫停的環境 | 測試環境的部署 | 正式環境的部署 |
| --- | --- | --- |
| 正式 | 不受影響 | 新版會上線，匯率也會更新；最後以 `exchange-rejected` 失敗，摘要寫明原因。緊急修正因此仍然送得出去 |
| 測試 | 新版會上線，最後失敗 | 不會出現核准，因為它要等測試環境成功。先恢復測試環境的發放 |

- 未採用：只靠 5xx 警報 (第一個發現的會是使用者)；另外建立一個檢查用的函式 (角色不同，證明不了 `api` 函式換得到)。
- 決策來源：主對話代選。

### 發放憑證的三個條件不變，改成停止換發

**Supersedes**: 02-backend-deployment / 正式的 Anthropic Key 上傳前先設好花費上限

- 三個條件照舊：工作區只給這個環境使用、有每月花費上限與通知、不含選單模型的模型群組速率上限是 0。它們的時點從「上傳 Key 之前」改成「建立 federation rule 之前」。
- 測試環境用同樣的設定方式 (使用者 2026-12-25 決定)，先在測試工作區設定一次。速率上限約 1 小時後才生效，之後才能以選單外的模型測試。
- 停止發放分成兩種：

| 情況 | 做法 | 恢復 |
| --- | --- | --- |
| 暫停：條件不再成立、懷疑有人持續取得 token | 把這個環境的 service account 移出工作區 | 加回工作區，不必部署 |
| 永久停用：環境不再使用 | 封存規則 | 不能還原。要建立新的規則，更新 GitHub 的 `ANTHROPIC_FEDERATION_RULE_ID`，再重新部署 |

- 移出工作區後，已發出的 token 在測試環境 83 秒內就被拒絕 (403)，加回後同一個 token 恢復可用 (2026-12-26 實測)。供應商的說明寫的是到期前仍有效，所以確定全部失效的時間仍是最後一次換發的 1 小時後。封存規則對已發出的 token 有沒有作用還沒有實測。
- 後端要到記憶體內的 token 剩不到 30 分鐘才換發，所以移出後最多約 30 分鐘內仍會發放已經不能用的 token，警報也要到第三次換發失敗才寄出。
- 花費上限不當成停用方式：只接受整數，最低 US$1 (2026-12-26 在主控台確認)，達到上限時得到什麼回應、多久生效還沒有實測。
- 決策來源：三個條件沿用 `02-backend-deployment`；其餘由主對話代選。

### 沒有 Key 要撤換，外洩時停止換發

**Supersedes**: 02-backend-deployment / 撤換與疑似外洩的處理

- Anthropic：沒有定期撤換。疑似外洩時不必處理單一 token；懷疑有人持續取得 token 時，依上一節暫停發放。
- ExchangeRate-API 的撤換步驟不變：更新兩個環境的 secret，重新執行兩個環境的部署，兩份摘要都寫明已驗證後，才停用舊 Key。
- 決策來源：主對話代選。

### 正式環境上線移到這個 change

- `02-backend-deployment` 還沒做的 3.6 與 4.3 至 4.5 移到這裡，`02` 先歸檔。它的部署流程與測試環境已完成並合併。
- 先以 Key 上線、之後再改，會讓使用者設定兩次正式環境，也會留下一把曾經發放過的 Key。
- 目前等待核准的正式部署 (合併 `02` 時產生) 不核准。它留到本 change 合併後再由使用者拒絕，先用它確認較新的部署會等前一個處理完。它缺少正式環境的 secret，就算誤按核准也會在更新前停止。
- 刪除 `backend-test` 的 `ANTHROPIC_API_KEY` 是「secret 的名稱只增不減」的例外，在合併之後才做：合併之前，`features/kmp-3.0.0` 上的流程仍需要它。
- 第一次部署時，兩個環境的 `bootstrap.yaml` 一起更新，是「先測試、再正式」的例外：正式環境還沒有服務，不會影響任何人。
- 決策來源：主對話代選。

### LKAIKit 在自己的 repo 支援 access token

- `LKAnthropicClient` 的 Swift 版與 Kotlin 版都加上以 access token 建立的方式。使用 access token 時送出 `Authorization: Bearer`，不送 `x-api-key`；錯誤文字與描述照樣遮蔽憑證；現有以 API Key 建立的方式不變。
- 依 LKAIKit 自己的 Spectra 與發版流程進行。本 change 只規定上面的結果。發佈前先在 `03-ios-backend-credentials` 的分支暫時改用本機的 LKAIKit，在模擬器以測試環境換到的真實 token 完成一次摘要，再由使用者確認發佈。Kotlin 版還沒有 App 可以實測，以測試確認送出的標頭和 Swift 版相同。
- 未採用：App 自行組 Anthropic 的請求 (要重寫串流、錯誤分類與遮蔽)；LKAIKit 依憑證的開頭文字判斷種類 (供應商改格式時會悄悄送錯標頭)。
- 決策來源：主對話代選。

## Implementation Contract

- **換發**：`accesstoken` 的測試以替身的 STS 與 Anthropic 端點涵蓋：送出的對象、期限與演算法；請求內容的四個欄位；token 保留表的四列與 spec 範例表的每一列；同時的十個請求只換一次；失敗後 30 秒內不再嘗試；重試時使用新的 JWT。
- **失敗分類**：上面分類表的每一列都有測試，分別確認後端記錄的分類，以及部署腳本以什麼結果結束。`internal/failure` 的 AWS 分類加上 `AccessDenied` 與暫時不能用的代碼。`internal/awstest` 只支援 JSON 協定，STS 的替身另外寫，回傳 Query 協定的 XML。
- **契約**：`ai-credentials.json` 是上面的格式，`future/` 的同一份多一個不認得的欄位。以樣本的公鑰請求後，用私鑰解開得到測試用的 token。
- **log**：以已知的 JWT、token、規則識別碼與組織識別碼執行請求與檢查事件，搜尋所有輸出都沒有結果。
- **模板**：測試確認 `api` 角色沒有任何 `secretsmanager` 動作；三個條件的運算子、鍵與對象在角色與權限上限都相同；角色允許的期限等於程式要求的，權限上限允許的不比它短，日後縮短期限時不必動到執行中的正式環境；模板內沒有識別碼，兩個識別碼各自傳到正確的環境變數。
- **警報**：以處理函式實際輸出的 log 確認：換發失敗時，不論回應是 200 或 503 都計入一筆；檢查事件的失敗不計入。
- **部署流程**：以替身的 `aws` 指令測試 `check-ai-credential.sh`：分類表「部署」欄的每一種結果、`access-denied` 的重試次數，以及輸出不含函式的原始回應。
- **測試環境**：冒煙測試取得的 token 讀得到模型清單，並成功送出一次最小的 Messages 請求；Context 列出的六個事項都有實測結果。
- **正式環境**：部署流程的檢查回報 `ok`；四條路由沒有 token 時都回 401；GitHub 與 AWS 都沒有 Anthropic 的 Key。需要的 secret 是 `AWS_DEPLOY_ROLE_ARN`、`FIREBASE_PROJECT_ID`、`FIREBASE_IOS_APP_ID`、`EXCHANGE_RATE_API_KEY`、`ANTHROPIC_FEDERATION_RULE_ID` 與 `ANTHROPIC_ORGANIZATION_ID`。
- **範圍內**：`apps/backend/`、`.github/workflows/backend-deploy.yml`、`shared/backend-contract/` 的憑證樣本與說明、兩個環境的雲端設定、LKAIKit 的憑證種類。
- **範圍外**：`apps/ios/`、`shared/` 的 Kotlin 程式、匯率的 Key、模型選單。

## Risks / Trade-offs

- [Anthropic 日後表示不能把這種 token 交給裝置] → 後端停止發放，並改由後端代送請求；官方的 App Attest 只適用 iOS 27 以上，不支援 Android，只能涵蓋一部分使用者。兩者都要更新 App，在那之前只有自填 API Key 的使用者能用 AI 摘要。`credentialType` 只能應付「不再提供這種 token、但仍可把 API Key 交給裝置」的情況。原本規劃寫信確認，使用者 2026-12-27 決定不寄，依據見 `decisions.md`。
- [1 小時內外流的 token 仍可使用] → 只能呼叫模型，用量由工作區的花費上限與速率上限封住。需要立刻停止時移出工作區。
- [Lambda 的角色憑證剩不到 30 分鐘時，AWS 拒絕簽發 JWT] → 在測試環境量測剩餘時間。單次量測不代表最小值，要在執行個體存活較久後再量一次 (2026-12-26：存活 5,843 秒時還有 37,357 秒，等速遞減)。會低於 30 分鐘時，先修改規格，把 JWT 與 token 的期限以及更新的門檻一起縮短，再繼續。
- [STS 或 Anthropic 停擺] → 記憶體內的 token 最多還能發放 55 分鐘；之後 AI 摘要顯示失敗，匯率與帳本不受影響。
- [規則的 ARN、權限或期限填錯] → 部署後的檢查發現，並回報分類。
- [規則綁到另一個工作區] → 換發與檢查都會成功，但花費上限管不到。使用者建立規則後逐項核對工作區；第一次真正呼叫模型之後，再到供應商的網站確認用量記在正確的工作區。測試環境在實測時確認，正式環境在 TestFlight 的第一次摘要之後確認。
- [帳戶 ID 與角色名稱會送給 Anthropic] → 只有取得憑證的供應商收到，不寫進 repo 與 log。

## Migration Plan

**使用者要做的事** (識別碼只輸入 GitHub，不貼進對話或檔案)：

| 時點 | 服務 | 動作 |
| --- | --- | --- |
| 現在就可以 | Anthropic | 建立測試工作區，設定花費上限、通知與模型速率上限 (選單以外的群組設成 0) |
| 程式通過審查後 | AWS | 開啟 outbound web identity federation，部署兩個環境的 `bootstrap.yaml`，或明確同意由主對話以使用者的 AWS 身分執行 |
| 程式通過審查後 | Anthropic | 在 Workload identity 頁面選 AWS，以精靈一次建立 issuer、測試環境的 service account 與規則，欄位依上面的表，再確認 service account 已加入測試工作區 |
| 程式通過審查後 | GitHub | 輸入 `backend-test` 的 `ANTHROPIC_FEDERATION_RULE_ID` 與 `ANTHROPIC_ORGANIZATION_ID` |
| 合併之後 | GitHub | 確認新的正式部署在等待後，拒絕合併 `02` 時產生的那一次 |
| 合併之後 | GitHub、Anthropic | 刪除 `backend-test` 的 `ANTHROPIC_API_KEY`，停用演練用的第二把 Key。App 內建的第一把不停用 |
| 正式部署前 | Anthropic | 建立正式工作區並確認三個條件，再依同樣的步驟建立正式環境的 service account 與規則 |
| 正式部署前 | GitHub | 輸入 `backend-production` 的 6 個 secret，核准正式部署 |

**順序**：

1. 歸檔 `02-backend-deployment`。
2. 後端程式、模板與流程在 `features/backend-access-tokens` 完成並通過審查。
3. 使用者完成雲端設定，部署測試環境，實測與演練。
4. 從模板移除存放 Anthropic Key 的 secret。和上一步分開，新的做法不成立時才能退回。
5. 合併，刪除 GitHub 的測試 Key 並停用它。
6. 設定正式環境，使用者核准。

**回退**：合併之前，重新執行前一次的測試部署就會回到發放 Key 的版本，它會重新建立並寫入存放 Key 的 secret。合併並刪除 Key 之後不退回，改以修正往前。
