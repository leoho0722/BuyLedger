## Context

- 現況：`Config.xcconfig` 的 `EXCHANGE_RATE_API_KEY` 與 `ANTHROPIC_API_KEY` 在建置時寫進 `Info.plist`。匯率與幣別清單由 `ExchangeRateEndpoint` 直接查 ExchangeRate-API，AI 摘要由 LKAIKit 直接呼叫 Anthropic。打包時所有建置設定還會寫進本機的 `archive.log`，兩把 Key 也以明文留在裡面。
- `01-backend-service` 定義了四條路由與契約樣本 (`shared/backend-contract/`)，`02-backend-deployment` 提供測試環境，`04-ai-access-tokens` 改寫憑證的路由並完成正式環境。
- 本 change 開始時 `12-migrate-orders-and-app-coordinator` 的實作已完成 (還沒合併)：畫面由 Kotlin Store 驅動，TCA 與 swift-dependencies 已移除，Swift 物件以 init 注入、由 `App/` 的組裝根組裝。
- `10-migrate-leaf-features` 定下的形狀，本 change 沿用：平台能力介面放 `:capabilities`，要等待的成員是 `suspend` 並回傳結果值，取消後立刻返回；`SecretText` 印出時遮蔽；會決定結果的規則寫在共用程式碼。
- 使用者的決定 (2026-12-24)：後端把 Anthropic 的憑證加密後交給 App；匯率只向後端拿；以 Firebase App Check 驗證；模型選單由後端提供；保留 `13-finalize-ios-3-0-0` 的使用者自填 Key。
- 使用者的決定 (2026-12-26)：憑證改成 `04-ai-access-tokens` 的短效 access token，而且只放在記憶體，不存進 Keychain。
- 外部事實 (2026-12-24 查官方文件與專案目前鎖定的 `firebase-ios-sdk` 12.13.0 原始碼)：
  - App Attest 不支援模擬器，也不是所有裝置都支援；經 TestFlight 或 App Store 散佈的 App 一律使用正式環境。
  - App Check 的 provider 工廠必須在 `FirebaseApp.configure()` 之前設定。`AppCheck.appCheck()` 在 Firebase 沒有初始化時會丟出 NSException，讓 App 當掉。取得 token 的方法不支援取消。
  - 自動更新 token 預設開啟，初始化後就會送出請求；`Info.plist` 的 `FirebaseAppCheckTokenAutoRefreshEnabled` 可以關閉。關閉後，呼叫時若 token 在 5 分鐘內到期會自動換新。
  - App Check 沒有網路時回報 `serverUnreachable`。Firebase 端回 400 或 404 (通常是登記錯誤) 時，SDK 在同一次執行中一天內不再嘗試，重開 App 就會重新嘗試。
  - App Check 沒有自己的隱私清單。Firebase 文件寫明它會收集 Firebase user agent，App Attest provider 另收集 attestation 與 assertion object。
  - Debug provider 會在第一次啟動時產生一組 debug token 並寫進 console。

## Goals / Non-Goals

**Goals:**

- 安裝檔、建置設定與打包 log 都不含供應商的 Key。
- 憑證到期或提早失效時自動換新，使用者不會看到失敗。
- 設定頁能選後端開放的模型，正式版也能選。
- 後端或驗證失敗時顯示原因，帳本功能不受影響。

**Non-Goals:**

- 使用者自填 AI 摘要 Key 的畫面與保存 (`13-finalize-ios-3-0-0`)。
- Android 的實作 (`14-android-app-foundation`、`15-android-feature-screens`)。
- 修改 LKAIKit (支援 access token 的版本由 `04-ai-access-tokens` 完成，這裡只升級)、AI 摘要的提示內容、30 秒上限與送出的欄位。
- TWD 以外的基準幣別、離線匯率。
- 修改帳本資料或它的寫入方式。

## Decisions

### 排在 `12` 與 `13` 之間

- 接在 `12-migrate-orders-and-app-coordinator` 之後：Swift 端已改成 init 注入，只要寫一次；更早做的話，AI 摘要與設定要在 TCA 與 Kotlin 各改一次。
- 從 `12` 的分支切出就開工，不等它合併與實機確認 (使用者決定 (2026-12-26))。合併的順序與條件不變：`12` 先合併並歸檔，使用者確認過它的 build。
- 先做 App Check、後端請求與匯率，再做 AI 摘要的憑證：憑證的契約由 `04-ai-access-tokens` 改成短效 token。
- 在 `13-finalize-ios-3-0-0` 之前：`13` 是上架前最後一個 change，它的自填 Key 要建立在本 change 的憑證規則上。
- 帳本的寫入方式沒有改變，所以 `13` 要求的觀察期可以和本 change 的 build 重疊；`13` 的條文由更新 `13` 時一起改。
- 決策來源：開工時間是使用者決定 (2026-12-26)，其餘由主對話代選。

### Release 用 App Attest，Debug 用 debug provider

- 新增 SPM 產品 `FirebaseAppCheck` (同一個套件，不增加新的套件來源) 與 `BuyLedger/Resources/BuyLedger.entitlements`，`com.apple.developer.devicecheck.appattest-environment` 設為 `production`。
- `AppLaunchConfigurator.configure()` 的順序：測試 guard → `enablePreInitializationCollection()` → 設定 provider 工廠 → `FirebaseApp.configure()` → `enableCollection()`。工廠以 `#if DEBUG` 選擇，Release 的程式碼裡沒有 debug provider。
- 關閉自動更新，需要時才取 token：沒有使用匯率與 AI 摘要時，App 不會向 Firebase 送驗證請求。代價是 token 過期後的第一個請求會多一次往返。
- Debug token 由 SDK 在每台模擬器或裝置產生，由開發者登記到 Firebase 主控台；不寫進 scheme、設定檔或文件。
- 不支援 App Attest 的裝置：匯率與 AI 摘要顯示失敗原因，其他功能照常。不另外退回 DeviceCheck：它只能證明是 Apple 的裝置，不能證明是沒有被改過的 App。
- 決策來源：App Check 是使用者決定 (2026-12-24)，其餘由主對話代選。

### 後端請求集中在 `BackendClient`

| 型別 | 位置 | 職責 |
| --- | --- | --- |
| `BackendClient` | `Core/Networking/Backend/` | 以設定的主機組出 HTTPS 網址、附上 token、逾時 15 秒、401 時換新 token 再送一次、把失敗分類 |
| `AppCheckTokenSource` | `Core/Networking/Backend/` | 取得 token；取消或逾時時立刻返回；Firebase 沒有初始化時回報 App 驗證失敗，不呼叫 SDK |

- `BackendClient` 使用既有的 `HTTPClient` 送出請求，匯率、幣別清單、選單與憑證都經過它。它呼叫 `data(for:)` 而不是 `send`：後者遇到非 2xx 就丟出錯誤，看不到回應內容的錯誤代碼。
- 兩個型別都是以閉包組成的可替換介面 (和 `CrashDiagnosticsClient` 相同)，建立時不碰 Firebase；等待的上限使用 `AppPlatform.clock`。
- `HTTPClient` 把取消回報成傳輸失敗，所以換 token 與第二次送出之前要另外檢查取消，否則畫面已經關閉還會多送一次。
- 只有 401 會重試一次：原因是 token 剛好過期或公鑰輪替，換新 token 就能解決。`networking-tests-and-resilience` 決定不做一般性的重試 (要考慮退避與配額)，這裡沒有改變，文件也只寫這一個例外。
- 先看狀態碼再讀內容：API Gateway 自己回的 429 與 404 沒有後端的錯誤格式。不認得的錯誤代碼也只看狀態碼 (樣本是 `shared/backend-contract/error-unknown-code.json`)；App 只需要認得 `unsupported_provider` 一個代碼，它不是網路失敗的類別：`BackendClient` 把狀態碼與內容一起交給憑證請求的呼叫端，由 `BackendAiService` 轉成「不再提供」，其他路由只看狀態碼。
- 取得 AI 摘要憑證的請求使用 App Check 的 limited-use token，有效時間比一般 token 短，其他路由用一般的 token。看得到請求標頭的人可以拿 token 配自己的公鑰換取憑證，這個做法縮短可以重複使用的時間，但不能防止重複使用 (`01-backend-service` 沒有採用防重放)。使用 `limitedUseToken()`，401 之後的第二次請求也要重新取一個，不能改用一般 token。部署後的冒煙測試目前以一般的 token 取得憑證，沒有確認過後端接受 limited-use token；`04-ai-access-tokens` 讓冒煙測試改用它。
- 行為錄成案例表 `shared/fixtures/platform/backend-client-cases.json`：每一列是前後兩次取 token 的結果、兩次回應、預期送出的次數與結果分類。涵蓋 spec「attempts and results」的每一列，加上 API Gateway 自己回的 429 與內容不符的 200。Swift 的測試逐列執行，登記方式比照 `exchange-rate-cases.json`；`15-android-feature-screens` 的 Ktor 用戶端讀同一份。兩個平台各寫一份用戶端，只靠文字描述容易在重試與分類上不一致。
- 決策來源：案例表依架構審查的建議 (2026-12-25)，其餘由主對話代選。

### 主機名稱放 `Config.xcconfig`，兩把 Key 移除

```text
BACKEND_HOST[config=Debug] = <測試環境的主機名稱>
BACKEND_HOST[config=Release] = <正式環境的主機名稱>
```

- `Info.plist` 移除兩個 `*_API_KEY`，加上 `BACKEND_HOST`。只放主機名稱、不放完整網址：`//` 在 xcconfig 是註解。
- 入庫的 `Config.example.xcconfig` 使用 `.invalid` 結尾的假主機名稱，CI 用它建置，不會連到真的後端。
- 主機名稱不是機密 (從安裝檔就能取出)，但依 `02-backend-deployment` 不寫進公開 repo。
- Release 先使用 API Gateway 的預設主機名稱。要不要改用自訂網域，由 `13-finalize-ios-3-0-0` 在上架前詢問使用者 (使用者決定 (2026-12-25))；改用時只改這個設定並重新出 build，程式不用改。
- 上傳腳本加上四項檢查，失敗時只說出設定名稱，不印出值：
  1. 打包前：`Config.xcconfig` 不再定義兩把 Key，而且有正式環境的主機名稱。
  2. 打包後：App 的 `Info.plist` 沒有兩個舊的 Key 名稱，主機名稱等於設定值。
  3. 打包後：App bundle 內的檔案沒有 `sk-ant-` 開頭的文字。
  4. 打包後：`archive.log` 沒有兩個舊的 Key 名稱。
- 未採用：把主機名稱寫在程式碼 (公開 repo)；由 Firebase Remote Config 提供 (多一個相依，而且第一次啟動時還拿不到)。
- 決策來源：主對話代選。

### 匯率與幣別清單改走後端，快取規則不變

- `ExchangeRateService` 與 `CurrencyMetadataService` 的操作 (`fetchLatest`、`fetchCodes`、`refreshIfStale`) 不變，上游換成 `BackendClient`。兩者的 `init` 改收 `BackendClient`，不再收 HTTP client 與設定來源；`ExchangeRateService` 也不再收目前時間。幣別清單仍是 7 天過期、空結果或失敗不清掉快取。
- 匯率以字串解碼，先以 `shared/backend-contract/README.md` 定義的唯一寫法檢查整段文字，再轉成 `Decimal`。`Decimal(string:)` 會接受 `4.7abc` 這種前半段正確的文字，所以不能直接轉；App 也不自訂另一套規則，否則兩個平台與後端接受的範圍會不同。測試讀取 `shared/backend-contract/rate-strings.json` 的每一列。
- `updatedAt` 是必要欄位，對應匯率頁顯示的更新時間；移除「沒有時間就用現在」的退路，避免把舊匯率顯示成剛更新。缺少 `rates` 也是解析失敗，不再當成空的匯率表。
- `nextUpdateAt` 與幣別清單的 `updatedAt` 不解碼，缺少時也不算失敗：App 只在開啟畫面或使用者要求時才查匯率，幣別快取的有效時間從 App 取得清單時起算。
- `source` 是選填欄位，內容是供應商的名稱。Swift 的 `FxRateSnapshot`、`:capabilities` 的 `ExchangeRateTable` 與匯率畫面的 `FxContent` 各加一個選填的來源，畫面顯示這個名稱。`loadExchangeRates` 把來源和計算用的快照分開交給匯率頁，報價不使用它；`:core-model` 的 `FxRateSnapshot` 只給計算使用，不加。後端日後換供應商時，已安裝的 App 會跟著顯示正確的名稱；沒有這個欄位時只顯示更新時間，不以寫死的名稱代替。
- `shared/fixtures/platform/exchange-rate-cases.json` 與 `currency-catalog-cases.json` 改用後端的回應格式重新錄製，另外直接解碼 `shared/backend-contract/` 的樣本。`formatVersion` 維持 1：這兩份只由同一個提交的 Swift 測試讀寫，而版本是所有對照檔共用的常數，加 1 會讓不能再重錄的主題也失效。
- 重新錄製時，這兩份的 Swift 測試改成執行 `SharedExchangeRateProvider` 與 `SharedCurrencyCatalogProvider`，也就是正式交給共用程式碼的實作。`10-migrate-leaf-features` 的測試執行的是它們底下的 Service，由 `APIError` 轉成共用失敗類別的那一段要另外驗證，轉錯時案例表不會失敗。改了之後，兩個平台比對的都是 `ExchangeRateResult` 與 `CurrencyRefreshResult`。
- `shared/CLAUDE.md`「平台能力」一節的規則跟著改寫：匯率改由字串讀取、基準幣別不符與缺少時間都是解析失敗、不再有供應商的錯誤代碼與沒有金鑰的分類。
- 每個回應樣本在 `shared/backend-contract/future/` 另有一份多了不認得的欄位的版本，iOS 測試要從兩份讀出相同的結果。`/v1` 只增不改的前提是舊版 App 讀得懂多出來的欄位；Swift 的 `Decodable` 本來就會忽略，這個測試防止日後改成嚴格的解碼方式。
- 刪除 `Core/Networking/ExchangeRate/`。
- 決策來源：「App 只向後端拿匯率」是使用者決定 (2026-12-24)；匯率寫法的唯一定義、選填的來源與未來版樣本依架構審查的建議 (2026-12-25)，案例表改經平台能力執行依 `10-migrate-leaf-features` 整體審查交接的項目，其餘由主對話代選。

### 發放的憑證只放記憶體 (使用者決定)

**Supersedes**: 03-ios-backend-credentials / Keychain 只存在這台裝置，私鑰只留在記憶體

- App 不把後端發放的憑證寫進 Keychain、偏好設定或任何檔案，關閉 App 後就消失，下次開啟摘要時重新取得。
- 理由：access token 最多 1 小時就到期，存起來幾乎沒有好處，反而多一個能被讀出的地方。原本要存進 Keychain，是因為長期 Key 可以在後端停擺時繼續使用。
- 代價：每次重開 App 後的第一次摘要都要多等一次驗證與取得憑證。
- 這個 change 因此不建立 `SecureCredentialStorage` 與 `KeychainCredentialStore`。使用者自填的 Key 仍要存進 Keychain，由 `13-finalize-ios-3-0-0` 建立兩者。
- 決策來源：使用者決定 (2026-12-26)；`SecureCredentialStorage` 移到 `13` 由主對話代選。

### 憑證的使用與更新規則寫在共用程式碼

`:capabilities` 新增一個平台能力與一個共用規則：

| 型別 | 種類 | 內容 |
| --- | --- | --- |
| `BackendAiService` | 平台能力 | `issueCredential(providerId)`、`fetchModelMenu()` |
| `IssuedAiCredentialSource` | 共用規則 | 決定用記憶體內的憑證、重新取得或回報失敗 |

```text
開啟 AI 摘要
  → 同時進行兩件事，都完成才往下走
      取得憑證
        記憶體內的還有 60 秒以上 → 直接用
        沒有，或剩不到 60 秒     → 取得，最多等 20 秒；失敗就顯示原因
      模型選單
        24 小時內取得過 → 直接用
        過期或從未取得  → 重新取得，最多等 5 秒；失敗或逾時就依「有效的模型」的表決定
  → 產生摘要 (30 秒上限，從這裡開始計時)
      供應商回「Key 無效」 → 捨棄記憶體內的憑證 → 再取一次 → 值不同才重做一次
        換到的又被拒絕   → 捨棄它，顯示驗證失敗，不再換新
      供應商回「沒有權限」 → 顯示驗證失敗，不捨棄、不重新取得
```

- `issueCredential` 的結果帶著憑證種類的原文、解開的內容 (`SecretText`) 與 `expiresAfter`。種類由共用程式碼判讀成列舉 (`access_token`、`api_key`)，不認得的值視為不再提供，兩個平台不必各寫一次。
- 到期時間是送出請求的時刻加上 `expiresAfter`，會比實際略早。目前時間由外部傳入；送出的時刻在未來 (時鐘被調過) 時視為不能用。
- 門檻用 60 秒：一次摘要最多 30 秒，後端保證剛發放的至少有 300 秒，兩邊都留有餘裕。剛取得的憑證直接給等待它的那次摘要使用，不再判斷門檻。
- 剩餘時間不足又取得失敗時，不改用舊的憑證：它幾乎必定在途中到期，畫面顯示的原因會變成驗證失敗，而不是真正的連線問題。
- 同時有兩個請求需要憑證時只向後端取一次。第二個請求被拒絕時，若記憶體內的值和它用的不同，就直接用記憶體內的值。
- 取得與換新都在 App 壽命的 scope 執行 (由建構參數傳入，和 `09-shared-store-core-and-pilot` 的查詢熱來源相同，`SharedEnvironment.close()` 時取消)，呼叫端只等待結果。iPad 可以同時開兩個視窗：關閉其中一個只取消它自己的等待，另一個視窗共用的請求照常完成。
- 等待逾時後請求繼續進行，之後拿到的值留給下一次用。模型選單的請求用同一個做法。
- 「沒有權限」不換新：後端給的仍是同一個工作區的憑證。現行的 `AISummaryService` 把 LKAIKit 的這兩種錯誤都轉成 `.invalidKey`，本 change 把它們分開，畫面上都顯示驗證失敗。
- 只在使用者要求摘要時才取得憑證，沒用過 AI 摘要的裝置不會收到。
- `AiSummaryRequest` 的憑證帶著種類。Swift 的 `AISummaryService` 依種類建立 LKAIKit 的用戶端，所以要先升級到支援 access token 的版本 (`04-ai-access-tokens`)。
- `AiCredentialResolver` 的結果帶著憑證的來源 (列舉，目前只有「後端發放」)，`AiSummaryStore` 依來源決定要不要換新。`13-finalize-ios-3-0-0` 加入自填的 Key 時新增一個來源，種類是 `api_key`，編譯器會指出每個還沒處理新來源的地方。
- `AiCredentialResolver` 改向 `IssuedAiCredentialSource` 取得，`BuiltInCredentialReader` 移除；`AiSummaryProviderOption` 移除 Key 名稱與候選模型，保留 `id` 與內建的預設模型。
- 未採用：App 啟動時就先取得憑證 (發給不用這個功能的裝置)；剩一半時間時在背景換新 (要管理背景工作的生命週期，而取得只多等一次)。
- 決策來源：App 壽命的 scope、來源的列舉、分開兩種失敗與選單的 5 秒上限依架構審查的建議 (2026-12-25)，其餘規則與數字由主對話代選。

### Keychain 只存在這台裝置，私鑰只留在記憶體

已由「發放的憑證只放記憶體 (使用者決定)」取代，沒有實作。以下是原本的內容，只供查閱：

- `KeychainCredentialStore` (`Core/Platform/`)：generic password，service 由建構參數傳入 (正式為 `<bundle id>.issued-credentials`)，account 為供應商 `id`。
- accessibility 與是否同步由同一個建構參數 (保存方式的列舉) 決定，目前只有「只在這台裝置」：`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`，不同步。可同步的項目不能用 `ThisDeviceOnly` 結尾的等級，分成兩個參數會組得出不合法的設定。
- 和 `13-finalize-ios-3-0-0` 的自填 Key 分成兩個 service：自填 Key 要經 iCloud 鑰匙圈同步，發放的 Key 不能離開這台裝置。
- 決策來源：「存進 Keychain」是使用者決定 (2026-12-24)。

### 每次取得憑證都用新的金鑰對

- 以 CryptoKit 產生 X25519 金鑰對，私鑰只留在記憶體，以 `HPKE.Recipient` 解開；`info` 與演算法依 `01-backend-service` 的契約，`04-ai-access-tokens` 沒有改動。解不開時視為回應無法解析。
- 測試先以 CryptoKit 從 `sealed-key.json` 的私鑰導出公鑰，寫成請求使用的 Base64，和樣本的公鑰相同才算通過。只解開樣本驗不到送出的公鑰是否寫對，寫錯時要到連上後端才會發現。
- 能控制裝置的人 (越獄、除錯或攔截自己的流量) 仍可取出憑證，由 Anthropic 工作區的花費上限封住損失。
- 決策來源：公鑰的比對依架構審查的建議 (2026-12-25)，其餘由主對話代選。

### 模型選單由後端提供，正式版也能選 (使用者決定)

**Supersedes**: ai-product-summary / 設定頁新增 AI 開關與模型，Debug 才可換模型

- 「更多」分頁的「設定」畫面，AI 區段的「模型」列與選擇畫面在所有 build 都顯示，內容與顯示名稱來自後端。自訂模型名稱維持只有 Debug 可以輸入。
- 選單在開啟設定畫面或 AI 摘要時才取，保存 24 小時；更新失敗時用上次的選單。AI 摘要最多等 5 秒 (見「憑證的使用與更新規則寫在共用程式碼」的流程)；設定畫面先顯示已有的選單，沒有時顯示載入中，不設這個上限。從未取得過時，顯示目前的模型與「無法取得可選擇的模型」加重試，不列出寫死的清單。
- 選單存在 `PreferenceStorage` 的新鍵 `cache.aiModelMenu`。它是快取，不是偏好設定，`10-migrate-leaf-features` 定下的 7 個偏好鍵與格式不變。
- 有效的模型由共用程式碼 `AiModelSelection` 決定，更新選單失敗或逾時時，「選單」是上次取得的那一份：

| 已存的模型 | 選單 | Release | Debug |
| --- | --- | --- | --- |
| 空 (跟隨預設) | 有 | 選單的預設 | 選單的預設 |
| 空 (跟隨預設) | 從未取得 | 內建預設 `claude-sonnet-5-6` | 內建預設 |
| 在選單內 | 有 | 已存的模型 | 已存的模型 |
| 不在選單內 | 有 | 選單的預設，不改寫已存的值 | 已存的模型 |
| 有值 | 從未取得 | 已存的模型 | 已存的模型 |

- 後端移除某個模型後，選過它的使用者自動改用預設，不會每次都失敗；模型重新開放時又回到原本的選擇。
- 內建的預設模型從 `claude-haiku-5-5` 改成 `claude-sonnet-5-6`，和後端選單的預設相同 (理由見 `02-backend-deployment`「預設模型改成 Sonnet 5.6 (使用者決定)」)。沒有另外選過模型的裝置更新後改用 Sonnet；以前選過 Haiku 的裝置也一樣，因為等於預設的選擇存成「跟隨預設」，分不出兩者。想繼續用 Haiku 時要在設定畫面重新選一次。
- 拒答備援維持停用。原本的理由是 Haiku 5.5 沒有伺服器端備援，預設換成 Sonnet 5.6 後不再成立，現在的理由是：備援會改用選單以外的模型產生摘要，那個模型沒有通過實測，也不是使用者選的。模型拒答時照現在的規格顯示失敗。
- 現有 Debug 候選中的 Sonnet 5.5 與 Opus 5.5 不在新選單內，選過它們的裝置依「不在選單內」那一列處理。
- 決策來源：「由後端提供可選擇的模型選單」(2026-12-24) 與預設模型 (2026-12-25) 是使用者決定，快取時間、有效模型的規則與拒答備援維持停用由主對話代選。

### 錯誤分類加上「App 驗證失敗」

- `APIError` 新增 `appVerificationFailed(underlying:)`：App Check 給不出 token 時帶著它的錯誤，換新 token 後後端仍回 401 時沒有底層錯誤。另外新增 `permissionDenied`，只給 AI 供應商的「沒有權限」使用。`:capabilities` 的網路錯誤類別同步新增兩者。
- App Check 回報 `serverUnreachable` 或逾時歸為傳輸失敗：使用者離線時看到的仍是網路訊息，不是驗證訊息。
- 後端可以停止對舊版 App 發放憑證：已取得的模型選單沒有 App 支援的供應商、取得憑證時收到 `unsupported_provider`，或 `credentialType` 是 App 不認得的值，都代表這個版本不再提供。AI 摘要顯示「目前無法使用總結功能。」，不提供重試，也不使用記憶體內的憑證；不當成網路或驗證錯誤。
- `invalidKey`、`permissionDenied`、`quotaExceeded`、`apiError(code:)` 只用於 AI 供應商的失敗；匯率不再產生它們，對應的字串刪除。
- `:capabilities` 的網路錯誤類別另外新增 `Unclassified` (無法分類)，取代借用的 `Api("unknown")`。它代表平台的實作丟出約定以外的錯誤，匯率與幣別清單由共用程式碼的防護產生；AI 摘要另由 `SharedAiSummaryGenerator` 在認不得供應商或收到 `APIError` 以外的錯誤時直接回報。兩者都不經過 `APIError`，所以它不加對應的 case。改用它的有三處：`fetchLatestOrFailure`、`refreshIfStaleOrFailure`，以及 `ExchangeRateLoading` 給匯率與報價使用的後備意圖。
- 不新增這個類別，匯率與報價會沒有訊息可顯示：現在這種失敗借用服務錯誤代碼的訊息，而本 change 會刪除那兩則。只屬於 AI 供應商的類別若出現在這兩個畫面，也顯示同一則訊息。
- `AiSummaryResult.UnknownFailure` 併入 `Failed(Unclassified)`，畫面仍是「總結失敗，請稍後再試。」。在 Android 實作這個介面之前合併，同一種失敗只有一種寫法。
- LKAIKit 日後新增而 App 還不認得的錯誤維持 `ai-summary-lkaikit-provider` 的決定，顯示服務錯誤 `unknown`：那是供應商回報的失敗，不是平台實作的缺陷。
- AI 供應商的分類錄成案例表 `shared/fixtures/platform/ai-summary-failure-cases.json`。每一列的輸入是 Anthropic 的回應原文 (狀態碼與內容，包含串流途中的 `error` 事件與拒答) 或傳輸失敗，結果是交付的文字片段與失敗類別。iOS 以 `SharedAiSummaryGenerator` 執行，Android 以 `15-android-feature-screens` 的 `LkaiSummaryGenerator` 執行。
  - 以回應原文當輸入，兩個平台使用的 LKAIKit 版本分類不同時也會被發現；以 LKAIKit 的錯誤名稱當輸入，只驗得到 App 自己的對應。
  - 案例涵蓋 spec「chat client failure mapping」中由一次回應決定的每一列，每一種類別至少一列。換新憑證的兩列與取消是共用程式碼的流程，由 Store 測試涵蓋。
  - 升級 LKAIKit 後這份測試失敗，代表供應商錯誤的分類改變，要先確認畫面與換新憑證的行為，不能直接重錄。
  - 下列三種回應各錄成一列：

    | 情況 | 回應 | 依據 | 失敗類別 |
    | --- | --- | --- | --- |
    | token 過期 | 401 `authentication_error` | `04-ai-access-tokens` 實測 | Key 無效，換新憑證一次 |
    | 後端暫停發放 (service account 移出工作區) | 403 `permission_error` | `04-ai-access-tokens` 實測 | 沒有權限，不換新。恢復後同一個 token 就能使用，所以保留記憶體內的憑證 |
    | 工作區的花費達到上限 | 400 `invalid_request_error`，訊息以「You have reached your specified workspace API usage limits」開頭 | Anthropic 的文件，沒有實測 (要先花掉 US$1 以上) | 額度用完 |

| 畫面 | 變更 |
| --- | --- |
| 匯率 | 新增「無法完成 App 驗證；無法顯示即時匯率，請稍後再試。」；橫幅「已連線到 ExchangeRate-API · <時間>」改為「匯率來自 <來源> · <時間>」，「即時匯率 (對 TWD)」每一列幣別下方的「ExchangeRate-API · <時間>」改為「<來源> · <時間>」，因為 App 不再直接連它；沒有來源時橫幅顯示「匯率更新於 <時間>」，每一列只顯示時間；無法分類的失敗顯示「無法顯示即時匯率，請稍後再試。」；刪除未設定 Key、額度用完與服務錯誤代碼三種訊息 |
| 報價 | 新增「無法完成 App 驗證，目前無法計算建議售價。」與「目前無法計算建議售價，請稍後再試。」(無法分類的失敗)；刪除同樣三種訊息 |
| AI 摘要 | 新增「無法完成 App 驗證，目前無法使用總結功能。」與「目前無法使用總結功能。」(不再提供，沒有重試)；刪除「AI 總結尚未完成設定，目前無法使用。」 |
| 設定 | 新增「無法取得可選擇的模型」與重試 |

- 所有字串都有 zh-Hant 與 en。
- 決策來源：明確的無法分類失敗與 AI 摘要的案例表依 `10-migrate-leaf-features` 整體審查交接的項目 (2026-12-25)；案例表的輸入格式、`UnknownFailure` 的合併、訊息文字與其餘內容由主對話代選。

### 隱私清單的內容不變，補上 App Check 的對應

- App Check 送出的資料對應到現有的兩個類別：user agent 對應「其他診斷資料」，attestation 與 assertion object 對應「裝置 ID」。兩者在 `PrivacyInfo.xcprivacy` 已申報為 App 功能用途、不連結身分、不追蹤，所以檔案內容不變；`PrivacyManifestTests` 加上連結 App Check 時兩個類別必須存在的檢查。
- Firebase 文件沒有說明要對應到 App Store 的哪個類別，並寫明由開發者負責；這個對應是主對話的判斷，寫進 `apps/ios/README.md`，送審填寫 App 隱私問卷時使用。
- AI 摘要畫面的揭露文字不變：商品明細仍由 App 直接送到 Anthropic，不經過自己的後端。
- 決策來源：主對話代選。

### 測試不連後端、不碰真的 Keychain

- 單元測試與 UI 測試模式都不初始化 Firebase 與 App Check。
- UI 測試模式以記憶體內的替身取代 `BackendClient`、token 來源、發放的憑證與選單，固定的憑證是明顯的假字串；加一個啟動參數模擬「從未取得選單」。
- 這個 change 不使用 Keychain。`13-finalize-ios-3-0-0` 加入自填 Key 時，再處理測試寫到真的鑰匙圈的問題。
- 決策來源：主對話代選。

### 舊 Key 等 3.0.0 上架後才撤銷

- 回退目標 (`12-migrate-orders-and-app-coordinator` 與 2.7.0 的 build) 仍使用內建的 Key；太早撤銷會讓回退後的匯率與 AI 摘要失效。
- 這兩個 build 在 TestFlight 快到期、需要重新上傳時，要暫時把兩把 Key 加回本機設定。所以使用者從設定檔刪除之前，先把它們存進密碼管理工具 (Anthropic 的 Key 建立後不能再查看)。
- 3.0.0 上架且不再需要回退後：撤銷舊的 Anthropic Key；ExchangeRate-API 的 Key 和後端使用的是同一把，依 `apps/backend/README.md` 的撤換流程先讓後端換成新的，再停用舊的。同時刪除本機舊的打包 log。
- 使用者可以隨時提早撤換，代價是已安裝的舊 build 在更新前無法使用匯率與 AI 摘要。
- 決策來源：主對話代選。

## Implementation Contract

- **後端請求**：以替身的 `HTTPClient` 與 token 來源執行 `backend-client-cases.json` 的每一列，它包含 spec「attempts and results」的全部列；網址只由主機設定與固定路徑組成；缺少或含非法字元的主機不送出請求。
- **匯率**：`4.7123` 解碼後等於 `Decimal(string: "4.7123")`；`4.7abc`、`04.7`、`+4.7`、`1e-5`、`0`、空字串、缺少 `updatedAt`、基準幣別不符都是解析失敗；匯率頁顯示的時間等於 `updatedAt`，來源等於 `source`，沒有 `source` 時不出現任何供應商名稱。
- **案例表**：`exchange-rate-cases.json` 與 `currency-catalog-cases.json` 經 `SharedExchangeRateProvider`、`SharedCurrencyCatalogProvider` 執行，`ai-summary-failure-cases.json` 經 `SharedAiSummaryGenerator` 執行，結果都是共用的失敗類別。`exchange-rate-cases.json` 包含後端一直回 401 的一列 (App 驗證失敗)，所以把 `APIError` 轉換中的任一個類別改錯時，至少一份失敗。
- **無法分類的失敗**：平台實作丟出約定以外的錯誤時，匯率、報價與 AI 摘要都離開載入中並顯示各自的訊息；以 `Api("unknown")` 與 `Api(code = "unknown")` 搜尋 `shared/` 的正式程式碼沒有結果。
- **契約**：每個回應樣本和 `future/` 的同一份讀出相同的結果，選單多出來的供應商被忽略。
- **憑證**：`IssuedAiCredentialSourceTest` 以虛擬時間涵蓋 spec「which credential a summary uses」的七列、20 秒上限、逾時後才拿到的值留給下一次、同時兩個請求只取一次、其中一個取消時另一個仍拿到結果、被拒絕後換新值、後端仍回同一個、不認得的種類不保留。供應商回「沒有權限」時沒有向後端取憑證，記憶體內的值不變。三份憑證樣本與各自的 `future/` 版本都有測試。以假憑證搜尋所有測試輸出、Keychain、UserDefaults 與 App 容器，沒有結果。
- **送出方式**：以 `access_token` 建立的請求只有 `Authorization: Bearer`，以 `api_key` 建立的只有供應商的 API Key 標頭。
- **加密**：iOS 測試從 `shared/backend-contract/sealed-key.json` 的私鑰導出的公鑰和樣本相同，並解出明文；換 `info` 或私鑰都解不開。
- **模型**：`AiModelSelectionTest` 涵蓋上表與 spec「the model a summary uses」；選單沒有回應時，最多 5 秒就以上次的選單、已存的模型或內建的預設送出摘要請求；原本的 `preferences-cases.json` 在沒有選單時，等於內建預設的模型改成 `claude-sonnet-5-6` (讀出的預設、預期存成空值的寫入案例的輸入，以及 Swift 錄製端的預設值一起換，存入的值仍是空的)，其餘結果不變。
- **安裝檔**：Release 打包後，四項檢查都通過；故意留下舊的設定時腳本以非 0 結束，而且輸出不含值。
- **實機 (TestFlight)**：匯率、報價、設定頁選模型、AI 摘要都成功；正式環境的 log 看得到對應的 200；飛航模式下顯示網路訊息，訂單與統計照常。
- **範圍內**：`apps/ios/`、`shared/capabilities/`、`shared/presentation/`、`shared/bridge/`、`shared/build-logic/`、`shared/fixtures/platform/`、`.claude/rules/`、相關文件。
- **範圍外**：後端程式與部署、自填 Key 的畫面、Android、LKAIKit、帳本資料。

## Risks / Trade-offs

- [發放的憑證可以從裝置取出] → 最多 1 小時後失效，而且只能呼叫模型；只有使用 AI 摘要的裝置會收到，另有發放量警報。損失由 `backend-deployment`「The backend issues credentials only while the workspace of the AI provider is limited」的條件封住；其中任一個不成立時，由開發者暫停發放。
- [後端或 Firebase 停擺時，匯率與 AI 摘要都不能用] → 幣別清單有 7 天快取；記憶體內的憑證在到期前仍可使用；帳本功能不依賴網路。代價是停擺超過 1 小時或重開 App 後，沒有自填 Key 的使用者不能用 AI 摘要。
- [選單過期而後端很慢時，摘要最多晚 5 秒開始] → 和取得憑證同時進行；逾時後拿到的選單會存起來，下一次不必再等。
- [App Attest 登記錯誤只有實機才看得到] → 先在測試環境以 debug provider 驗證其他部分，再以 TestFlight 驗證；TestFlight 只有開發者使用，失敗時不影響其他人。登記錯誤修正後要重開 App，因為 SDK 會停止嘗試一天。
- [開發用的 debug token 也能通過正式環境] → token 屬於同一個 App ID。它只留在開發者的機器上，外流時在 Firebase 主控台刪除即失效；README 寫明不可貼進 issue 或 PR。
- [每次開啟 App 的第一次摘要要多等驗證與取得憑證] → 實機確認時以螢幕錄影比較第一次與第二次開啟摘要到出現文字的時間；第一次多出超過 5 秒 (主對話代選的門檻) 時先檢查後端的冷啟動與換發的時間。
- [正式版可選 Opus，單價是預設模型 (Sonnet 5.6) 的 2 倍，由開發者付費] → 選單在後端，刪掉一列就能收回，不必出新版。
- [`12` 完成後的程式和現在不同] → 第一個 task 重新讀過實際程式；介面或檔案位置不同時先以 `/spectra-ingest` 更新本 change。

## Migration Plan

**使用者要做的事**：

| 時點 | 服務 | 動作 |
| --- | --- | --- |
| 接上 App Check 後 | Apple Developer | 在 App ID 開啟 App Attest |
| 接上 App Check 後 | Firebase | 在 App Check 登記 iOS App 的 App Attest (要填 Team ID)，並登記開發用模擬器第一次啟動時印出的 debug token |
| 接上 App Check 後 | 本機 | 在 `Config.xcconfig` 加上測試環境的主機名稱 |
| 出 build 前 | 本機 | 加上正式環境的主機名稱；兩把 Key 存進密碼管理工具後，從設定檔刪除 |
| 出 build 後 | TestFlight | 安裝並確認匯率、報價、模型選擇與 AI 摘要 |
| 3.0.0 上架後 | Anthropic、ExchangeRate-API | 依「舊 Key 等 3.0.0 上架後才撤銷」處理 |

**順序**：在 `features/ios-backend-credentials` 先加新的路徑，再逐一改接匯率、憑證與選單，最後移除內建的 Key；每一步都能建置並通過測試。開發只需要測試環境，正式環境 (`04-ai-access-tokens` 完成) 是出 build 的前提。TestFlight 的 build 出貨後，正式環境就有 App 在使用：`apps/backend/README.md` 操作手冊中「每次正式部署後以已安裝的 App 開一次匯率頁」與「回復不可越過已有 App 依賴的契約」從這時開始適用。

**回退**：裝回 `12-migrate-orders-and-app-coordinator` 的 build，帳本資料不受影響；升級後新增的選單快取對舊 build 沒有作用。後端可以留著不停用。
