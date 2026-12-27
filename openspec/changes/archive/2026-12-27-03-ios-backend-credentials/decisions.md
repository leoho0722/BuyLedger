# 03 代選決定紀錄

使用者 2026-12-26 同意現在開工，先做 App Check、後端連線與匯率 (1.1、2.1 至 2.4)；AI 摘要的憑證等 `04-ai-access-tokens` 的規格定案後再做。沒有另外寫明時，決定來源都是主對話代選。

## 開工確認 (1.1)

- **基底提交**：`3371bcd4` (`12` 的 PR #52)，和 `features/kmp-3.0.0` 的合併基準是 `74ffa30a`。分支 `features/ios-backend-credentials`。
- **測試環境**：部署 `74ffa30a` 時的冒煙測試通過，四條路由沒有 token 時回 401、有 token 時回 200。
- **`spectra validate 03-ios-backend-credentials`**：valid。`spectra analyze` 剩下兩個警告，都是找不到 `shared-presentation-store` 的主規格；它由 `10` 歸檔時建立，5.5 再確認消失。
- **進行中的 PR**：#41、#46、#50、#51、#52 依序疊在一起，本 change 接在最後，合併順序也相同。之後 `13` 會改到同樣的熱點檔 (`AppPlatform.swift`、`Info.plist`、`project.xcproj`)，由 KMP 遷移的對話在本 change 之後接手。
- **逐項核對**：依 `12` 分支上的實際程式，由兩組唯讀查證逐項比對 design 與 tasks 提到的型別、檔案與介面。和規格不同而改了規格的有：
  - 三個畫面對網路失敗的分類是窮舉的 `switch`，少處理任何一個新類別都無法編譯，所以 2.3 同時處理三個畫面。
  - `ExchangeRateTable` 沒有來源欄位，2.3 先加上選填的來源，2.4 才使用。
  - 主機名稱無效沒有對應的錯誤類別，歸為傳輸失敗，不另外新增類別。
  - 案例表 `missing supported codes` 在新格式是解析失敗，`entries without a code` 沒有對應的情況。
  - `BLUITestCurrencyMetadataConfigurationStore` 只提供匯率 Key，改接後沒有用途，由 2.4 刪除。

## App Check 與啟動順序 (2.1)

### A1 啟動設定改收 `LaunchMode` 與 `FirebaseSetupClient`

- 原本 `AppLaunchConfigurator.configure` 直接呼叫 `FirebaseApp.configure()`，並自己判斷是不是測試，測試無法確認順序。
- 改成由外部傳入執行方式與設定 Firebase 的操作，順序與「測試時都不執行」就能直接測試。
- 未採用：以掃描原始碼確認順序。它看不出實際執行的先後。

### A2 App Attest 的環境固定為 `production`

- App Check 不接受開發環境的證明。Debug 使用除錯用的提供者，不會用到這個設定，所以不分建置設定。

### A3 token 的自動更新只在 `Info.plist` 關閉

- SDK 會把程式碼設定的值存進偏好並優先使用，兩處都設定時，之後只改 `Info.plist` 不會生效。由測試確認程式碼沒有設定它。

### 驗證

- 先寫測試再實作。實作之前 4 個測試失敗，原因都符合預期：沒有設定提供者、沒有關閉自動更新、沒有 entitlements，以及故意改錯的隱私清單 (裝置 ID 改成連結身分、其他診斷資料改成分析用途，兩個案例都被擋下)。
- 還原隱私清單並完成實作後，同樣的 5 個測試類別全部通過 (19 個測試，其中 5 個是測試替身的預期失敗)。
- Release 模擬器建置通過；產物的 `Info.plist` 關閉自動更新，隱私清單在產物內，entitlements 沒有被放進產物。App Attest 只能在實機確認，由 2.2 之後的實機驗收處理。

## 後端連線與錯誤分類 (2.3)

### B1 「沒有權限」提前和「Key 無效」分開

- 規格把這一步寫在 3.3。2.3 新增類別時就讓 `AISummaryService` 分開回報，畫面的文字不變，仍是「AI 服務驗證失敗，目前無法使用總結功能。」。
- 理由：不提前做，新的類別在 3.3 之前沒有任何地方會產生，也沒有測試能經由實際的服務確認它。
- 未採用：只新增類別，等 3.3 再使用。

### B2 等待上限由自己計時，不依賴 App Check

- App Check 取得 token 時沒有逾時設定，也不能取消。`AppCheckTokenSource` 同時等待答覆、15 秒與取消，先發生的決定結果，之後才到的答覆不處理。
- 時鐘由外部傳入，測試不必真的等 15 秒。

### B3 主機名稱以允許的字元檢查，不只檢查能不能組成網址

- `URLComponents` 會接受帶有使用者名稱或連接埠的內容，token 可能因此送到別的地方。只接受英數字、連字號與點，其他都當成沒有設定。

### B4 換新 token 可能拿回舊的，不另外比對

- App Check 正在取得 token 時，要求換新會併入同一次取得，可能拿回後端剛拒絕的那一個 (SDK 原始碼標記為已知問題)。
- 發生時第二次請求仍是 401，畫面顯示「App 驗證失敗」，使用者按重試就會恢復。視窗很短，所以不加比對與再次換新的邏輯。
- 未採用：比對兩次的 token，相同時再換一次。它要多一種「第三次請求」的情況，規格也只允許重送一次。

### 驗證

- **先失敗再通過**：以故意改壞的程式執行，新測試都因行為不符而失敗，沒有編譯錯誤；其中 3 項以 1 分鐘的時限結束。改回正確的程式後，相關的 17 個類別 108 項全部通過。
- **案例表**：`shared/fixtures/platform/backend-client-cases.json` 有 15 個案例，和規格「attempts and results」的九列逐一相符，另有一次性 token 兩例、API Gateway 自己回的 429、未知代碼的 503，以及內容不符的 200 兩例。
- **改壞後會被擋下**：接受不合法的主機名稱、取消後仍送出請求、401 之後不重送，三種改法都有測試失敗。
- **全部單元測試與截圖** (iPhone 17，iOS 27.2)：2,622 項通過、2 項失敗、1 項略過，失敗的兩項都不是這次改動的程式：
  - `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`：已知的 issue #19。
  - `stop_重做中的寫入還沒結束_等它結束才返回`：當時同時在跑別的測試，電腦很忙；單獨重跑 3 次都通過。已告知負責這支程式的對話。
- **共用模組**：`cd shared && ./gradlew check` 0 失敗。正式程式碼搜尋 `Api("unknown")` 沒有結果。
- **假的 App Check token**：搜尋所有測試的輸出沒有結果。

## 匯率與幣別清單改走後端 (2.4)

### 草稿的獨立審查

編譯之前由三位未參與實作的審查者 (`opus-xhigh-reviewer`：規格、正確性、測試與文件) 檢查，每項發現再由另一位查證。

| 發現 | 處理 |
|---|---|
| `FxStatusBanner` 的 Preview 使用只在 Debug 存在的 `FxViewState.sample`，Release 無法編譯 | 修正：包進 `#if DEBUG`，並實際建置 Release |
| `BackendRateTests` 的方法回傳存取範圍較窄的型別，測試無法編譯 | 修正 |
| 公布時間的單位錯誤時，換算成毫秒會讓 App 當掉 | 修正：超出 `Date.distantPast` 至 `Date.distantFuture` 時是解析失敗，案例表加上 `time of the rates out of range`，Android 也要相同 |
| 缺少時間的測試以正式型別計算預期的錯誤 | 修正：改用測試自己的型別與固定的錯誤碼 |
| 測試標記的情境不夠精確、README 的替身與實機排除清單過時、Preview 名稱仍是「已連線」 | 修正 |
| `HTTPClientProtocol` 的 `decode` 沒有呼叫端 | 刪除 |
| `send` 只剩測試使用，`stream`、`bytes(for:)` 原本就沒有正式呼叫端 | 延後：`network-error-handling` 的規格寫明以 `HTTPClient.send` 確認請求內容，刪除前要先改規格，和 AI 摘要憑證的規格更新一起處理 |
| `apps/backend/README.md` 仍寫停用匯率 Key 會讓所有已安裝的 App 失去匯率 | 延後：加進 5.2 要更新的文件，和內建 Key 的移除一起改寫 |
| 改名後的舊 snapshot 圖檔不會自動移除 | 重錄時一併刪除 |

### 驗證

- **先失敗再通過**：以故意改壞的程式執行，13 項新測試因行為不符而失敗，沒有編譯錯誤。改回正確的程式後，相關的 17 個類別 86 項全部通過。
- **改壞後會被擋下**：把解析失敗轉成傳輸失敗時，兩份案例表都失敗；拿掉公布時間的範圍檢查時，匯率案例表讓 App 當掉。兩者還原後都通過。
- **案例表**：以後端的格式重新錄製並逐列核對。匯率 27 例，含公布時間超出範圍與後端一直回 401；幣別清單 17 例。
- **截圖**：匯率頁有來源與沒有來源的淺色、深色，以及最大字級共 5 張，逐張檢查正確。沒有來源時只顯示時間，不出現供應商名稱。
- **全部單元測試與截圖** (iPhone 17，iOS 27.2)：2,628 項中 2 項失敗、1 項略過，失敗的兩項和 2.3 相同，都不是這次改動的程式：
  - `insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`：已知的 issue #19。
  - `stop_重做中的寫入還沒結束_等它結束才返回`：負責的對話確認是測試假設了執行順序，會在 `08` 封存的 PR 修正。
- **共用模組**：`cd shared && ./gradlew check` 0 失敗。以 `exchangerate-api` 搜尋 `apps/ios/BuyLedger/` 的程式、設定與字串，沒有結果 (搜尋區分大小寫；`CurrencyMetadataRecord` 的註解仍寫供應商名稱，5.1 改寫)。
- **Release**：iPhone 17 模擬器的 Release 建置成功，沒有使用到只在 Debug 存在的型別。
- **UI 測試** (`OrderEditKeyboardDismissUITests` 先單獨通過，再跑 `FxUITests`、`QuoteFeesUITests`、`QuoteUITests`、`OptionPickerCurrencyUITests` 與 `RootNavigationLaunchUITests`)：
  - iPhone 17 (iOS 27.2)：鍵盤 2 項通過；五個類別 38 項通過、1 項略過。
  - iPad Air 11 (M4) (iPadOS 27.2)：鍵盤 2 項通過；五個類別 39 項通過。第一輪跑到一半，模擬器無法啟動 App，10 項因此失敗，其餘 29 項通過 (含 `OptionPickerCurrencyUITests` 的 24 項)。清除並重新開機後，以同一份建置重跑失敗的四個類別，15 項全部通過。
- **連測試環境的實測** (iPhone 17，iOS 27.2，Debug 建置，正式模式，2026-12-27)：
  - 匯率工具：來源文字是「匯率來自 ExchangeRate-API · 12/26 08:00」，150,000 韓元換算為 $3,715，匯率是 1 KRW = 0.0248 TWD；清單的每一列也帶同樣的來源與時間。
  - 報價試算：韓元定價 10,000 時建議售價 $250、預估獲利 $2 (0.9%)；目標毛利改成 20% 時建議售價 $310、預估獲利 $62 (20.1%)。以匯率頁的 3,715 ÷ 150,000 手算，成本約 247.7，除以 0.8 約 309.6，兩個結果都相符；畫面的總成本也是 $248。
  - 沒有登記的 debug token：顯示「無法完成 App 驗證；無法顯示即時匯率，請稍後再試。」，換算與清單是「—」與「尚未連線」，沒有假的匯率。
  - iPad Air 11 (M4) 的匯率工具顯示相同的來源、時間與換算結果。
  - 截圖共 5 張 (匯率工具的成功與被拒絕、報價試算的輸入與結果、iPad 的匯率工具)，逐張打開檢查，沒有截斷或重疊。

## App Check 的登記與固定的 debug token (2.2)

使用者 2026-12-27 確認：Apple Developer 的 App ID 已勾選 App Attest，Firebase 的 App Check 已登記 iOS App 的 App Attest 與模擬器的 debug token。App Attest 的 token 有效時間維持預設的 1 小時，Apple Developer 的「App Attest Opt-In」不需要勾選。主對話確認過建置產物的主機名稱不是範本的假值。Release 的 App Attest 要到實機安裝 TestFlight 的 build 才能驗證 (5.6)。

### B5 所有模擬器共用一個 debug token，存放在 macOS 鑰匙圈

- **決定**：使用者選擇 (2026-12-27)。debug token 存成鑰匙圈項目 `com.leoho.BuyLedger.app-check-debug-token`，以環境變數 `AppCheckDebugToken` 帶進 App；`verify` skill 的 `sim-ui.sh launch` 在正式模式自動帶入。
- **理由**：每台模擬器預設各自產生 token，空間不足要清除模擬器時就會換新，每次都要重新登記。
- **替代**：以 Firebase CLI 登記新的 token，每次清除後仍要多做一步，而且每個 App 最多 20 個；寫進共用的 scheme 會把 token 提交到公開的 repo。
- **限制**：這個 token 登記在正式的 iOS App，也能通過正式環境，所以只留在開發者的電腦，README 寫明不可寫進檔案、對話、log、issue 與 PR。
- **證據**：同一台 iPhone 17 模擬器，帶入沒有登記的值時被拒絕，改帶鑰匙圈的值就載入匯率。模擬器自己的 token 已經登記過，仍然被拒絕，表示 App 使用的是帶入的值。以帶入的方式啟動後，工具的 log 沒有 token。

## 憑證規則改成短效 token、只放記憶體 (2026-12-26 更新規格)

使用者 2026-12-26 確認 `04-ai-access-tokens` 的規格，並決定發放的憑證只放記憶體。這次只改規格，3.1 之後才實作。

### C1 `SecureCredentialStorage` 與 Keychain 實作移到 `13`

- 這個 change 不再把任何憑證存進 Keychain，所以不建立它們。`13-finalize-ios-3-0-0` 加入使用者自填的 Key 時才需要，由它建立。
- 未採用：先建立介面但沒有任何地方使用。

### C2 剩餘時間不足又取得失敗時，不用舊的憑證

- 以前的規格在 5 秒內取不到新 Key 時，會先用已存的 Key。短效 token 剩不到 60 秒時幾乎必定在途中到期，畫面會顯示驗證失敗，而不是真正的連線問題。
- 所以直接等待，最多 20 秒，失敗時顯示取得憑證的失敗原因。

### C3 憑證種類由共用程式碼判讀

- 平台只回傳後端給的原文，`IssuedAiCredentialSource` 決定認得哪些種類。Android 不必再寫一次，兩個平台對新種類的反應也相同。

### C4 `HTTPClient` 的 `send`、`stream` 與 `bytes(for:)` 在 5.1 刪除

- 匯率改接後端之後，這三個方法不再有正式的呼叫端，只剩測試使用。它們的規格 (請求如何組成) 改以 `BackendClient` 驗證。
- 不在 2.4 刪除：那時的主規格還要求以它們驗證，先改規格再刪。

## AI 憑證的使用規則 (3.1)

使用者 2026-12-26 同意開始這一步，範圍只有共用的 Kotlin 程式碼。

### E1 介面沿用 Android 端已經實作的形狀

- `15` 的 Android 實作已依同一份契約寫好 `BackendAiService`，形狀符合這個 change 的規格，所以直接沿用，再加上把平台錯誤轉成失敗結果的函式。審查後選單的 `providers` 改成回應中的全部供應商，見 E6。
- 平台交出的 `IssuedAiCredential` 帶種類的原文與期限；`IssuedAiCredentialSource` 判讀後交給摘要的是 `AiCredential`，種類只有認得的兩種。
- 未採用：自己另訂一組名稱。內容等價，合併時卻會衝突。

### E2 請求在 App 的範圍執行，呼叫端只等待

- 關閉視窗只取消自己的等待，請求照常完成。等超過 20 秒時回報連線失敗，之後拿到的憑證留給下一次。
- App 的範圍結束而呼叫端還在時，回報無法分類的失敗。直接把取消往外丟，摘要會無聲結束。

### E3 檢查到不能用時立刻從記憶體移除

- 剩餘時間不足、時鐘被調到取得之前，或被供應商拒絕，都先移除再請求。之後取得失敗，再把時鐘往回調，也不會用到舊的憑證。
- 剛取得的憑證直接交給正在等待的摘要，不檢查剩餘時間：檢查後再取一次，只會得到同樣短的憑證。

### E4 被拒絕的憑證記在進行中的請求上

- 換新時已經有請求在進行，就加入它。它拿到的若是被拒絕的那一個，不保留，要求換新的摘要收到驗證失敗。

### E5 換到的憑證又被拒絕時捨棄它

- 介面新增 `discard`。沒有它時，換到的憑證會留在記憶體，下一次摘要先用一次已知無效的憑證。
- 只捨棄值相同的那一個：另一個摘要可能已經換成別的憑證。請求還在進行時也記下來，拿到同一個就不保留。

### E6 選單的過濾放在共用程式碼

- 平台交出回應中的全部供應商，這個版本不支援的由 `supportedProviders` 略過。
- 理由：「哪些供應商能用」是決定畫面結果的規則，每個平台各寫一次時會不一致。
- 影響：`15` 的 Android 實作在解碼時已經過濾，再過濾一次結果相同；`15` 的對話同意拿掉。

### E7 「不再提供」只有一種回應

- 狀態碼 400 而且錯誤代碼是 `unsupported_provider` 時才是 `NotOffered`。其他情況都能重試，誤判時畫面會少了重試按鈕。
- 這條規則由平台判斷，所以錄成兩個平台都要通過的 `backend-ai-service-cases.json`。案例檔由 `15` 的對話撰寫，3.2 的 Swift 端比對同一份。401 只放一列，確認能力層照樣交出 App 驗證失敗；換新 token 的規則已在 `backend-client-cases.json`。
- 未採用：平台交出狀態碼與代碼、由共用程式碼判斷。那會讓共用介面帶著 HTTP 的細節。

### E8 `BackendAiService` 放在兩個平台的網路組

- `IosNetworkBindings.backendAi` 與 `AndroidNetworkBindings.backendAi`。理由：Android 的匯率、幣別清單與 AI 共用同一個後端用戶端，放 AI 摘要那一組會多出第二個。
- 決策來源：`15` 的對話提議，主對話同意 (2026-12-26)。

### 審查

- **第一輪** (2026-12-26，沒有參與實作的子代理，逐項由另一個子代理查證)：必修 1 項、建議 7 項，全部成立並修正。必修是換到的憑證又被拒絕時會留在記憶體 (E5)；建議包含選單過濾的位置 (E6)、`NotOffered` 與 `Failed` 的條件 (E7)、五個沒有測到的情況與 `@throws` 說明。
- **複查** (同日，另一個沒有參與的子代理)：必修 0 項、建議 6 項。
  - 已修正：`shared/CLAUDE.md` 補上 401 的例外；兩個測試補上會漏掉的檢查；design、spec 與這份紀錄補上 `discard`。
  - 留給 3.2：E7 的案例檔。
  - 告知 `15`：拿掉 Android 解碼時的過濾，並更新它的文件。

### 驗證

- **先失敗再通過**：以會編譯但行為錯誤的版本執行，第一批 25 項新測試中 19 項失敗；改成正確的版本後全部通過。
- **改壞後會被擋下**：逐一改錯 30 處判斷 (上限、剩餘時間的兩側、起算時刻、共用請求、供應商分開、取消、換新、捨棄、選單過濾與種類)，每一處都有測試失敗。
- **共用模組**：`cd shared && ./gradlew check` 0 失敗，共 3,356 項測試 (同一項在 Android 與 iOS 各執行一次時分開計算)。
- **假憑證**：搜尋所有測試的輸出與報告沒有結果。

## 向後端取得 AI 憑證的 Swift 實作 (3.2)

使用者 2026-12-26 同意開始這一步。以下由主對話代選。

### F1 不另立 Service，`SharedBackendAiProvider` 直接使用 `BackendClient`

- 平台只負責一次請求與解封，沒有其他規則。多一層 Service 只會把同樣的方法再宣告一次。Android 的 `HttpBackendAiService` 也是這個形狀。
- `AppPlatform` 因此多一個 `backendClient`，正式 App 和匯率、幣別清單共用同一個用戶端。
- 替代做法：比照匯率建立 `AICredentialService`。未採用，除非之後有 Swift 畫面也要直接使用憑證。
- 名稱以 `Provider` 結尾，和 `SharedExchangeRateProvider`、`SharedCurrencyCatalogProvider` 相同。原本叫 `SharedBackendAiService`，全部單元測試時被守門測試擋下：檔名以 `Service` 結尾的檔案不可以使用另一個 `Service`，而它實作的共用介面就叫 `BackendAiService`。它是轉接型別，不是 App 的 Service，所以改名，不替守門規則加例外。

### F2 憑證在 Swift 只經過區域變數

- 解開後立刻包成 `SecretText` 交給共用程式碼，不放進任何 Swift 型別的屬性。回應型別只有加密後的內容，被印出來也看不到憑證。

### F3 讀錯誤代碼不影響失敗分類

- `BackendResponse.errorCode` 在內容不是後端格式時是 `nil`，由狀態碼決定結果。API Gateway 自己回的 400 因此是 `Http`，不會被當成解析失敗。

### F4 「裝置上找不到憑證」的測試附上對照

- 搜尋 Keychain、UserDefaults 與 App 容器的每一個檔案。另一個測試先把文字寫進三個地方，確認同一個搜尋找得到；任何一處無法搜尋時丟出錯誤，不當成沒有找到，並有測試確認列不出的資料夾會丟出錯誤。
- 這個測試直接使用 `issueCredential` 的結果，沒有經過保存憑證的 `IssuedAiCredentialSource`，摘要也使用不寫入磁碟的連線設定。這兩段要等 3.3 接線後才存在，已加進 3.3 的驗證項目。

### F5 案例檔使用 `15` 的對話寫好的內容

- 28 列原樣放進 `shared/fixtures/platform/`，Swift 端重新產生後沒有差異。比原本約定多了一列 401、兩列內容不是後端格式的 400，與一列密封內容過短，`15` 的對話提議，主對話同意。
- 變異檢查發現沒有案例的預設模型不是第一個，讀錯時測不出來，由主對話加上「default model is not the first one」，共 29 列。

### 審查 (3.2)

- **第一輪**：三位沒有參與實作的審查者分別看正確性、安全，以及測試與風格，每個面向的發現再由另一位查證。沒有發現程式錯誤或憑證外洩。
  - 必修，共用模組給 Swift 的介面摘要還沒更新：已用 Gradle 重新產生，檢查通過。
  - 必修，四處只有一個地方使用的 `static`，以及一行超過 100 字元：已改正。
  - 建議，裝置搜尋會略過列不出的資料夾與 UserDefaults 的鍵名：已改成丟出錯誤與一併檢查，並加上測試。
  - 建議，沒有測試讀取契約的錯誤樣本：已新增 `BackendResponseTests`。
  - 建議，AI 摘要串流回應的組法重複一份：已移到共用的 `AISummaryServiceTestSupport`。
  - 建議，案例表的規則漏了 AI 憑證：`shared/CLAUDE.md` 與 `ios-integrations.md` 已補上。
  - 建議，裝置搜尋沒有經過正式的摘要連線與保存憑證的物件：3.3 接線後才存在，已加進 3.3 的驗證項目。
  - 不採用，會同步到 iCloud 的 Keychain 項目可能找不到：查證後不成立，本機寫入的項目讀得到。
- **第二輪複查**：由另一位審查者看修正的差異，沒有發現行為問題。補上一個測試型別的說明，拆掉當參數用的 tuple，並把搜尋工具和它的測試移到同一個資料夾。

### 驗證 (3.2)

- **共用模組**：`cd shared && ./gradlew check` 0 失敗，共 3,361 項；之後新增的「App 重新啟動後重新取得憑證」在 Android 與 iOS 各通過一次。
- **先失敗再通過 (Koin)**：還沒登記 `BackendAiService` 時，對應的測試因找不到定義而失敗，登記後通過。
- **規格情境**：這一步的情境都有測試或排除的理由。
- **先失敗再通過 (Swift)**：實作前 33 項測試有 13 項失敗，實作後全部通過。
- **變異檢查**：把正式程式改壞 26 處，每處都要有測試失敗。第一次有 5 處沒有測試失敗，補上測試後 26 處都有測試失敗：
  - 預設模型一律取第一個：案例表加一列。
  - 解開的內容不是文字時照樣交出：新增 `open_內容不是文字_解析失敗`。
  - 2xx 的範圍放寬到 3xx，或縮成只有 200：新增 `successBody_狀態碼在範圍前後_只有2xx成功`。
  - 模型選單收到 401 後不換新 token：新增 `respond_第一次回401_依路由再取token`，四條路由都檢查。
- **守門測試抓到兩個問題**：檔名以 `Service` 結尾的型別引用另一個 Service，改名為 `SharedBackendAiProvider`；加密用的固定文字被當成畫面文字，改成先存成區域常數。兩者都沒有替規則加例外。
- **全部單元測試與截圖** (iPhone 17，iOS 27.2)：2,648 項中 2,641 項通過、1 項略過、5 項是預期的失敗，1 項失敗是已知的 issue #19 (`insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`)。

## AI 摘要改用後端發放的憑證 (3.3)

使用者 2026-12-27 同意開始這一步。以下由主對話代選。

### G1 選單沒有支援的供應商時的驗證移到 4.1

- 模型選單的儲存庫在 4.1 才建立，3.3 沒有選單可以判斷。3.3 只處理取得憑證時的兩種「不再提供」：`unsupported_provider` 與 App 不認得的憑證種類。
- 替代做法：3.3 先直接讀一次選單。未採用，4.1 會整段換掉，而且每次摘要會多一個請求。

### G2 憑證的來源以 `AiCredentialOrigin` 表示，目前只有「後端發放」

- `AiCredentialResult.Available` 帶著來源，AI 摘要的 Store 只替後端發放的憑證換新。`13` 加入使用者自己填的 Key 時新增一種來源，不必改換新的規則。
- 替代做法：以憑證種類判斷。未採用，後端也可能發放 API Key，種類和來源是兩件事。

### G3 無法分類的失敗合併成一種

- 刪除 `AiSummaryResult.UnknownFailure`，改用 `Failed(NetworkFailure.Unclassified)`，畫面仍顯示「摘要失敗」的一般訊息。兩種寫法表示同一件事時，每個平台都要處理兩次。

### G4 能不能重試由共用狀態決定

- `AiSummaryPhase.Failed` 提供 `canRetry`，只有「不再提供」是 `false`。替代做法是由畫面依訊息判斷，兩個平台可能不同，所以未採用。

### G5 換新憑證重做摘要時清除已收到的文字，時間上限重新計算

- 供應商拒絕憑證幾乎都發生在送出文字之前，但串流途中也可能收到同一種錯誤。重做的摘要是另一份回答，接在舊的文字後面會重複。
- 30 秒從每次送出摘要請求開始計算，取得與換新憑證的時間不計入。

### G6 摘要的連線不使用快取

- 原本用 `URLSession.shared`，它的快取可能把摘要內容寫入磁碟。改用 `.ephemeral` 設定，另外把 `urlCache` 設為 `nil`。測試與正式 App 使用同一份設定。

### G7 UI 測試的後端替身以真的加密發放假憑證

- `BackendClient(configuration:)` 收到公鑰後，以和後端相同的方式加密固定的假憑證，所以 UI 測試會走過正式的取得、解封與保留流程；換新由共用程式碼的測試涵蓋。單元測試的替身也用同一個方法，不再有兩份加密的程式碼。
- 替代做法：直接替換 `SharedBackendAiProvider`，回傳解好的憑證。未採用，UI 測試就驗不到這一段的接線。
- 「從未取得模型選單」以 `-BLUITestLoadFailure aiModels` 指定，沿用既有的參數，不另外新增一種。
- `BLUITestAISummaryConfigurationStore` 只用來提供假的 Key，已經沒有用途，所以刪除。

### 審查 (3.3)

- **第一輪**：四位沒有參與實作的審查者分別看共用程式碼、Swift 程式與憑證安全、測試，以及規格、風格與文件，每個面向的發現再由另一位查證。沒有發現正式程式的邏輯錯誤或憑證外洩。
  - 必修，`AppPlatformBLUITestTests.swift` 少一行 `import BuyLedgerSharedCapabilities`，測試會編譯失敗：已補上。
  - 必修，UI 測試的後端替身把 `request.provider` 放進字串內插，違反守門測試：已改成先取出要用的值。
  - 建議，UI 測試只確認摘要畫面有出現，沒有確認摘要內容：已改成等待摘要的文字。
  - 建議，不能重試的畫面沒有截圖：已新增 `aiSummaryView_不再提供_沒有重試鈕`。
  - 建議，沒有測試確認換新的憑證會沿用到下一次摘要：已在換新的測試最後多送一次重試，仍只有兩次憑證請求。
  - 建議，`Config.example.xcconfig` 仍說 App 會使用 Anthropic Key，以及說明文字的用詞與排列：已改正。
  - 不採用，另加測試確認正式的 `AISummaryService()` 使用不快取的設定：測試只能讀到同一份設定，擋不住之後有人傳入別的設定；規則已寫在 `ios-integrations.md`。
- **第二輪** (另外兩位審查者加一位查證者，看第一輪之後的完整差異)：沒有必修項目。4 項文件建議中 3 項查證成立，已改正；另一項是 `README.md` 沒列 `AISummaryCredential`，查證後不必列，仍順手補上。`README.md`「撤換金鑰」寫明 Anthropic Key 只有舊版 App 使用。之後只改了 Markdown 文件。

### 驗證 (3.3)

- **連測試環境的實測** (iPhone 17 模擬器，iOS 27.2，2026-12-27；LKAIKit 用本機的 `feat/anthropic-access-token`)：建立一筆測試訂單、在設定開啟 AI 總結，再從訂單分頁產生摘要。
  - 摘要完整出現，內容有商品「茶」、數量 1、單價 120 TWD 與小計 120 TWD。同一時間測試環境的 log 有一筆 `POST /v1/ai-credentials`，狀態碼 200、平台 `ios`、709 毫秒。
  - 接著再產生一次也成功，後端沒有新的請求：第二次沿用記憶體內的 token。
  - App 的資料容器 (174 個檔案) 與這次的執行紀錄都找不到 `sk-ant-`，畫面也沒有 token。Keychain 由單元測試以假憑證檢查。
  - 結束後刪除測試訂單、來源與類別，並關閉 AI 總結。
- **先失敗再通過**：實作前 `AiSummaryStoreTest` 的 26 項中有 6 項如預期失敗，實作後通過。
- **共用模組**：`cd shared && ./gradlew check` 共 3,379 項，0 失敗、0 略過 (先前寫的 3,464 項把 `build-logic` 的 85 項算了兩次)。
- **失敗分類的案例檔**：34 個案例錄製後，和人工從 LKAIKit 原始碼推導的預期逐列相同；複查的審查者另外推導一次，結果也相同。
- **變異檢查**：Kotlin 15 處、Swift 28 處，每處都有測試失敗，包含把「沒有權限」轉回「Key 無效」。
- **守門測試抓到一個問題**：`AiCredentialType` 的 `find` 公開給 Swift 卻沒有人使用，已改成 `internal` 並重新產生介面摘要。
- **全部單元測試與截圖** (iPhone 17，iOS 27.2)：2,654 項中 2,647 項通過、1 項略過、5 項是預期的失敗，1 項失敗是已知的 issue #19 (`insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`)。
- **UI 測試** (`AISummaryUITests` 與 `RootNavigationLaunchUITests`)：iPhone 17 有 4 項通過、1 項略過，iPad Air 11 (M4) 有 5 項通過。
- **規格情境**：缺少測試的情境都屬於 4.1、4.2 與第 5 組任務。
- **LKAIKit 升到 0.3.3** (2026-12-27)：0.1.0 沒有以 access token 建立用戶端的介面。使用者同意發佈後改用 0.3.3，它的內容就是實測時使用的本機提交。重新建置後跑 AI 摘要、後端能力、平台能力組裝與案例表等 15 個測試類別，80 項全部通過。

## 模型選單與預設模型 (4.1)

以下決定都由主對話代選。預設模型改成 Sonnet 5.6、選單由後端提供、只有 Debug 可以自行輸入模型是使用者的決定。

### H1 保存的模型可以是空的，代表跟隨預設

- `Preferences.aiSummaryModel` 改成可為 `null`。選擇預設模型時存成空值，之後後端換了預設就會跟著換。實際使用的模型只由 `AiModelSelection` 決定。
- 替代做法：讀取時就補上預設模型。未採用，讀取偏好時還不知道選單的預設，補上之後也分不出是使用者選的還是預設。

### H2 保存的模型不在選單內時改用預設，不改寫保存的值

- Release 使用選單的預設模型，後端重新開放那個模型時選擇就會恢復。Debug 照樣使用自行輸入的模型。
- 能不能自行輸入由 App 以 `SharedConfiguration.allowsCustomAiModels` 傳入，畫面與摘要讀同一個值，不各自判斷 `#if DEBUG`。

### H3 選單保存後端回傳的全部供應商

- 包含這個版本不支援的，讀取時以 `AiModelMenu.provider(id)` 找，並刪除 `AiModelMenuResult.Success.supportedProviders`。App 更新後不必重新取得就能使用新的供應商。
- 選單沒有這個版本支援的供應商時，AI 摘要顯示「不再提供」且沒有重試，設定頁顯示沒有可選擇的模型。

### H4 更新的時機

- 存在偏好儲存的 `cache.aiModelMenu`，收到後 24 小時內 (含剛好 24 小時) 不重新取得；時鐘被調到收到的時刻之前時重新取得。
- 同時需要選單的畫面共用一次請求。請求在 App 的範圍執行，畫面關閉或等待逾時之後才收到的選單仍會保存。
- 設定頁的重試不看 24 小時，一律向後端更新。
- 設定頁只在畫面出現時取得選單，不在 Store 建立時取得，否則開啟一次會送出兩次請求。

### H5 AI 摘要等憑證與選單都有結果才送出

- 兩者同時取得，選單最多等 5 秒，之後以上次的選單決定模型；從未收到時使用選擇的模型或內建的預設。等待時間不計入 30 秒。
- 選單更新失敗只寫進紀錄 (`AiModelMenu <種類>`)，不顯示給使用者。

### H6 另一個視窗更新選單時，開著的設定頁不立刻更新

- 審查發現的情況：iPad 開兩個視窗，甲停在設定頁，乙產生摘要時收到新的選單，而且後端換了預設。使用者在甲選了舊的預設，會存成跟隨預設，之後使用新的預設。
- 決定不處理：這和「在後端換預設之前選了當時的預設」的結果相同，本來就是跟隨預設的意思。設定頁再次出現時會更新。
- 替代做法：設定頁訂閱選單的變更。未採用，多一個訂閱與一種意圖，只影響同時符合兩個視窗、選單超過 24 小時、後端換了預設的情況。

### 審查 (4.1)

三位沒有參與實作的審查者分別看共用程式碼、測試，以及介面、iOS 與風格，每個面向的發現再由另一位查證，沒有被推翻的項目。

- **必修，都已修正**：
  - `AISummaryStoreFactoryTests` 有一處仍用舊的參數名稱，測試會編譯失敗。
  - `AiModelMenu.provider(id)` 會匯出給 Swift 卻沒有測試呼叫：改成擴充函式，不再匯出。
  - Swift 介面摘要沒有重新產生：已重新產生。
  - 設定頁的 reducer 在處理意圖時直接讀取選單，不是純函式：改用狀態裡的選單。
  - `StoreBindingsTest` 讀取選單的測試混用真實執行緒與虛擬時間，會偶爾失敗：App 範圍的工作也改用虛擬時間。
  - `AiModelSelectionTest` 比對的型別不同，編譯失敗：已修正。
  - 設定頁的 4 張基準圖仍是舊的預設模型：已重錄，逐張比對後只有「模型」那一列的文字不同 (`claude-sonnet-5-6`)。
- **建議，已採用**：
  - 選單屬性只給 reducer 與狀態的推導使用，改成 `internal`。
  - 補上測試：選單的預設和內建的不同時怎麼保存、從未收到選單又等不到回應、憑證與選單同時取得、Debug 可以自行輸入模型。
  - 情境名稱改成 Sonnet 5.6、同步設定的說明、`AIModelOptions` 與 `Alert` 的成員移進型別本體，只有一個測試使用的選單移進該測試。
- **不採用**：`AIModel` 的 `init(_:)` 留在 extension，移進本體會失去編譯器產生的 memberwise init。另一項是 H6。
- **修正後的複查**：另外兩位沒有參與實作與修正的審查者，分別看共用模組與 iOS。上述必修項目都確認修好，沒有新的必修項目。
  - 已採用的小修正：補上沒有選過模型時 (`nil`) 的對映測試、把「Debug 可以自行輸入模型」移成獨立的測試、載入中狀態的說明、一行過長的程式與一處註解標點。
  - 不處理：同時符合「24 小時內收到的選單沒有支援的供應商」、「按了重試」、「回應之前離開設定頁再回來」時，畫面會停在無法取得，直到下次進入設定頁或再按一次重試。發生條件很少，要避免就得讓這種選單每次進入設定頁都重新詢問後端。

### 驗證 (4.1)

- **共用模組**：`./gradlew check` 通過，3,450 項測試，沒有失敗與略過，採用複查的小修正後再跑一次也通過；包含 KDoc、模組分層與 Swift 介面摘要的檢查。
- **iOS**：受影響與守門的 27 個類別共 178 項，重錄基準圖之前只有 3 項失敗，都是設定頁的基準圖；重錄後 `SnapshotMoreTests`、`SettingsServiceCaseTests`、`AiSummaryProviderCatalogTests` 共 11 項通過。採用複查的小修正後重新建置，再跑改到的類別共 41 項通過。
- **兩個平台的案例表**：偏好與供應商目錄由 Swift 重錄，內容和手動修改的完全相同。
- **故意改錯程式，確認測試會失敗**：Kotlin 28 處、Swift 7 處，最後每一處都有測試失敗。第一輪有 2 處沒有測試發現，已補上：設定頁的重試沿用快取而沒有向後端更新，以及更新過期的選單時仍顯示載入中。
- **還沒執行**：UI 測試與連接測試環境的實測，和 4.2 的畫面一起做。

## 設定頁的模型選擇 (4.2)

以下決定都由主對話代選。選單的內容、預設模型，以及只有 Debug 可以自行輸入模型是使用者的決定。

### J1 載入中保留目前模型的名稱，旁邊加上轉圈

- 目前的模型是已知的，收到選單後文字不會跳動。從未收到選單時名稱等於模型代碼 (`claude-sonnet-5-6`)。
- 轉圈沒有文字，所以朗讀的值另外寫成「claude-sonnet-5-6，載入中」。
- 替代做法：整列改顯示「載入中」。未採用，會看不到目前使用的模型。

### J2 能不能自行輸入只看共用狀態的 `allowsCustomAiModel`

- 畫面不用 `#if DEBUG` 判斷，所以 `orders.general.label.model` 等 8 個字串在 Release 也會抽取，移除字串目錄的手動標記。整份目錄不再有手動管理的字串。
- 正式版沒有選單時，「模型」列只顯示文字，不能點選。

### J3 選擇畫面直接接收 `SettingsViewState`

- 正式畫面、Preview 與快照使用同一個入口。只傳個別的值時，把「可以自行輸入」寫死成固定值不會有測試失敗。
- `SettingsViewState.sample` 改成已收到選單，設定頁的 4 張基準圖重錄，逐像素比對只有「模型」那一列不同。

### J4 重開 App 後仍保留，以正式模式實測

- UI 測試模式每次啟動都會清除保存的設定。沒有新增「保留設定」的啟動參數，UI 測試改為離開設定頁再回來，重開 App 由兩台模擬器連測試環境實測。
- 重試按鈕需要「第一次失敗、第二次成功」的情境，`-BLUITestLoadFailure` 新增 `aiModelsFirstReadOnly`。

### J5 記錄但不處理的兩件事

- 模型名稱使用系統的次要文字色，淺色外觀的對比是 3.44:1，低於專案的 4.5:1。同一頁的「正體中文」、「新台幣」與全 App 的 18 處 `LabeledContent` 都是這樣，只改這一列會和其他列不一致，另外整批處理。
- 正式版停在選擇畫面時，選單剛好更新成沒有支援的供應商，畫面可能彈回，或顯示請使用者輸入模型的空畫面。要同時符合的條件很少，下次進入設定頁就會恢復。

### 審查 (4.2)

兩位沒有參與實作的審查者分別看正確性與畫面、測試與風格，發現再由另一位查證。

- **必修，已修正**：iPad 的並排版面沒有返回鍵，離開設定頁的 UI 測試失敗。既有的 `SettingsPreferenceUITests` 有相同的問題，一起修正。
- **建議，已採用**：重試按鈕的 UI 測試、載入中的朗讀、修飾器順序、測試的三段註解與 closure 換行。
- **修正後的複查**：另外兩位審查者確認上述項目都修好。必修 1 項：離開設定頁的 helper 是導覽，要放在 Page Object，已移到 `SettingsScreen.leave(from:)`。
  - 已採用的建議：`SettingsInputFocusUITests` 改用同一個 helper (原本在 iPad 沒有真的離開設定頁，讀到的是同一個畫面)、載入中的朗讀移到狀態並加上兩種語言的測試、補上三個規格情境的標記、模型代碼與名稱集中在 `AIModelSeedFixture`、快照測試改名、排版。
  - 不採用：陣列參數的括號貼合寫法，和同一個檔案的其他三處一致。

### 驗證 (4.2)

- **單元測試與截圖** (iPhone 17，iOS 27.2)：第一輪守門測試與設定頁相關的 304 項、採用複查建議後再跑的 282 項都通過。新的 18 張基準圖涵蓋有選單、載入中、從未取得三種狀態與選擇畫面，各有淺色、深色與最大字級，已逐張看過。
- **UI 測試**：iPhone 17 與 iPad Air 11 (M4) 第一輪各 7 項通過 (`SettingsAIModelUITests`、`SettingsPreferenceUITests`、`AISummaryUITests`)，採用複查建議後再跑 `SettingsAIModelUITests`、`SettingsPreferenceUITests`、`SettingsInputFocusUITests`，各 8 項通過。選擇 Haiku 之後，摘要請求的模型是 `claude-haiku-5-5`。
- **故意改錯程式，確認測試會失敗**：刪除重試按鈕送出的意圖、選擇畫面固定提供自行輸入、「模型」列固定可以點選、載入中不顯示轉圈，四處都有測試失敗。
- **連接測試環境實測** (兩台模擬器)：「設定」顯示後端選單的「Claude Sonnet 5.6」，選擇畫面列出 Haiku 5.5、Sonnet 5.6、Opus 5.6；選擇 Haiku 後重開 App 仍是「Claude Haiku 5.5」，並各產生一次完整的摘要。測試用的訂單、來源與類別已刪除，模型改回 Sonnet 5.6。
- **載入中的朗讀**：暫時讓選單延遲 8 秒回應，載入期間「模型」列的值是「claude-sonnet-5-6，載入中」，收到後變成「Claude Sonnet 5.6」；延遲的程式已還原。
- **Release 組態**：在同一台模擬器覆蓋安裝 Release 版，選擇畫面只列出三個模型，沒有「自訂模型」。打包時停用符號上傳。
- **字串目錄**：Debug 與 Release 各抽取 720 個 key，和目錄的 720 個完全相同，沒有手動管理或過時的項目。英文介面以從未取得選單的情境確認。

## 移除內建的 Key 與打包前後的檢查 (5.1、5.2)

以下決定都由主對話代選，依據是 design「主機名稱放 `Config.xcconfig`，兩把 Key 移除」與「舊 Key 等 3.0.0 上架後才撤銷」。

### K1 打包前同時檢查設定檔與 Release 的建置設定，留著空值也算不通過

- 只看設定檔會漏掉寫在專案檔的值，只看建置設定會漏掉只給 Debug 的值。`Config.xcconfig` 的註解不算。
- 空值也拒絕：設定名稱還在時，之後填回值不會有任何提醒。
- 替代做法：只檢查設定檔。未採用，規格要求建置設定也不可以定義 Key。
- 設定檔只接受 `BACKEND_HOST`，其他名稱一律拒絕，只印出名稱。`xcodebuild` 會把全部設定連同值寫進打包的 log，改名保留的 Key (例如 `ANTHROPIC_API_KEY_OLD`) 也會留在 log。打包的 log 另外搜尋 Anthropic 憑證開頭的文字。由架構審查提出。

### K2 主機名稱是範本的 `.invalid` 或格式不對時，視為沒有填

- 範本的值能通過「不是空的」檢查，打包出來的 App 卻連不到後端。
- Release 和 Debug 相同時也拒絕：Release 填成測試環境時，格式的檢查會通過，要到 TestFlight 才會發現。兩個主機名稱填反時仍無法發現，因為 repo 是公開的，不能寫入正式的主機名稱，所以 5.4 請使用者確認。由安全稽核與架構審查提出。

### K3 加上 `--check-config`，只檢查本機設定

- 5.4 要在使用者填好設定之後驗證，那時還不能打包，也不在可以打包的分支。這個選項不限分支、不打包，只印出通過或缺少的設定名稱。
- 替代做法：5.4 由主對話直接讀設定檔確認。未採用，主對話不讀取這個檔案。

### K4 以整支腳本搭配假的 `xcodebuild` 測試

- 測試在暫存目錄建立假的 repo，驗證到的是「不通過就不會執行下一步」，不只是函式的回傳值。任何輸出含有假 Key 或主機名稱時，案例失敗。
- 替代做法：只測試抽出的函式。未採用，漏接其中一個函式時測試仍會通過。
- CI 的 `ios-unit-tests` 也會執行，因為它需要 macOS 的 `plutil`。

### K5 沒有使用者的介面與替身一起移除

- `AppPlatform.appConfigurationStore` 與它的替身已沒有讀取者，一起刪除；主機名稱由 `BackendClient` 使用的設定來源讀取。
- `IosAiSummaryBindings` 只剩一個成員仍保留：`13-finalize-ios-3-0-0` 會加入自填 Key 的儲存。
- `MockURLProtocol` 只留「回應」、「轉址」與「失敗」三種結果，配合 `HTTPClient` 只剩 `data(for:)`。

### K6 文件

- 風險的條文改成「後端發放的憑證可以被取出」，前提只引用 `backend-deployment` 的需求，不另外列出條件。
- README 的「撤換金鑰」改成「內建 Key 的舊版 App」：現在的 App 沒有 Key 可以撤換，需要說明的只剩舊版要怎麼續期，以及什麼時候撤銷。
- 逐列檢查改動後有影響、已同步的文件：`.claude/rules/ios-integrations.md`、`apps/ios/CLAUDE.md`、`apps/ios/README.md`、`shared/CLAUDE.md`、`shared/README.md`、`apps/backend/README.md`、`Config.example.xcconfig` 的註解、根目錄 `README.md` (`capabilities/` 的說明)、`.claude/skills/verify/SKILL.md` (需要連後端的項目)。
- 核對後不用改：`.claude/rules/ios-firebase-privacy.md` (App Check、啟動順序與 entitlements 在 2.1 已寫好)。「產物不對外散布」的遙測說明由 `13-finalize-ios-3-0-0` 改寫，它會加上同意的選項。

### K7 帶憑證或使用者內容的請求不跟隨轉址

- `URLSession` 預設會帶著自訂標頭與本文送往新的主機，App Check token、供應商的 Key 與摘要指令 (含訂單的商品) 會因此外流。後端與供應商目前都不轉址，這是預防設定錯誤。後端向供應商送出的請求已經有相同的限制。
- `HTTPClient` 每次送出時拒絕轉址；AI 摘要的請求由 LKAIKit 送出，所以在建立連線時設定。
- `RedirectRefusingDelegate` 使用 completion handler 的版本：`async` 的版本會讓 Swift 6.4.4 的編譯器當掉。
- 替代做法：只比對新網址的主機，相同就跟隨。未採用，兩邊的端點都是固定路徑，沒有需要跟隨的情況。

### K8 取不到 App Check token 時記錄錯誤的網域與代碼

- 失敗轉成共用類別之後只剩「App 驗證失敗」，實機的 App Attest 第一次在 5.6 驗證，登記錯誤時看不出原因。
- 只寫每一層 `NSError` 的網域與代碼，以及伺服器回應的 HTTP 狀態碼，不寫說明文字與網址。伺服器拒絕時 App Check 的代碼固定是 0，狀態碼只寫在說明文字裡，所以只取出狀態碼。
- 等待超過 15 秒時也記錄一筆：請求沒有送到後端，後端的 log 查不到。使用者關閉畫面的取消不記錄。
- 替代做法：在三個 `Shared*Provider` 記錄全部失敗。未採用，後端的失敗在後端的 log 查得到，只有 App Check 的原因留在裝置上。

### K9 規則引用的需求在 `04-ai-access-tokens` 歸檔後才進入主規格

- `.claude/rules/ios-integrations.md` 引用「The backend issues credentials only while the workspace of the AI provider is limited」，它目前只在 `04` 的 delta。`04` 的 4.2 要等 `15` 改用新版 LKAIKit，`15` 又排在 `03` 之後，所以不能把「`04` 已歸檔」列為 `03` 的合併條件。
- 這段期間的做法以 `apps/backend/README.md` 的「暫停或停用 AI 摘要的憑證」為準，它已經是新的做法；主規格仍是停用 Key 的舊需求，由 `04` 歸檔時取代。

### 審查 (5.3)

審查整個 change 的完整差異 (以分支切出點為基準)。七位沒有參與實作的審查者分別看正確性、測試、文件、風格、規格 (`/code-review`)、安全 (`/spectra-audit`) 與架構 (`fable-arch-reviewer`)，每個面向的發現再由另一位查證，沒有被推翻的項目。

- **必修，都已修正**：
  - 「裝置上找不到憑證」的測試把偏好儲存換成記憶體替身，驗不到共用程式碼寫進 UserDefaults：改用獨立 suite 的真實偏好儲存。
  - `13-finalize-ios-3-0-0` 的「A privacy manifest ships with the application」複本少了本 change 加入的 App Check 內容，歸檔時會把它寫掉：由持有 `13` 的對話補上，已核對檔案。
- **建議，已採用**：
  - 帶憑證的請求不跟隨轉址 (K7)、App Check 失敗的紀錄 (K8)、設定檔只接受 `BACKEND_HOST` 與打包 log 另搜尋 Anthropic 憑證的開頭 (K1)、Release 和 Debug 主機相同時拒絕 (K2)。
  - 上傳腳本的失敗訊息在 bash 3.2 會印出錯誤的檔案路徑：已修正並加上測試。
  - 四處過時的註解、根目錄 `README.md`、`.claude/skills/verify/SKILL.md` 的說明。
  - `15-android-feature-screens` 的「The backend host is a build setting of each configuration」複本少了「with a transport failure」：由持有 `15` 的對話補上，已核對檔案。
- **交給別的 change**：`apps/ios/README.md` 的「回退用的 build」要列出 3.0.0 (427)，由 `09` 至 `12` 的歸檔 PR 加上。
- **第一次複查**：另外三位審查者分別看 Swift、上傳腳本與文件，發現再由另一位查證。
  - 必修，都已修正：`apps/ios/CLAUDE.md` 沒有寫 `--check-config` 任何分支都能執行；`MockURLProtocol.StubResult` 的 case 沒有逐一說明參數；一行超過 100 字元。
  - 建議，已採用：上述儲存測試的流程沒有真的寫入偏好，改成後端替身會回傳模型選單，並先確認選單已寫進這個 suite；App Check 伺服器拒絕時多記 HTTP 狀態碼，逾時也記錄；`Config.xcconfig` 的值會進入安裝檔或打包 log 的說明；兩個腳本測試的案例改得更嚴格；5.4 加上確認主機名稱沒有填反；K9。
- **第二次複查**：另外兩位審查者分別看 Swift 與上傳腳本、文件，沒有新的發現。App Check 的狀態碼以 SDK 的原始格式核對，被拒絕與暫停重試期間的錯誤都取得到，輸出不含網址與回應內容。之後只移除一個測試字串的行尾空白。

### 驗證 (5.1 至 5.3)

- **全部單元測試與快照** (iPhone 17，iOS 27.2，2026-12-27)：2,676 項中 2,669 項通過、1 項略過、5 項是預期的失敗。1 項失敗是已知的 issue #19 (`insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`)。
- **UI 測試** (匯率、報價、設定、AI 摘要、幣別選擇、啟動與旋轉等 16 個類別)：
  - iPhone 17：75 項通過、1 項略過、0 失敗。略過的是只有寬版面才有的側邊欄。
  - iPad Air 11 (M4)：73 項通過、3 項略過、0 失敗。略過的是只有窄版面才有的日期區段與返回鈕。這次執行在第一次複查的修正之前，之後只改了 App Check 的紀錄與單元測試；UI 測試的後端替身不經過 App Check，所以沒有重跑。
  - 執行期間的「Invalid frame dimension」警告是既有的，`06-legacy-store-import` 已決定不修；本 change 的 5.1 至 5.3 沒有改到畫面。
- **共用模組**：`cd shared && ./gradlew check` 通過，3,362 項，0 失敗、0 略過 (不含 `build-logic`)。
- **上傳腳本**：`upload-testflight-tests.sh` 的 36 個案例通過；在複本改壞 19 處，每處都有測試失敗。以真正的本機設定執行 `--check-config`，如預期拒絕打包，只印出兩把 Key 的設定名稱。
- **故意改錯程式，確認測試會失敗**：憑證寫進偏好、`HTTPClient` 跟隨轉址、AI 摘要跟隨轉址，三處都有測試失敗，之後還原。
- **殘留搜尋**：兩把 Key 的名稱與 `BuiltInCredentialReader` 在 `apps/ios/` 與 `shared/` 只剩上傳腳本、它的測試，以及 `apps/ios/README.md`「內建 Key 的舊版 App」的說明。差異中沒有主機名稱、Key 或 debug token。
- **規格情境**：107 個情境中 95 個有測試，12 個記錄了不測的理由，沒有缺少。
- **還沒驗證**：實機的 App Attest、正式環境與打包後的四項檢查，由 5.4 至 5.6 進行。

## 打包前的本機設定 (5.4)

- **兩把 Key 已存進 macOS 登入鑰匙圈，並從設定檔刪除** (2026-12-27，使用者要求由主對話代做)：項目是 `com.leoho.BuyLedger.exchange-rate-api-key` 與 `com.leoho.BuyLedger.anthropic-api-key`，帳號都是 `ios-app`。存入後讀回比對一致才刪除，過程沒有印出值。
  - 使用者沒有指定密碼管理工具，由主對話代選鑰匙圈：App Check debug token 已經放在同一個地方。登入鑰匙圈不會同步到其他裝置。
  - 只改這個分支使用的 `Config.xcconfig`。主目錄、`release`、`w08`、`w09` 的設定檔仍有同樣的兩把 Key，因為那些分支的 App 還會讀取；從其中一處打包新版之前也要刪除，上傳腳本會擋下沒有刪除的情況。
- **正式環境的主機名稱已填入** (2026-12-27，使用者要求由主對話代做)：主機名稱在 bootstrap 部署後就固定，不必等正式部署。Debug 與 Release 兩行分別和測試、正式環境的 stack 輸出比對，沒有填反。
- **打包前檢查通過**：`upload-testflight.sh --check-config` 的結果是 0。
- 正式環境在 2026-12-27 部署並通過檢查，之後重跑打包前檢查，結果仍是 0。任務寫的「使用者回覆沒有填反」由主對話比對 stack 輸出代替，因為使用者把這一項交給主對話。

## 合併與打包 (5.5)

- **PR #63** 在 2026-12-27 開啟，使用者同意推送並開 PR，先不合併。提交是 `f255c0e1`：審查過的 `cf7bfcc2` 加上併入 feature branch (只有文件與網站，沒有衝突) 與 build 號 428。
- 推送前以實際的值比對整個分支的提交，沒有供應商的 Key、debug token、主機名稱或 AWS 帳號 ID。
- **CI** (`f255c0e1`)：後端、iOS 單元測試與兩個平台的共用模組測試都通過，UI Regression 依條件略過。
- **前提成立** (2026-12-27)：
  - 使用者在 iPhone 15 Plus 從 2.8.0 (426) 更新到 3.0.0 (427) 並確認各項功能正常，內容記在封存的 `12` 的 `decisions.md`「安裝前的備份與實機確認 (7.5)」。
  - `09` 至 `12` 已由 PR #64 封存。以合併後的主規格驗證本 change，沒有找不到 MODIFIED 或 REMOVED 目標的警告。主目錄的 checkout 還停在封存前的提交，所以驗證在暫時的複本執行。
  - 逐項比對封存前後的主規格：本 change 要取代的需求中，只有 `ai-order-summary` 的「AI summary provider is a configured value with a single extension point」被更新過 (`reducer` 改成 `store`、`orders container` 改成 `orders tab`)，delta 的複本已改成相同用詞；`shared-presentation-store` 的兩項是封存時才建立的，delta 只有本 change 要改的內容不同；其餘都沒有變動。
- **合併**：併入 feature branch 後的提交 `d763bdbb` 沒有衝突，和審查過的 `cf7bfcc2` 相比只多了 build 號與 feature branch 的文件、網站、規格。CI 全部通過 (UI Regression 依條件略過)，併入目前的 feature branch 不會改變檔案樹。以 `--match-head-commit` 合併，合併提交是 `5c76d67d`，內容和 `d763bdbb` 相同。
- **合併後的 CI** (`5c76d67d`)：全部通過，UI Regression 依條件略過。
- **打包與上傳** (2026-12-27，使用者同意)：由 KMP 遷移的對話執行，因為後端的對話已經結束，還沒開始打包。
  - 從 feature branch 的 `e72ffb5e` 打包，它和 `5c76d67d` 只差 `CLAUDE.md`，CI 通過。使用另外複製的 repo，設定檔取自這個分支的 worktree，只有 `BACKEND_HOST`。
  - 上傳腳本的檢查全部通過：設定檔、`Info.plist`、App 的檔案與打包的 log 都沒有供應商的 Key，主機名稱和設定相同。
  - 3.0.0 (428) 已上傳 TestFlight (到期日 2027-03-27)，在同一個提交標上 `ios-v3.0.0-b428` 並推送。

## 實機確認 (5.6，2026-12-27)

- **使用者回報**：在 iPhone 15 Plus 安裝 3.0.0 (428) 之後正常，並附上資料遷移狀態頁的截圖。主對話提供的步驟有七項：匯率的來源與更新時間、報價、選擇模型、連續開啟兩次 AI 總結、飛航模式、Anthropic 正式工作區的用量，以及狀態頁的「立即比對」。使用者以一句話回覆整體正常，沒有逐項列出，所以這裡不寫成逐項確認。
- **還沒確認的一項**：AI 摘要的用量有沒有記在 Anthropic 的正式工作區。它不影響這個 build 能不能使用，但綁錯工作區時花費上限不會生效，所以移到 `13-finalize-ios-3-0-0` 的 5.8，由使用者在送審之前確認並記下日期 (主對話代選)。`04-ai-access-tokens` 的 5.2 原本寫由本 change 的 5.6 確認，也以 `13` 的結果為準。
- **狀態頁** (21:41 的截圖)：寫入 74 次、比對 26 次、公式對照 45 次；不符、遺漏寫入與公式對照不符都是 0，八種資料的筆數兩邊相同，最近一次比對是 21:41:35 的「兩邊相同」，沒有記錄到問題。
- **正式環境的 log** (唯讀查詢)：使用者操作的時段只有 iOS 的三個請求，全部是 200。

| 時間 (台北) | 路由 | 狀態 | 後端處理時間 |
| --- | --- | --- | --- |
| 21:40:31 | `GET /v1/ai-models` | 200 | 315 毫秒 |
| 21:40:31 | `POST /v1/ai-credentials` | 200 | 646 毫秒 |
| 21:41:02 | `GET /v1/exchange-rates/{base}` | 200 | 20 毫秒 |

  - 前兩個請求遇到冷啟動，上表之外各另加約 0.2 秒。正式環境只接受通過 App Check 的請求，所以 App Attest 在實機上取得的驗證有效。
  - 這段時間只有一次憑證請求。使用者有沒有再開一次 AI 總結沒有紀錄，所以不當成沿用記憶體內憑證的證據；沿用由單元測試確認。
- **等待時間**：使用者沒有提供螢幕錄影，所以沒有記下第一次與第二次開啟 AI 總結的完整等待時間；上表只有後端的部分，不含裝置取得驗證與模型產生文字的時間。使用者沒有反映等待太久，主對話決定不為這個數字再請使用者錄影 (主對話代選；替代做法是另外錄影，得到的數字不影響任何設定)。
- **後端操作手冊**：從 2026-12-27 起有 App 使用正式環境，`apps/backend/README.md` 中「正式環境部署後」與影響已安裝 App 的步驟開始適用。

## 3.0.0 上架後待使用者完成的事

舊的 TestFlight build (3.0.0 (427) 與更早) 內建兩把供應商的 Key，不再需要換回這些 build 之後才能處理：

- 在 Anthropic 撤銷舊的 Key。
- 撤換 ExchangeRate-API 的 Key，依 `apps/backend/README.md`「撤換 ExchangeRate-API Key」的順序：先更新兩個環境的 secret 並重新部署，確認之後才停用舊的。
- 刪除本機舊的打包 log，以及各個 checkout 的 `Config.xcconfig` 與 macOS 鑰匙圈中保存的這兩把 Key。

## 封存 (5.7，2026-12-27)

- `spectra archive` 在獨立的 clone 執行：新增 10 項、修改 13 項、移除 1 項需求。`backend-client-access` 是新規格，Purpose 由主對話補寫；`spectra validate --specs` 沒有新的警告。
- **審查**：沒有參與實作的 `opus-xhigh-reviewer`，等級 `high` (改到規格)，看完整 diff。不需要架構審查：只有規格與紀錄。以腳本逐項比對 (略過 `@trace`)，新增與修改的需求和 delta 逐字相同，沒有動到其他需求。
  - 必修 1 項：5.6 的用量確認沒有結果，也沒有寫明移到哪裡。已補在「實機確認」。
  - 建議 7 項都採用：下一點的規格落差、後端與 iOS README 過時的敘述、後端連不上時立刻送出的情境補上「選單不到 24 小時」(規格與 delta 一起改)、憑證請求次數的寫法、這一節，以及上架後待辦的順序與清除項目。
- **封存之後暫時不一致的規格**：憑證改成短效 token 的後端需求在 `04-ai-access-tokens` 的 delta，還沒進主規格。下列三份仍是發放原始 Key 的舊敘述，和 `api-key-handling` 不同。`04` 封存之前以 `shared/backend-contract/README.md` 與 `apps/backend/README.md` 為準 (原因見 K9)。
  - `backend-ai-service`、`backend-api-access`：憑證的欄位與每天更新一次。
  - `backend-deployment`：停止發放的做法，以及 `api-key-handling` 引用的「The backend issues credentials only while the workspace of the AI provider is limited」。
