## Context

- KMP 遷移第 15 個 change，Phase 5 第二段，和 `14` 在同一條分支上開發，一起在 iOS 3.0.0 送審之前合併進 `features/kmp-3.0.0` (依 `13` 修改後的 `kmp-migration-governance`；兩個 PR 的分法見 `14` 的 design「發佈與分支銜接」)。對共用模組與 iOS App 的改動隨 iOS 3.0.0 的 430 出貨，再由 431 取代。
- BuyLedger 後端 (`01-backend-service`、`02-backend-deployment`) 已上線，iOS 3.0.0 使用它，正式主機名稱由使用者在 `13` 決定。正式環境目前只接受 iOS App：每個平台的 App ID 各自一個 GitHub secret，Android 的 `FIREBASE_ANDROID_APP_ID` 還沒填。
- `14` 已合併：
  - Android 專案與 `:bridge` 的 Android 入口：`AndroidSharedEnvironment` 以 `make<Feature>Store(...)` 建立 19 個共用 Store，`:app` 以 `appSharedEnvironment()` 取得它；Store 不登記在 Koin。
  - 每個平台能力都有綁定：名稱排序、時區與日曆來源、時區改變的事件、錯誤紀錄是真的，其餘在 `platform/unavailable/` 回報不可用。綁定以 `AndroidPlatformBindings` 的必要參數檢查：`:app` 少交一個能力就不能編譯；`:bridge` 少註冊一個能力時，`:bridge` 的測試失敗並指出型別。`:app` 不依賴 Koin。
  - Navigation 3 與 `StoreViewModel` (每個導覽元素一個 Store)：畫面離開時先取走輸出、關閉 Store，再把輸出交給 `AppCoordinator`；進行中的寫入不取消也不等待。sheet 與對話框由 `OverlaySceneStrategy` 呈現，以導覽元素的編號指定要關閉哪一層。
  - 行程層級的 `AppSessionStore`、它的啟動準備 `AndroidLaunchPreparer`、資料庫失敗畫面 (可以移開打不開的帳本)，以及畫面關閉後寫入失敗的通知。
  - 裝置時區只有一個來源 (`DeviceTimeZone`)：畫面的日期與統計一起更新。
  - 資料庫毀損時不自動刪除，也不產生新備份；照片檔案遺失時訂單仍可編輯與儲存；備份 agent 與三份備份規則。
  - CI 的 debug 與 release 建置。
- 平台能力 (都在 `:capabilities`，本 change 把 `14` 的暫時綁定逐一換成真的)：`ExchangeRateProvider`、`CurrencyCatalogProvider`、`AISummaryGenerator`、`PreferenceStorage` (同步鍵值，Android 啟動時預載 DataStore)、`BiometricAuthenticator`、`AppEnvironmentEvents` (`10`)；`CalendarReminderScheduler`、`SystemSettingsOpener` (`11`)；`BackendAIService` (`03-ios-backend-credentials`) 與 `SecureCredentialStorage` (`13`；只保存自填的金鑰)；共用規則 `PhotoNormalizationSpec` (`12`)。要等待的能力是 `suspend` 成員 (`10`)。
- 共用規則與案例表 (`10`)：`PreferencesCodec` 持有 7 個 key、預設值與模型、月目標的規則，案例表 `shared/fixtures/platform/preferences-cases.json`；匯率與幣別清單的快取、過期判斷、「空結果或失敗不清空快取」與錯誤分類留在 Swift，由 Swift 錄成 `currency-catalog-cases.json` 與 `exchange-rate-cases.json` (`03-ios-backend-credentials` 起是後端的回應格式)，後端請求的重試與錯誤分類錄在 `backend-client-cases.json`，AI 供應商的錯誤分類錄在 `ai-summary-failure-cases.json` (都在 `03-ios-backend-credentials`)，Android 的實作以同一份案例表驗證。
- 照片 (`12`)：平台端依 `PhotoNormalizationSpec` (最長邊 1600 px、JPEG 品質 0.75) 正規化，寫到照片目錄的 `.staging/`，把路徑以 `PhotosImported` 送進 `OrderEditStore`。Store 的狀態只有照片參照：已存的是雜湊與位元組數，新挑選的是暫存檔的路徑；存檔時由 `:data` 搬到內容定址位置。Store 不檢查已存照片的檔案，檔案遺失或毀損由平台的照片載入程式判斷。沒有存檔就關閉表單時，Store 以 `StagedPhotos.discard` 刪除暫存檔；平台只刪除匯入完成時表單已經關閉、沒有交給 Store 的檔案。
- 訂單編輯 (`12`)：`OrderEditState.draft` 是目前可以保存的草稿，`OrderEditSeed.Restored(draft)` 從草稿開啟表單。訂單在別處被改過、被刪除，或合併的來源變動時，`OrderEditPhase` 回報 `Conflict`、`Deleted` 或 `SourcesChanged`，不覆蓋別處的修改。
- 啟動 (`12`、`13`)：`AppSessionStore` 依 `AppLaunchPreparer` 的結果決定啟動階段；Android 的 `AndroidLaunchPreparer` 固定回報 `LegacyDataState.ABSENT`，設定頁沒有資料遷移入口。App 鎖是 `AppSessionState.showsLockScreen`，和啟動階段互相獨立。
- 導覽 (`12`)：目的地詞彙是 `:presentation` 的 `Destination`，Store 以輸出送出目的地，Coordinator 解讀。
- 憑證 (`03-ios-backend-credentials` 與 `13` 之後的形狀)：
  - 安裝檔不含供應商的金鑰。匯率、幣別清單、模型選單與 AI 摘要的憑證都向後端取得，iOS 的後端請求經過 Swift 的 `BackendClient`。
  - `BackendAIService` 只有「取得憑證」與「取得選單」兩個成員；取得憑證回傳種類的原文、`SecretText` 與 `expiresAfter`，種類的判讀、到期計算與換新都在 `IssuedAICredentialSource`。發放的憑證最多 1 小時失效，只放記憶體 (使用者決定 (2026-12-26)，`03-ios-backend-credentials`)。選單的快取 (`AIModelMenuRepository`) 與有效的模型 (`AIModelSelection`) 都在共用程式碼。同時只送一個請求、等待的上限 (5 秒與 20 秒)、逾時後才到的值照樣存起來，也由共用程式碼在 App 壽命的 scope 處理，平台能力只做一次請求或一次讀寫。
  - `SecureCredentialStorage` 只給自填的金鑰用，讀、存、刪都是 `suspend` 成員，結果為「找到 (`SecretText`)／沒有／失敗 (類別)」與「成功／失敗 (類別)」；帳號名稱是供應商的 `id`，共用程式碼不寫死任何供應商。
  - `AICredentialResolver` 先讀自填的金鑰，沒有時才向 `IssuedAICredentialSource` 取得；自填的被供應商拒絕時不換新，也不改用發放的。
  - 設定畫面的 Store 只有「自己的／BuyLedger 提供」兩種狀態與儲存、清除的進行中與失敗；輸入中的金鑰留在平台的畫面狀態，儲存時以 `SecretText` 送一次意圖。
  - Android 的自填金鑰存在 Google 的 Block Store (使用者在 2026-12-22 選定)。
- LKAIKit 的 Kotlin 版已發佈到 Maven Central (使用者在 2026-12-23 提供 0.1.0 至 0.1.2 的接入說明，同日主對話對照 Maven Central 的版本清單、release 說明與 `kotlin/README.md`)：
  - 座標 `io.github.leoho0722:lkaikit:0.1.2`，需要 Kotlin 2.5.0 以上、JVM 17、minSdk 31，以 compileSdk 37 建置，和 `02`、`14` 選定的版本相容。以 Ktor 3.6.3 建置，不含 HTTP engine，App 要自己加版本相同的 `io.ktor:ktor-client-okhttp`。
  - `LKAnthropicClient(apiKey, engine)` 的 `stream(request)` 回傳冷的 `Flow`：依序交出 `TextDelta`，最後交出一次 `Finished(completion)`；失敗只丟出 `LKAIException`，種類和 iOS 使用的 `LKAIError` 對應，之後可能新增；取消收集時 HTTP 請求跟著中斷，`CancellationException` 原樣傳遞。
  - 0.1.1 相對 0.1.0 只新增 `LKOpenAIClient` 與 `LKGeminiClient` (同樣實作 `LKAIChatClient`)，既有的公開 API 沒有變。
  - 0.1.2 的公開 API 也沒有變，修正錯誤的內容與分類：服務寫的錯誤文字若含有完整的 API 金鑰會換成 `[REDACTED]` (三家都適用，範圍是 `InvalidRequest` 的 `developerMessage`、`Refused` 的 `detail` 與 `InvalidResponse` 的 `reason`)；OpenAI 有兩種原本歸為可重試的錯誤改成 `InvalidRequest` 與 `QuotaExceeded`；Gemini 的 400 補上服務的說明。App 只用 Anthropic，後兩項目前不影響。
  - 0.1.3 新增以 access token 建立用戶端 (`LKAnthropicClient.withAccessToken(accessToken, engine)`，以 `Authorization: Bearer` 送出)，原本的建構子不變。目前釘選這一版。
  - 三家都以真的 API 測過 JVM、Android host 與 iOS 模擬器；minSdk 31、開啟 R8 的 App 能建置。還沒有在 Android 實機或模擬器上執行過，拒答、安全攔截與多數串流中的錯誤也沒有對真的 API 觸發過；0.1.2 改變的錯誤分類是以模擬的回應測試。
- Block Store (Android Developers「Block Store」)：最多 16 筆，鍵和內容合計的上限以 API 參考為準是 1,024 bytes (`MAX_SIZE`；指南寫每筆 4 KB)，資料存在本機；`setShouldBackupToCloud(true)` 時定期備份到雲端，`isEndToEndEncryptionAvailable()` 為 true (Android 9 以上且有螢幕鎖) 時雲端備份是端對端加密；以未設定或 false 呼叫 `storeBytes` 時，之前的雲端副本在下次同步時刪除；只在設定新裝置的還原流程帶過去，不在兩台使用中的裝置之間同步；需要 Google Play services。
- Firebase App Check 的 Android 版 (2026-12-24 查官方文件與 `firebase-android-sdk` main 分支的原始碼)：
  - 不用 `google-services` 外掛也能以 `FirebaseOptions` 初始化；Play Integrity 另外需要專案編號，沒有時取 token 會失敗。沒有設定檔時，Firebase 的自動初始化只寫一行 log，不會讓 App 當掉。
  - Play Integrity 只認得由 Google Play 發佈的 App。使用前要在 Play Console 把 App 連結到 Firebase 專案的 Google Cloud 專案，並在 Firebase 登記 Play App Signing 憑證的 SHA-256。預設只要求 `PLAY_RECOGNIZED`；只在 Google Play 發佈的 App，官方建議把 `LICENSED` 也設為必要。
  - debug provider 第一次執行時產生一組 debug token 並寫進 log，要登記到 Firebase 主控台才有效，不可提交或隨正式版出貨。
  - 背景自動更新 token 可以關閉。Firebase 回 400 或 404 (通常是登記錯誤) 時，SDK 在同一次執行中一天內不再嘗試。
  - App Check 會收集 Firebase user agent，使用 Play Integrity 時另收集 integrity token；Play 的資料安全表單要對應填寫。
- Firebase 收集紀錄的 SDK (2026-12-27 查 `firebase-android-sdk` 的原始碼、Google Maven 與官方文件)：
  - Crashlytics、工作階段與 Performance 只跟著**預設的** `FirebaseApp` 啟動，具名的不會啟動它們。Crashlytics 啟動時就裝上當機處理器。
  - Crashlytics 的建置外掛要有 `google-services` 產生的 App ID 才能上傳 mapping；同一套工具也能從指令列執行。缺少 `mapping_file_id` 字串資源時，Crashlytics 初始化就丟出例外。
  - 開啟 Crashlytics 時會把等待中的報告一起送出；要不要送出每次執行只能決定一次。SDK 自己保存的開關優先於 manifest。
  - 手動初始化時，Performance 沒有 App 啟動時間。網路請求的時間要靠建置外掛改寫程式碼，它只讀去掉 query 的網址、方法、大小、狀態碼、內容類型與時間。
  - Analytics 的部分元件沒有公開原始碼，可能在 `FirebaseApp` 建立之前就開始，所以 manifest 的預設值是主要的保證。
- Tink (Google 的加密函式庫) 支援後端契約的 HPKE 演算法；不加前綴時，密文是「封裝金鑰接密文」，和契約的 `sealedKey` 相同 (2026-12-24 查原始碼，由 `sealed-key.json` 的測試確認)。

## Goals / Non-Goals

**Goals:**

- Android 提供 iOS 3.0.0 的全部畫面與流程 (含 AI 摘要、模型選單與自填金鑰)，邏輯全部來自共用 Store 與共用規則。
- 安裝檔不含供應商的金鑰；匯率與 AI 摘要的憑證和 iOS 一樣經 BuyLedger 後端取得。
- 使用者同意之後，收集和 iOS 相同種類的使用統計、當機與效能紀錄；同意之前不收集。
- `14` 的每個暫時綁定換成真的，`platform/unavailable/` 在收尾時是空的；`14` 的綁定檢查一直通過。
- 現行規格中由 iOS 畫面層承擔的需求逐份盤點，Android 要實作的都有對應的 delta 與測試。
- Android 畫面符合與 iOS 相同的 LeoKit 條件 (只用 tokens；LeoKit 沒有的元件留在 App 設計系統，寫死的顏色與圖表尺寸各集中在一個檔案)。

**Non-Goals:**

- 不做平板與折疊機的雙欄版面 (大螢幕上限制內容寬度，不跑版即可；雙欄留待之後)。
- 不從 iOS 匯入資料、不做 App 內備份、還原、匯出或同步，也不提供說明系統自動備份的畫面 (使用者決定 (2026-12-27)，3.0.0 之後再談)；不提供資料遷移狀態頁 (Android 沒有舊資料)。
- 不加自訂的統計事件、使用者識別、自訂的效能紀錄或非致命錯誤；不使用廣告識別碼。
- 共用模組的修改只限以下各項，在 iOS 與 Android 都驗證；其他發現共用 Store 需要改的情況另開 change：
  - 行事曆提醒：建立與移除的請求帶開團識別碼，提醒由開團表單與詳情的 Store 直接要求，結果由開團清單的 Store 顯示；關閉提醒而事件沒有移除時也要告知 (見「行事曆提醒的要求與結果」與「行事曆事件的歸屬驗證」)。
  - 熱度圖的朗讀：近 8 週沒有訂單時說明沒有訂單，不再念「最高單日 1 單」。
  - 訂單編輯：儲存進行中保存的草稿還原後不會再新增一筆，暫存照片由 Store 刪除 (見「訂單編輯草稿的保存」與「暫存照片的刪除」)。
  - 供 Android 使用的介面：收集紀錄的開關 (`13` 的 `TelemetryCollector` 加進 `AndroidPlatformBindings`)、五個狀態型別供預覽與測試使用的公開建構子、語言偏好的鍵名常數 (見「Store 與輸出的歸屬」與「App 語言與偏好設定」)。
  - 畫面需要而 iOS 在 `*ViewState.swift` 算出來的值，先搬進共用狀態再由兩個平台讀取，不在 `:app` 重算。
- 不修改後端的程式與契約，只把 Android 的 App ID 加進兩個環境的設定；不提供匯率的自填金鑰。
- 不做 Wear OS、小工具或 App Shortcuts。

## Decisions

### 使用者決定的事

| 決定 | 結果 | 理由或建議 |
| --- | --- | --- |
| 導覽函式庫 | Navigation 3 (使用者在 2026-12-22 選定) | 返回堆疊由 App 持有，與 `12` 的「平台的 Coordinator 持有導覽」一致，共用 Store 只輸出目的地 |
| AI 摘要 | 提供 (使用者在 2026-12-22 選定)，以 LKAIKit 的 Android 版實作 | 使用者把 LKAIKit Android 版的開發派給 LKAIKit 的 agent，要求行為與 Swift 版一致、發佈到 Maven Central |
| 截圖測試工具 | 先採用 Compose Preview Screenshot Testing (使用者在 2026-12-22 選定)，開工時試錄確認 | Google 官方工具，在 JVM 上以 Layoutlib 繪製 Compose Preview，CI 不需模擬器，可比對淺色與深色；官方文件目前標示為實驗性，試錄不過時的處理見「截圖工具的選擇條件與試錄」 |
| API Key 的來源 | 由 BuyLedger 後端提供 (使用者在 2026-12-24 決定)，以 Firebase App Check 與 Play Integrity 驗證 App；保留自填的 AI 摘要金鑰 | 內建金鑰只要拿到安裝檔就能取出；做法見「Android 經同一個後端取得匯率、模型選單與 AI 摘要的憑證」 |
| 使用統計、當機與效能紀錄 | Android 也收集，範圍和 iOS 相同，先在首次使用頁取得同意，設定頁可以關閉 (使用者在 2026-12-27 決定) | 沒有當機紀錄就不知道使用者遇到的問題；做法見「使用統計、當機與效能紀錄」 |
| 備份、還原與匯出 | 3.0.0 不提供任何畫面；系統的自動備份保留，App 內不提 (使用者在 2026-12-27 決定) | 這些畫面只有 Android 有，兩個平台的功能要相同 |
| 設定檔毀損 | 恢復成預設值並說明，App 鎖定跟著關閉 (使用者在 2026-12-27 決定) | 做法見「App 語言與偏好設定」 |

- 決策來源：選項與建議由主對話整理，選定由使用者決定。

### 截圖工具的選擇條件與試錄

- 採用 Compose Preview Screenshot Testing，試錄要同時符合兩項條件：本機錄製與 CI (ubuntu) 比對的結果相同，或寫明容差；能正確繪製正體中文 (不出現缺字方框)。現行 `ci-guardrails` 因環境差異把 iOS snapshot 排除在 CI 外，Android 的比對進 CI 的前提就是這兩項。
- 開工閘門先試錄一張含正體中文的畫面 (淺色、深色)，本機與 CI 各比一次。兩項都符合就採用，不再詢問；任一項不符合時，改以 Roborazzi 做同樣的試錄，兩份結果交給使用者決定，再以 `/spectra-ingest` 更新本 design。
- 設定方式採用獨立的 `com.android.compose.screenshot` 外掛，版本寫進 `apps/android/gradle/app.versions.toml`。較新的 AGP test suites 要 AGP 9.5 以上，超過目前 Kotlin 支援的範圍，升級時再改用。試錄的結果見 `decisions.md`「截圖工具的試錄」。
- 寫法：`screenshotTest` source set 的函式標 `@PreviewTest`，直接呼叫畫面檔裡 `internal` 的 Preview，同一份畫面資料不寫兩次；Preview 只用 `14` 分出的 `XxxScreen` (吃狀態與送意圖的函式) 與固定值，不讀 Store、時間與語系的系統值。`ScreenshotCoverageTest` 確認每個畫面的 Preview 都有截圖，只有對話框的 Preview 除外，截圖工具畫不出它們。參考圖隨 PR 提交。以外掛設定時，錄製是 `updateDebugScreenshotTest`，比對是 `validateDebugScreenshotTest`。
- 這個工具只比對靜態畫面；真實流程另以模擬器的 UI automation 截圖留紀錄 (每組的固定步驟)，兩者不互相取代。不以 `expect`／`actual` 做雙平台共用的截圖：iOS 畫面是 SwiftUI，截圖由 XCUITest 與既有的 snapshot 測試負責，共用程式碼沒有呼叫者。
- 決策來源：先採用 Compose Preview Screenshot Testing 是使用者決定 (2026-12-22)；兩項條件依架構審查建議；試錄不過時改試 Roborazzi 由主對話代選。

### Coordinator、導覽與啟動階段

- `AppCoordinator` 持有目前的分頁、每個分頁的返回堆疊、四個根畫面的 Store 與寫入失敗的通知，由 `AppCoordinatorViewModel` 保存到 Activity 結束。分頁依序是總覽、訂單、開團、分析、更多，用 `LKTabBar`；訂單分頁的徽章是總覽的進行中訂單數，和 iOS 相同。
- 每個分頁一個 `<Feature>Coordinator` (名稱與 iOS 相同)，把共用 Store 輸出的 `Destination` 轉成返回堆疊的操作。清單點選一列時，`OrdersRoute` 直接呼叫 `openDetail(orderId)`，和其他來源開啟詳情用同一個函式；沒有任何 Store 送出「開啟訂單詳情」的輸出，iOS 也是這樣。
- 每一層以 `ScreenPresentation` 決定顯示方式，每一種都有自己的 Store：

| 顯示方式 | 用在 | 分頁列 | 寫入失敗的通知要不要等它關閉 |
| --- | --- | --- | --- |
| `Screen` | 詳情、設定、主檔與工具 | 顯示 | 不用 |
| `Form` | 訂單編輯、訂單合併、開團編輯 | 隱藏，佔滿視窗 | 要 |
| `Sheet` | AI 摘要 | 顯示在下層 | 要 |
| `Dialog` | 有自己 Store 的對話框 (目前沒有) | 顯示在下層 | 要 |

- 長表單用 `Form` 而不是 sheet：sheet 的下滑關閉會和表單的捲動、鍵盤互相干擾；也不用 `Screen`：通知不會等它，編輯途中還能切換分頁。
- 開啟與關閉的規則：
  - 訂單與開團分頁的清單之上最多一個詳情，再上面最多一個表單或 sheet；已經開著同一個目的地時不疊第二份。
  - 表單或 sheet 開著時，開啟詳情或另一個表單的要求不做事，避免收掉輸入中的內容。iOS 會換掉底下的詳情，這裡和 iOS 不同。
  - 關閉一律以 `BackStackEntry.id` 移除指定的那一層，不用「移除最上層」：關閉的動畫期間再按返回，或舊畫面晚到的關閉要求，都不會多關一層。
  - 篩選條件改變時，詳情的訂單不在新的結果裡就收起詳情；清單還在讀取時等讀完再判斷，因為讀取中的清單是空的。
- **導覽案例表** `shared/fixtures/platform/navigation-cases.json`：起始的分頁與堆疊、事件、預期的分頁與堆疊，涵蓋 `Destination` 的每一種與上面的規則。它是人工維護的，不是由 iOS 錄製：iOS 的導覽由 SwiftUI 的路徑與呈現佇列表示，沒有可以直接寫成這種格式的狀態。Android 的 JVM 測試逐列執行；iOS 之後可以用同一份檔案驗證。只有 iOS 適用的規則 (資料遷移狀態頁) 在表中註明。
- 啟動階段依行程層級的 `AppSessionStore`：準備中 → 資料庫失敗 → 設定恢復預設的說明 → 首次使用頁 → 一般介面。設定恢復預設的說明由 Android 依自己的紀錄插入，不是共用 Store 的階段；首次使用頁由 `AppSessionState.needsTelemetryConsent` 決定 (`13`)。先說明再詢問：兩者只有還沒選擇過、設定又剛好毀損時才會連著出現，已經發生的事先說。這兩頁和鎖定畫面一樣蓋在一般介面上，不移除它：鎖定時先顯示鎖定畫面，這時一般介面已經組成，系統也可能已經還原填到一半的表單。說明可能到下次開啟才出現，使用者那時可能已經再開啟 App 鎖定，所以依目前的狀態決定要不要提到鎖定。`AndroidLaunchPreparer` 固定回報 `LegacyDataState.ABSENT`，不出現匯入、切換與退役的階段，設定頁沒有資料遷移入口。
- 一般啟動停在總覽；只有系統結束行程之後返回，才還原分頁與返回堆疊。詳情以 key 的參數重建 Store；尚未送出的表單輸入不保存，例外是訂單編輯 (見「訂單編輯草稿的保存」)。保存的內容讀不懂時從第一個畫面開始，只記錄例外的類別。
- **鎖定**：不是啟動階段，由 `AppSessionState.showsLockScreen` 決定。
  - 鎖定時不組成 `NavDisplay`，只顯示 `AppLockScreen`；`rememberDecoratedNavEntries` 照常執行，所以每一層的 Store、輸入中的內容與捲動位置都保留。sheet 與對話框有自己的視窗，畫在 Activity 內容裡的鎖定畫面蓋不住它們，不組成才不會露出內容。
  - 根畫面以 `collectAsState()` 讀取鎖定狀態，在背景時也更新：回到前景的第一格就是鎖定畫面。
  - 解鎖後回到原本的畫面；鎖定期間不顯示寫入失敗的通知。
- **最近使用畫面**：App 鎖開啟時，系統保留的縮圖不顯示帳本內容；直接從已解鎖的 App 打開時看到的是還在執行的 App，和 iOS 相同。以 `setRecentsScreenshotEnabled(false)` 隱藏，仍可以截圖。
- **寫入失敗的通知**沿用 `14` 的根畫面對話框，寫入畫面都不自己顯示它。所有分頁的表單、sheet、對話框，以及不在返回堆疊上而有登記的確認框、選單與 sheet 都關閉之後，再等 1 秒才出現 (和 iOS 相同)；期間接連發生的失敗合併成一則。
- 已知限制：App 在背景時因為設定改變 (旋轉、深色模式、語言、字體大小) 而重建 Activity 又上鎖，解鎖後 `OnScreenAppeared` 會少送一次。影響是匯率、報價與設定這一次不重新讀取，和沒有開啟 App 鎖定時相同，離開再進入就恢復；`LKTabBar` 的徽章 TalkBack 讀不到，要在 LeoKit 修正。
- 決策來源：Coordinator 的職責沿用 `12`，名稱與 iOS 一致是使用者決定 (2026-12-22)；草稿的例外是使用者決定；其餘見 `decisions.md`。

### Store 與輸出的歸屬

- 19 個共用 Store 的持有者與畫面如下。路徑省略 `ui/`；「導覽元素」是由 `StoreViewModel` 持有，離開返回堆疊時關閉一次。

| Store | 持有者 | 畫面 |
| --- | --- | --- |
| `AppSessionStore` | `AppDependencies`，整個行程一份 | `app/`、`launch/` |
| `DashboardStore` | `AppCoordinator` 常駐 | `dashboard/` |
| `OrderListStore` | `AppCoordinator` 常駐 | `orders/list/` |
| `CampaignListStore` | `AppCoordinator` 常駐 | `campaigns/` |
| `InsightsStore` | `AppCoordinator` 常駐 | `insights/` |
| `SettingsStore` | 導覽元素 | `settings/` |
| `CustomersStore` | 導覽元素 | `customers/` |
| `LookupManagementStore` (商品類別、對帳狀態)、`PaymentMethodManagementStore`、`OrderSourceManagementStore`、`FeeItemManagementStore` | 導覽元素 | `lookups/` |
| `CampaignDetailStore`、`CampaignEditFormStore` | 導覽元素 | `campaigns/` |
| `OrderDetailStore` | 導覽元素 | `orders/detail/` |
| `OrderEditStore` | 導覽元素，另外保存草稿 | `orders/edit/` |
| `OrderMergeStore` | 導覽元素 | `orders/merge/` |
| `FXStore`、`QuoteStore` | 導覽元素 | `fx/`、`quote/` |
| `AISummaryStore` | 導覽元素 (sheet) | `aisummary/` |

- **四個根畫面的 Store 常駐**：資料可以使用時建立一次，不能再使用時每個分頁先回到第一個畫面再關閉。不能等畫面第一次顯示才建立：訂單分頁的徽章、自動收單、從客戶或分析帶篩選到訂單，以及提醒的結果，都要在使用者還沒開過該分頁時運作。這是 `14`「每個畫面的 Store 屬於它的導覽元素」的例外。
  - 根畫面的輸出由根畫面在 App 位於前景時收取，不寫在各自的畫面裡：畫面被詳情蓋住時也要處理。
  - Activity 結束時，根畫面的 Store 等每一層都關閉並處理完輸出之後才關閉。顯示中的那一層由 Compose 持有，清除的時間比 `AppCoordinatorViewModel` 晚，所以關閉排到主執行緒的下一輪。
  - 切換分頁時，先告知離開的分頁它不在畫面上，再告知進入的分頁；離開期間只收下新的內容，回來時計算一次 (`shared-presentation-store`「A resident tab does not recalculate while it is off screen」)。
  - 建立四個 Store 之後，先對不在畫面上的分頁送 `TabVisibilityChanged(false)`：Store 在收到之前當作自己在畫面上，不送的話每次訂單變更四個分頁都會重算。
  - `OrderListState.isFilterResultPending` 為 true 時，不因為詳情的訂單不在清單裡就關閉詳情：清單還沒依新的篩選整理好，這時的內容是上一次的結果 (`shared-presentation-store`「The orders of a customer are opened after a change」)。
- **輸出**：畫面離開時由 `StoreViewModel` 取走的輸出，和畫面收到的輸出走同一個處理函式。Coordinator 只處理導覽：暫存照片由 `OrderEditStore` 刪除，提醒由開團的 Store 直接要求，沒有和導覽無關的輸出要由平台處理。
- **畫面的分層**：`XxxRoute` 取得 Store、收集狀態與輸出，`XxxScreen(state, send)` 只吃狀態。`ui/` 內只有根畫面 `BuyLedgerApp` 與 `AppScreen` 讀 `AppDependencies` (由掃描測試檢查)，Route 只收它用到的物件；沒有這條規則時，每個畫面都拿得到整個 App 的物件，看不出它真正需要什麼。
- 預覽與截圖要建立狀態，所以 `OrderListState`、`OrderListRow`、`OrderListFilterSheet`、`OrderListCategoryPicker`、`OrderMergeState` 有公開的建構子 (和 `OrderEditState` 相同的做法)，Swift 介面摘要會多出它們。
- 沒有對應畫面的 iOS 功能：資料遷移狀態頁與舊資料的阻擋頁 (Android 沒有舊資料)、訂單的類別選擇器 (iOS 只有 iPad 的雙欄用到，手機在篩選 sheet 內選類別)。
- 決策來源：見 `decisions.md`。

### 表單的關閉、確認框與輸入

- **先問 Store 再關閉**：返回鍵、返回手勢、sheet 的下滑與點擊外側，都以 `OnDismissRequest` 把取消的意圖交給 Store，由 Store 的輸出或狀態關閉。沒有修改時直接關閉；有未儲存的內容時先問「捨棄修改」或「繼續編輯」；儲存中不關閉。
  - sheet 有未套用或未儲存的內容時，下滑與點擊外側不做事，sheet 留在原位，要用關閉鈕或返回鍵才會問：收到一半再彈出確認框，使用者分不清 sheet 是不是已經關了。
  - 適用於訂單編輯、訂單合併、開團編輯、四種主檔表單與訂單的篩選 sheet。
  - `Form` 沒有接 `OnDismissRequest` 時不關閉，偵錯版記錄它的型別：忘記接的表單會被發現，而不是靜靜地丟掉輸入。一般畫面、sheet 與對話框沒有接時照常移除。
  - 多選訂單時按返回，先離開多選。
- **確認框、通知、篩選 sheet、選擇器與主檔表單不是返回堆疊的一層**：它們由所在畫面的 Store 狀態決定，沒有自己的 Store。由 `ui/designsystem/` 的元件顯示，並以 `TrackPresentation` 登記到 `ui/overlay/` 的 `PresentationTracker`，寫入失敗的通知才會等它們關閉；選單由 `BLMenu` 自動登記。
  - 清單與詳情各放一份確認框與通知，讀同一個常駐的清單 Store，詳情開著時也看得到。
  - 刪除一律先確認；確認後寫入失敗時列還在，關閉通知後可以再刪一次。
- **只有手勢才能做的功能都有可見的入口**：LeoKit 沒有滑動元件，Android 不做滑動刪除，用看得見的刪除鈕或列尾的選單；長按選單的項目在詳情裡也有。
- **新增選項** (類別、訂單來源、對帳狀態、付款方式)：直接接 Store 的 `addOption`。失敗時留在原地並保留輸入，成功後選取它並關閉選擇器，和 `13` 之後的 iOS 相同。名稱主檔用對話框、付款方式用 sheet，iOS 則都推入一頁。
- **輸入欄** (`BLTextField`、`BLNumberField`、`BLSearchField`)：LeoKit 0.3.0 的輸入欄沒有鍵盤種類、焦點與密文，由 App 設計系統提供。
  - 鍵盤的「完成」、捲動與返回都收起鍵盤，並清除焦點；自填金鑰欄的「完成」另外等於按儲存，和 iOS 相同。鍵盤被使用者收起後，旋轉不會自動打開。
  - 數字欄取得焦點時顯示空白，離開時沒有輸入就還原，也不送出意圖；只把讀得懂的數字送給 Store。
  - 文字欄取得焦點時游標在最後，注音組字不中斷；新訂單聚焦客戶名稱。
  - 只有客戶名稱宣告自動填入的類型，其他欄位停用自動填入。
- `OnScreenAppeared` 送出 `ScreenAppeared`，旋轉與切換語言不重送：iOS 轉向不會重新觸發，重送會讓匯率每轉一次就重讀一次。
- 決策來源：見 `decisions.md`。

### 平台綁定：換掉 `14` 的暫時實作

- 介面都是 `10` 至 `13` 與 `03-ios-backend-credentials` 在 `:capabilities` 定義的，偏好設定、匯率與幣別清單的規則不在 Android 重寫，以共用案例表驗證。
- `PreferenceStorage` 的做法見「App 語言與偏好設定」。
- `AppEnvironmentEvents`：在 `14` 的 `DeviceEnvironmentEvents` 加上 App 回到前景 (`ProcessLifecycleOwner`)，以及收到 `ACTION_TIME_CHANGED`、`ACTION_DATE_CHANGED` 廣播時，各回報一次環境變化。時區改變已由 `14` 的 `DeviceTimeZone` 處理，不再另外登記 `ACTION_TIMEZONE_CHANGED`：兩個 receiver 沒有固定的先後，事件可能在時區更新之前送出。`LedgerCalendarSource` 沿用 `14`。
- `BiometricAuthenticator`：AndroidX Biometric 的 `BiometricPrompt` (`BIOMETRIC_STRONG` 或裝置憑證)，經 `14` 定案的 Activity 橋接呼叫。
  - `isAvailable()` 包含只用裝置憑證的情況，和 iOS 的語意相同。
  - `biometryKind()`：裝置有指紋硬體時是 `FINGERPRINT`，只有臉部硬體時是 `FACE`，都沒有或無法判斷時是 `UNAVAILABLE`。畫面以 Android 的字串與圖示顯示指紋、臉部或中性的文字，不出現 Touch ID 或 Face ID 的名稱 (`app-lock` 的 delta)。
  - `authenticate(purpose)`：提示文字由 Android 依 `UNLOCK_APP` 或 `ENABLE_APP_LOCK` 決定；使用者或系統取消時回傳 `CANCELLED`，其他錯誤回傳 `FAILURE`。
- `SystemSettingsOpener`：開啟本 App 的系統設定頁。
- 照片的挑選與正規化：系統的 Photo Picker (`PickVisualMedia`，不需要媒體權限)，以 `rememberLauncherForActivityResult` 接結果，行程終止後也接得回來。
  - 多選的上限是剩餘的張數，只剩 1 張時改用單選；已存的照片還沒讀到時不能新增。
  - 以 `ImageDecoder` 解碼並套用方向，依 `PhotoNormalizationSpec` 的數值縮放與壓縮 (數值不在 Android 重寫)，寫到 `.staging/` 後把路徑送進 Store (`12` 的路徑式介面)；位元組不要求與 iOS 相同。
  - 匯入完成時表單已經關閉的話，由平台刪除自己剛寫的檔案。
- 照片載入 (`platform/` 的 `OrderPhotoLoader`，名稱與 iOS 相同)：已存的照片從照片目錄以雜湊為檔名讀取，並核對內容的 SHA-256；暫存照片以路徑讀取。檔案不在、雜湊不符或不能解碼時回傳沒有內容，畫面顯示佔位圖，不分原因。解碼在背景執行緒，並依顯示尺寸縮小，不放大原圖。
- `ExchangeRateProvider`、`CurrencyCatalogProvider`、`BackendAIService`：新的共用模組 `:network` (Ktor，只有 Android target，iOS 繼續用 Swift 的 Service)，依賴 `:capabilities` (介面) 與 `:data` (幣別表)，不依賴 `:presentation`，由 `:bridge` 的 androidMain 依賴並註冊它的能力；`02` 的模組分層表已列出 `:network` (第 3 層，只有 Android)，允許依賴第 0 至 2 層，`checkModuleLayers` 不必修改；模組要加進 `shared/settings.gradle.kts`。由 `:app` 組裝會多出第二個組裝根，所以 `:app` 只交出三樣東西：`AppCheckTokenSource` 的實作、HTTP engine 與後端主機；iOS 的依賴沒有 `:network`。快取、過期、「空結果或失敗不清空快取」與錯誤分類依 `10` 寫在 `shared/CLAUDE.md` 的規則實作，以 `currency-catalog-cases.json`、`exchange-rate-cases.json`、`backend-client-cases.json` 與 `shared/backend-contract/` 的樣本驗證。三份案例表在 `shared/build-logic/` 的 `ParityFixtures.kt` 從 `swiftOnlyFixtures` 移到 `fixturesByModule` 的 `:network` (一份案例表只能由一個共用模組驗證，Swift 的測試照常讀同一份檔案)。失敗時畫面顯示和 iOS 相同的訊息與「尚無可用匯率資料」等空狀態，幣別清單不 hardcode。請求與驗證的做法見「Android 經同一個後端取得匯率、模型選單與 AI 摘要的憑證」。
- `SecureCredentialStorage` 只有一個實作 (Block Store)，保存自填的金鑰。後端發放的憑證只放記憶體，Android 不另外保存：這是 `03-ios-backend-credentials` 對兩個平台的規則，憑證最多 1 小時失效，存下來只多一個可以讀到它的地方。
- 自填的金鑰 (Block Store)：
  - 每筆資料的 key 是 `<package name>.user-credentials.` 加上供應商的 `id`，前綴由建構參數傳入，測試用不同的值；存以 `storeBytes`、讀以 `retrieveBytes`、刪以 `deleteBytes`，結果依 `13` 的結果型別回傳；取消時 `CancellationException` 原樣傳遞。
  - 每次存之前呼叫 `isEndToEndEncryptionAvailable()`：為 true 時設 `setShouldBackupToCloud(true)`；為 false 時不設，金鑰只在設定新裝置的直傳時帶過去，不留未加密的雲端副本。
  - Block Store 不可用 (例如沒有 Google Play services) 時讀取回報「沒有」，存與刪回報不能使用；呼叫前以 `GoogleApiAvailability.isGooglePlayServicesAvailable` 判斷。其他錯誤依錯誤碼對應：`FEATURE_NOT_SUPPORTED` 與 `API_NOT_CONNECTED` 是不能使用，其餘是這次沒有成功。log 只寫動作與錯誤碼。設定畫面依 `13` 的狀態顯示錯誤並保留輸入，不改存到其他地方。
  - Block Store 的呼叫包在一層可替換的介面後面，JVM 測試以假的實作驗證上述分支。
  - 輸入中的金鑰放在那一層的 ViewModel，旋轉與切換語言時還在，不寫入 `SavedStateHandle` 也不用 `rememberSaveable`，不進保存的畫面狀態；儲存時以 `SecretText` 送一次意圖。
  - 不需要修改 `14` 的 `data_extraction_rules.xml`：Block Store 的資料不在 App 的檔案裡。版本在 apply 時依官方文件決定。
- `AISummaryGenerator` (`platform/LKAISummaryGenerator`)，以 LKAIKit 的 Android 版實作：`generate(request, emitter)` 在呼叫端的 coroutine 收集串流，片段交給 `emitter`，錯誤依 `ai-order-summary` 的分類對應成與 iOS 相同的失敗代碼並回傳，以 iOS 使用的同一份 `ai-summary-failure-cases.json` 驗證；呼叫端取消時收集與 HTTP 請求一起中斷，不回報錯誤；`isAvailable()` 回傳 true。
  - 版本目錄釘選 `lkaikit`。App 的 OkHttp engine、`:network` 的 Ktor 和 LKAIKit 帶進來的 `ktor-client-core` 用同一個版本，升級時一起升：Gradle 只會提高 `ktor-client-core`，不會跟著提高 App 寫的 engine。
  - OkHttp engine 由 `:app` 建立一份，`LKAISummaryGenerator` 使用它，也經平台綁定交給 `:bridge` 給 `BackendClient` 用；讀取逾時設 60 秒 (預設 10 秒，模型思考較久時會以 `Transport` 失敗)，整體時限仍由共用的 AI 摘要 Store 控制，後端請求的 15 秒由 `BackendClient` 控制。不開啟轉址，也不加會記錄標頭的 interceptor：兩者都可能讓金鑰或 App Check token 外流 (Anthropic 的 access token 在 `Authorization`、API Key 在 `x-api-key`，OpenAI 在 `Authorization`，Gemini 在 `x-goog-api-key`)。測試以 Ktor 的 `MockEngine` 取代。
  - 失敗對應和 iOS 在 `03-ios-backend-credentials` 之後的對應相同：`InvalidApiKey` 與 `PermissionDenied` 在畫面上都是驗證失敗，但只有前者會讓共用程式碼換新發放的憑證，`QuotaExceeded` 為額度用完，`RateLimited` 為 429，`ServiceUnavailable` 帶它的狀態碼，`InvalidRequest`、`Refused`、`Transport`、`InvalidResponse` 各自對應；`when` 寫 `else` 對應未知錯誤。`CancellationException` 重新丟出，不當成失敗。
  - log 只記 `LKAIException` 的 `message` (每個種類固定的英文)，不把整個例外交給 `Log`：`Transport` 的 `cause` 是 engine 原本的例外，文字可能含端點網址；`InvalidRequest` 的 `developerMessage`、`Refused` 的 `detail` 與 `InvalidResponse` 的 `reason` 可能引用使用者的內容，也不寫進 log。0.1.2 起的金鑰遮蔽不改變這條規則：它只認得完整的金鑰，服務自己打碼或編碼過的片段認不出來。回傳給共用程式碼的失敗只有代碼，不帶這些文字。
  - 依 `AISummaryRequest` 帶的憑證種類建立 client：`access_token` 以 `Authorization: Bearer` 送出，`api_key` 以供應商的 API Key 標頭送出。兩種憑證由 0.1.3 的兩個建立方式分別處理，App 不自己組標頭。
  - 供應商和可選擇的模型都和 iOS 相同，目前只有 Anthropic，所以只用 `LKAnthropicClient`；client 只在一處依供應商建立，其餘程式只面對 `LKAIChatClient`。不在 Android 單獨開放 OpenAI 或 Gemini：spec 要求兩個平台的供應商相同，而且新增供應商代表新的外部服務與送出前揭露的內容，要由使用者決定，並在兩個平台一起做。日後新增時要注意：
    - `shouldStoreResponses` 維持預設的 false，這兩家的服務預設會保存回應。
    - 各家接受的 `effort` 不同，不接受時收到 `InvalidRequest`；三家都實測接受的只有 `LOW`。
    - 生成途中塞滿 context window 時，OpenAI 與 Gemini 回報 `MAX_OUTPUT_TOKENS`，只有 Anthropic 回報 `CONTEXT_WINDOW_EXCEEDED`。
- 收尾時 `platform/unavailable/` 是空的並刪除 (Android 3.0.0 提供每一項能力)。
- 決策來源：介面形狀沿用 `10` 至 `13` 與 `03-ios-backend-credentials`；Block Store 不可用時讀取回報「沒有」與其餘實作細節由主對話代選，新增的項目見 `decisions.md`。

### App 語言與偏好設定

- **偏好設定**：DataStore (Preferences)，檔案的位置是 `AppDirectories` 的一個屬性。`PreferenceStorage` 是同步介面，第一次讀取就要回傳真正的值，所以 `makePlatformBindings` 建立綁定時就讀完 DataStore；之後的寫入同步更新記憶體內的值，並在背景寫入 DataStore；寫不進去時每 30 秒再試一次，直到成功或又有新的更改。
  - 先給預設值、讀到之後再更新的做法不能用：已啟用 App 鎖的冷啟動，第一個狀態會是沒有鎖定，帳本內容會露出來。
  - key、預設值與轉換規則全在 `PreferencesCodec`，Android 不重寫，以 `preferences-cases.json` 驗證。
  - **設定檔毀損**：換成空的內容，讀到的都是預設值，並在開啟一般介面之前說明一次：哪些設定恢復成預設值、App 鎖定已關閉而要到哪裡重新開啟、帳本不受影響。
    - 在同一個目錄先留下一個空的紀錄檔並同步目錄，再換掉內容。順序相反時，中途結束的行程會回到預設值卻沒有說明。紀錄寫不進去時不換掉內容，這次以預設值執行，下次啟動再試。
    - 使用者看過說明之後才刪除紀錄檔；刪不掉時下次再說明一次。帳本打不開時先處理帳本，說明等到帳本可以使用。
    - App 鎖定、移開帳本前的驗證與最近使用畫面的遮蔽都依同一個設定，所以會一起關閉。說明頁不提供直接開啟的捷徑，由使用者到設定頁開啟，那裡會先確認驗證可以使用。
    - 大小是 0 的檔案對 DataStore 是有效的空設定，這種情況分不出毀損，不會說明。
  - **收集紀錄的選擇不在 DataStore，另外存一個檔案** (`TelemetryConsentFile`)：DataStore 在背景寫入，畫面先套用新的值，撤回之後寫不進去的話，下次開啟會再依舊的同意開始收集。
    - 同意要寫進檔案才生效，寫不進去時丟出例外，由 `13` 的共用 Store 再詢問一次。
    - 撤回一定生效：先刪除檔案，再寫入新的內容。空間不足時也刪得掉；新的內容寫不進去時，下次開啟等於還沒選擇，再詢問一次。
    - 設定檔毀損時，選擇因此留著。鍵名與轉換規則仍由 `PreferencesCodec` 決定，共用模組不知道它存在哪裡。
- **App 語言**的唯一來源是系統的個別 App 語言，不存在 DataStore。
  - 鍵名由 `PreferencesCodec` 以公開常數提供，`:app` 不寫字串。
  - 第一次開啟跟隨系統的個別 App 語言，裝置的語言既不是中文也不是英文時用正體中文。iOS 沒有設定時固定用正體中文；Android 的使用者可以在系統設定改語言，App 內固定一種會和系統設定不一致。
  - 綁定讀取語言時回報實際套用的語言，寫入相同的值時不動系統設定：`PreferencesCodec` 每次寫入都帶著全部的鍵，只改預設幣別時不可以順便把語言寫成固定值。
  - 由系統保存，App 不另外保存。
  - 支援的語言清單由 `generateLocaleConfig` 在建置時產生，不另外寫 `res/xml/locales_config.xml`：兩者並存時建置失敗。
  - `preferences-cases.json` 中「沒有任何保存值」的語言欄是 iOS 的規則，Android 的語言另外寫測試。
- **字串**：正體中文與英文都完整；含數量的字串用 `plurals` (iOS 有 12 則英文沒有處理單數，Android 補上，正體中文不變)；兩個以上的變數用位置參數；句子不以多個字串拼接；百分比由程式格式化。Lint 檢查缺少的翻譯，JVM 測試掃描兩份 `strings.xml` 檢查其他規則。
- 決策來源：見 `decisions.md`。

### Android 經同一個後端取得匯率、模型選單與 AI 摘要的憑證

- 使用者決定 (2026-12-24)：App 端的 API Key 由 BuyLedger 後端提供 (`01-backend-service`「API Key 改由後端提供 (使用者決定)」)。安裝檔與 `BuildConfig` 都不含供應商的金鑰。
- 後端請求集中在 `:network` 的 `BackendClient`，規則和 iOS 的同名型別相同 (`backend-client-access`)：
  - 以建置設定的主機組出 HTTPS 網址，App Check token 只放在 `X-Firebase-AppCheck` 標頭；取 token 與每個請求各自最多 15 秒。
  - 收到 401 時換新 token 再送一次，其他失敗不重試；先看狀態碼再讀內容。這裡不含 OkHttp 在共用連線失效時自己做的重送。
  - `ExchangeRateProvider`、`CurrencyCatalogProvider` 與 `BackendAIService` 都經過它，其他程式不組後端網址。
  - 測試以 Ktor 的 `MockEngine` 逐列執行 `backend-client-cases.json`，和 Swift 的用戶端讀同一份。日後改重試或分類的規則時，兩個平台的測試會一起失敗。
- 讀取後端的回應：
  - kotlinx.serialization 預設遇到不認得的欄位就丟錯，所以要設定忽略 (`ignoreUnknownKeys`)。沒有這個設定時，後端多加一個欄位，已安裝的 App 就讀不到匯率。選單內不認得的供應商照樣交出，由共用模組以 `AIModelMenu.provider(id)` 略過。
  - `shared/backend-contract/` 的每個回應樣本都和 `future/` 的同一份各讀一次，結果要相同，和 iOS 的測試一樣。
  - 匯率先以 `shared/backend-contract/README.md` 定義的寫法檢查整段文字，再把原文交給共用程式碼，Android 不自訂規則。
  - 選填的 `source` 原樣放進 `ExchangeRateProvider` 的結果，匯率頁顯示它；沒有時只顯示更新時間。
- `AppCheckTokenSource` 的介面在 `:network`，實作在 `:app` 的 `platform/`，經平台綁定交給 `:bridge`；Firebase 的相依只在 `:app`：
  - App Check 使用自己的 `FirebaseApp` (名稱 `app-check`)，和收集紀錄用的預設 `FirebaseApp` 分開：建立預設的那一個就會啟動當機處理器，沒有同意收集的使用者仍要能取得匯率。
  - release 用 Play Integrity，debug 與 `optimized` 用 debug provider；release 的相依不含 debug provider。
  - 兩個 `FirebaseApp` 都以 `FirebaseOptions` 手動初始化 (專案 ID、專案編號、App ID、API key)，不用 `google-services` 外掛與它的設定檔：識別碼不會進公開 repo，CI 也不必另外放設定檔。
  - 第一次需要 token 時才初始化，`Application.onCreate` 不碰 Firebase；關閉背景自動更新。沒有使用需要後端的功能，也沒有同意收集時，App 不會向 Firebase 送請求。
  - 取消或逾時時立刻返回。`IOException`、Play Integrity 的網路錯誤與逾時歸為傳輸失敗，其他失敗歸為 App 驗證失敗；Play Integrity 的錯誤代碼在 apply 時依官方文件確認。
- 發放的憑證以 HPKE 封裝，用 Tink 解開：每次取得憑證都產生新的 X25519 金鑰對，私鑰只留在記憶體；演算法與 `info` 依 `01-backend-service` 的契約，和 iOS 用同一份 `sealed-key.json` 驗證。測試先以 Tink 從樣本的私鑰導出公鑰，寫成請求使用的 Base64，和樣本的公鑰相同才算通過：只解開樣本驗不到送出的公鑰是否寫對。解不開時視為回應無法解析。
- 共用的規則不重寫：憑證種類的判讀、到期與換新 (`IssuedAICredentialSource`)、選單的快取 (`AIModelMenuRepository`)、有效的模型 (`AIModelSelection`) 都在共用程式碼，Android 只提供平台能力。
- 通不過驗證的裝置 (不是從 Google Play 安裝，或沒有 Google Play services)：匯率、報價與 AI 摘要顯示驗證失敗；有自填金鑰時 AI 摘要仍可使用；帳本功能不受影響。
- JVM、instrumented 與 Compose UI 測試都綁記憶體內的替身，不連後端、不初始化 Firebase；連測試環境的實測以 debug build 在模擬器上操作，不進 CI。
- 未採用：
  - 把 `BackendClient` 寫在 commonMain 給兩個平台共用：iOS 已有 Swift 的實作與測試，換掉它就要重新驗證 iOS，而本 change 不改 iOS 連線後端的行為。兩份實作以同一份案例表保持一致。
  - `google-services.json`：放進公開 repo 會公開識別碼，不放則 CI 與乾淨的 clone 無法建置。
- 決策來源：金鑰由後端提供、以 App Check 與 Play Integrity 驗證是使用者決定 (2026-12-24)；App Check 使用具名的 `FirebaseApp` 由主對話代選；共用案例表、忽略不認得的欄位、匯率寫法的唯一定義、選填的來源與公鑰的比對依架構審查的建議 (2026-12-25)，其餘由主對話代選。

### 使用統計、當機與效能紀錄

- 使用者決定 (2026-12-27)：Android 收集和 iOS 相同的種類，先取得同意。詢問、保存與設定頁的開關都是 `13` 的共用 Store，Android 提供畫面與 `TelemetryCollector` 的實作 (`platform/telemetry/`)。
- 只收集 SDK 自動產生的紀錄，不加自訂的事件、使用者識別、效能紀錄或非致命錯誤。帳本打不開時照 `persistence-failure-recovery` 只寫系統 log。
- **同意之前不啟動 SDK**：預設的 `FirebaseApp` 在同意之後才建立，Crashlytics 與 Performance 不會提早裝上處理器或開始計時。manifest 另外把 Analytics、Crashlytics、Performance 與廣告識別碼的收集都預設為關閉：Analytics 可能在 `FirebaseApp` 建立之前就開始，靠的是這個設定。
- **什麼時候開始與停止**：

| 時機 | 使用統計 | 當機 | 執行速度 |
| --- | --- | --- | --- |
| 啟動時已經同意 | 建立第一個 Activity 之前開啟 | 相同；還有舊的報告要刪除時，刪除之後才開啟 | 相同 |
| 使用中才同意 | 刪除同意之前的紀錄之後 | 刪除同意之前的報告之後 | 下次啟動 |
| 關閉 | 立刻，並刪除裝置上的紀錄 | 立刻，並刪除還沒開始傳送的報告 | 立刻 |

  - 刪除最多等 10 秒：SDK 啟動失敗時不會回報。等不到時這次不送出當機紀錄，下次啟動再刪一次。等待期間可以隨時關閉收集，不用等它結束。
  - 執行速度等到下次啟動：建置外掛改寫過的網路請求先排在 SDK 的佇列，立刻開啟會把同意之前的請求一起送出。
  - 啟動時的設定在 `makePlatformBindings` 讀完收集紀錄的選擇之後、於主執行緒執行，啟動途中的當機才記錄得到。
  - SDK 失敗時只寫錯誤的種類，不影響 App 啟動。
- **哪些建置會收集**：release，而且 Firebase 的識別碼齊全。debug、`optimized`、自動測試與沒有設定的建置使用不收集的實作。
- **不用 `google-services` 與 Crashlytics 的外掛**：後者上傳 mapping 時要讀前者產生的 App ID，等於多一個識別碼的來源，沒有設定的 clone 與 CI 也會建置失敗。改由建置設定產生 SDK 需要的兩個字串資源 (App ID 與 mapping 的編號)，出 Play build 之後以 `:app:uploadCrashlyticsMapping` 上傳 mapping。
- **Performance 的建置外掛是「不加會記錄請求的外掛」的唯一例外**：不用它就量不到網路請求的時間。它讀不到標頭與內容，所以金鑰、token 與提示詞都不會進入紀錄；升級 Firebase 時要重新確認。
- **不使用廣告識別碼**：從合併後的 manifest 移除三個相關的權限。`:app:checkReleasePrivacy` 檢查權限、預設關閉的設定，以及會自動建立預設 `FirebaseApp` 的 `FirebaseInitProvider` 仍然移除，CI 與出 Play build 都會執行。
- 雲端備份排除 Crashlytics 的檔案、SDK 保存使用紀錄與傳送佇列的三個資料庫，以及系統的記憶體快照：還沒送出的紀錄不該多一份雲端副本，快照含有帳本的內容。
- 和 iOS 的差異，以及仍然存在的風險，記在 `decisions.md`。
- 未採用：
  - App Check 與收集紀錄共用預設的 `FirebaseApp`：取得匯率就會裝上當機處理器。
  - 不建立 `FirebaseApp`、只靠收集的開關：SDK 仍會啟動並在本機留下紀錄。
  - 先收集在本機、同意之後才送出：使用者沒有同意過那段時間。
- 決策來源：要收集、收集的種類與先取得同意是使用者決定 (2026-12-27)；做法由主對話代選，見 `decisions.md`。

### 選單內的每個模型先以 Android 的請求實測

- `backend-ai-service`「The backend provides the menu of selectable AI models」要求新平台的 App 在上架前對選單內的每個模型實測。請求由各平台的 App 組成，iOS 通過不代表 Android 也通過：LKAIKit 的 Android 版是另一份實作，版本也不同。
- 提示與通過條件和 `01-backend-service` 相同：每個模型各用 8 筆範例訂單與 200 個品項的提示執行三次，六次都在 30 秒的上限內完成而且沒有失敗才算通過。
- 以量完即刪的 instrumented 測試在模擬器執行，使用正式的 `LKAISummaryGenerator` 與 OkHttp engine。發放的憑證只放在記憶體，所以測試經正式的 `BackendAIService` 向測試環境取得，App 驗證使用模擬器上已經登記的 debug token；憑證與 token 都不寫進檔案、log 與輸出。
- 費用算在測試環境使用的 Anthropic Key，以目前的三個模型計算最多約 US$3 (計算值：18 次都用滿 16,000 個輸出 token)。這把 Key 的用量限制不夠時，先請使用者提高。
- 有模型沒通過時不出 build，由使用者決定做法：從選單移除 (iOS 也不能再選)、調整 Android 請求的思考程度，或放寬 30 秒的上限 (兩個平台一起改)。
- 決策來源：每個平台都要實測依架構審查的建議 (2026-12-25)，做法由主對話代選。

### 建置設定：後端主機與 Firebase 識別碼

- 六個 Gradle 屬性放在開發機的 `~/.gradle/gradle.properties`，建置時寫進 `BuildConfig`：

| 屬性 | 內容 |
| --- | --- |
| `buyledger.backend.testHost` | 測試環境的主機名稱，debug 使用；`optimized` 加上 `-PoptimizedUsesBackend=true` 時才使用 |
| `buyledger.backend.productionHost` | 正式環境的主機名稱，release 使用；和 iOS 3.0.0 相同，由使用者在 `13` 決定 |
| `buyledger.firebase.projectId` | Firebase 專案 ID |
| `buyledger.firebase.projectNumber` | Firebase 專案編號，Play Integrity 需要 |
| `buyledger.firebase.appId` | Android App 的 App ID；App Check、收集紀錄與上傳 mapping 都用它 |
| `buyledger.firebase.apiKey` | Firebase 的 API key，只用來識別專案 |

- 這些值不是機密 (從安裝檔就能取出)，但依 `02-backend-deployment` 不寫進公開 repo；建置輸出與錯誤只寫屬性名稱，不印出值。
- 沒有設定時 debug、release 與 CI 的建置都成功；執行時需要後端的功能顯示失敗狀態，不送出請求。
- 出 Play build 的指令帶 `-PrequireBackendSettings=true`：缺少 release 需要的任一設定，或主機名稱含有不允許的字元時，建置失敗並指出名稱。沒有這道檢查時，正式版可能以空的設定出貨而沒有人察覺。
- 上傳前以 `:app:checkPlayBundle` 解開 AAB，確認檔案內沒有 `sk-ant-` 開頭的文字；找到時失敗並只指出檔案。它也會先執行 `:app:checkReleasePrivacy`。
- 出 Play build 之後以 `:app:uploadCrashlyticsMapping` 上傳同一次建置的 mapping，缺少 App ID 時失敗。Crashlytics 以版號辨識 mapping，之後改過程式就要把 `versionCode` 加 1 重新建置，不可以只上傳 mapping。
- 決策來源：主對話代選。

### 行事曆提醒的要求與結果

- 開團表單在存檔成功的同一個不會被取消的寫入內直接要求 `CampaignReminderQueue`；詳情刪除開團後事件沒有移除時，也直接交給它。不經過 Coordinator，也不需要開團清單在畫面上：表單在存檔途中關閉時，提醒不會漏掉。
- 結果先留在佇列，由開團清單的 Store 收取，以原本的 `notice` 顯示一次。
  - 結果以 `windowId` 送回要求的視窗。iOS 每個視窗一個值，Android 只有一個視窗，固定用一個值，三個 `makeCampaign…Store` 的簽名不變。
  - 要求的視窗已經關閉時，由其他視窗的清單顯示；都沒有時留給下一個清單，並寫一筆紀錄。
  - 詳情在刪除完成之前關閉時，沿用「離開的畫面有一項操作沒有完成」的通知，不另外交給清單，避免同一件事通知兩次。
- 提醒建立、更新或移除全部做完時，由同一個佇列送回 `CampaignReminderChange`，清單的 Store 以 `reminderFeedback` (序號與種類) 保存，平台顯示約 4 秒後送 `ReminderFeedbackShown(序號)` 清掉。
  - 和 `notice` 分開：`CampaignNotice` 的每一種都以視窗告知，兩者不互相取代。存檔沒有改到提醒、任何一步失敗，以及刪除開團都不提示；事件原本就不在時，關閉提醒仍算移除成功。
  - 表單、確認框或通知顯示期間，平台先不顯示，關閉之後才顯示。iOS 用 `LKToast` 疊在開團分頁底部，Android 用 `LKToastHost` (系統的 Snackbar)，由 `BLScreen` 的 `toast` 放進畫面。
  - 序號避免連續兩次相同的結果只顯示一次，也避免舊的「已經顯示」清掉新的結果。
  - 沒有顯示完的提示之後會再顯示一次，所以清單另外記住它屬於哪個開團：那個開團被刪除，或提醒有更新的結果時，佇列請每個視窗收回，不再說已經加入行事曆。詳情寫入中平台先不顯示，刪除完成之前才不會再出現一次。
- 同一個開團依序處理的規則不變。行程在提醒處理完之前終止時，這次提醒不會補建，也沒有通知。
- iOS 有三處細微差異，正常操作下看不出來：要求的視窗在結果出來之前關閉時，顯示具體的提醒訊息而不是通用訊息；表單在存檔途中關閉時提醒會建立；行事曆權限的詢問可能比表單開始關閉早一點出現。
- 決策來源：見 `decisions.md`。

### 帳本不能使用時的說明

- 兩個平台用同一份標題與說明，只分兩種：這次沒能開啟 (打不開，或完整性檢查沒有做完) 與需要處理 (檢查沒有通過，或內容遺失)。文字見 `decisions.md`「7.4 要給使用者確認的差異」。
- iOS 的 `LaunchConditions.LedgerIntegrity` 加上 `notCompleted`。以共用資料庫為主或新安裝時，顯示和打不開相同的畫面；還沒切換時擋住切換，不自動移開，可以重試，讀得到 SwiftData 的訂單筆數時也可以由使用者確認移開。
  - 使用者已經確認重新開始時，只有檢查通過的資料庫才沿用，沒有做完的移開保留：擋在這裡會沒有出口。
- Android 的帳本有問題時也提供重試，排在移開的上方，和 iOS 相同；重試不會改變檔案。由較新版本寫入時仍只有移開。
- 決策來源：文案由使用者決定，其餘由主對話代選。

### 行事曆事件的歸屬驗證

- 問題：Android 的事件識別碼是行事曆資料表的本機流水號。識別碼存在共用資料庫的提醒表，會隨雲端備份與裝置直傳到新裝置；新裝置上相同編號可能是另一個事件，App 依舊識別碼移除時會刪到不相干的事件並同步回 Google 帳號。iOS 的識別碼是字串，對不到只會查無事件。
- 共用的流程 (`11`)：能力只有「建立」與「移除」兩種寫入，沒有「更新」。改期或改名由 `CampaignReminderReconciler` 依序建立新事件、保存新的識別碼、移除舊事件；事件已經不存在時，移除也算成功。
- 共用的修改：`CalendarReminder` 與 `removeReminder` 帶開團識別碼，由 `CampaignReminderReconciler` 傳入；iOS 的 `SharedCalendarReminderScheduler` 忽略它，行為不變。
- `CalendarReminderScheduler` 的 Android 實作 (`CalendarContract`)：
  - 建立事件時以 `CUSTOM_APP_PACKAGE` 標記本 App，以 `CUSTOM_APP_URI` 存開團的識別碼；一般 App 可以寫入這兩個欄位。
  - 移除前先以識別碼查詢事件，確認它是本 App 為同一個開團建立的；不符或查無時不刪除任何事件，回報成功，共用程式碼照常清除或換掉保存的識別碼。查詢失敗時回報失敗，不刪除。
  - 所以還原到新裝置後改期，會建立新事件並保存新的識別碼，編號相同的另一個事件不變。
  - 行事曆權限在使用者第一次儲存提醒時才要求，經 `14` 定案的 Activity 橋接；還沒授權時 `access()` 回報 `NOT_DETERMINED`。拒絕、沒有可寫入的行事曆與寫入失敗分開回報 (沿用 `campaign-calendar-reminder` 的語意與 `CampaignNotice` 的種類)。
  - 沒有權限時移除提醒 (例如還原到新裝置後關閉提醒或刪除開團)，不在途中要求權限：回報沒有移除，提醒照樣關閉、開團照樣刪除，畫面請使用者自行到行事曆刪除。iOS 相同：沒有完整權限時系統查不到事件，不能當成事件已經不存在。行事曆可能已從帳號同步過來，這句話仍然正確。
  - 提醒是全天事件，在使用者選的時間提示 (預設當天 09:00)。提示的時間在當天 0 時之後，`Reminders.MINUTES` 要寫負數，官方文件沒有說支援，先在模擬器確認；不行時改成在那個時間開始的定時事件，更新 `campaign-calendar-reminder` 並列入和 iOS 不同的地方。
- 未採用：還原後把所有提醒連結標成需要重建 (每次移除前都驗證已涵蓋，另存一個狀態沒有增加保護)。
- 決策來源：依架構審查建議；驗證做法由主對話代選；識別碼加在建立與移除兩個成員，由對齊本文件的子代理依 `11` 的介面選定 (2026-12-25)；其餘見 `decisions.md`。

### 訂單編輯草稿的保存

- 使用者決定 (2026-12-22)：只保存訂單編輯的草稿，其他表單在行程終止時不保存。
- 草稿由共用 Store 提供 (`12`)，Android 不自己組：
  - `OrderEditState.draft` 是目前可以保存的草稿，表單還沒讀好內容，或結束後不需要還原時是 `null`；`encoded()` 轉成帶格式版本的文字，`decodeOrderDraft(text)` 讀回「可以用／版本不支援／讀不懂」。
  - 內容是使用者的輸入、開啟時的內容，以及**編輯前的基底**：編輯時是當時的訂單與照片雜湊 (`basePhotoHashes`)，合併時是兩筆來源訂單，新增時是預先取得的訂單編號。照片只存參照，不存位元組。
  - 沒有「載入中」、開啟的選單與錯誤訊息，所以還原後不會停在進行中的畫面。`progress` 記下保存時是編輯中、正在儲存還是已經存好，只用來判斷下面「儲存進行中或存好後保存的草稿」；格式版本是 2，版本 1 的草稿回報不支援。
- 保存：訂單編輯是返回堆疊的一個 entry，它的 `OrderEditViewModel` 在自己的 `SavedStateHandle` 註冊保存函式，系統保存狀態時才把 `draft` 的文字與還沒匯入的照片位置寫進去；`draft` 是 `null` 時不留下草稿。內容只有文字欄位與照片參照，遠低於保存狀態的上限。
- 還原：重建 entry 時，草稿讀得回來就以 `OrderEditSeed.Restored(draft)` 建立 Store，其餘狀態由 Store 照開啟表單的規則算出。
  - 版本不支援或讀不懂時，以返回堆疊 key 的參數重新開啟表單 (新增、編輯或合併)，並說明一次尚未儲存的內容沒有還原。
  - 主檔讀取失敗時顯示重試，草稿仍留著，行程再次終止也不會遺失。
  - 暫存照片超過一天會被 `cleanUpPhotos()` 清除。還原時不在的由 Store 從草稿移除並回報張數 (`unavailableCount`)，畫面說明一次。
- **訂單在行程終止期間被改過**：草稿帶著編輯前的基底，儲存時和資料庫目前的內容比對，不同時進入衝突畫面，不覆蓋別處的修改 (見「訂單編輯的衝突與失敗」)。只保存輸入而不保存基底時，還原後會以目前的內容當作基底，這項檢查就失效。
- **儲存進行中或存好後保存的草稿**：使用者按下儲存後立刻離開 App，系統可能在寫入完成之前保存草稿，之後寫入成功而行程被終止；也可能寫入已經完成，但 App 鎖定中而表單還沒關閉。直接還原成可以儲存的表單時，新增的訂單會因編號已被使用而換一個新編號，再按一次儲存就多出一筆內容相同的訂單。「已經存好」的草稿不必讀資料庫，還原時直接送出原本儲存成功的輸出並結束表單；由資料庫推斷的話，只把照片換成同一張時看不出已經寫入，表單會少掉那張照片，再儲存就把它從訂單移除。還原「正在儲存」的新增或合併草稿時，先讀該編號的訂單在不在：

| 讀到的結果 | 處理 |
| --- | --- |
| 訂單不存在 | 恢復成可以再次儲存的表單，不自動送出 |
| 新增的訂單已存在 | 視為已經存好，送出 `OrderCreated` 並結束表單，不寫入 |
| 合併後的訂單已存在，兩筆來源都是「已合併」 | 視為已經存好，送出 `OrdersMerged` 並結束表單，不寫入 |
| 合併後的訂單已存在，有來源不是「已合併」 | 顯示來源已變更，只能關閉；再寫一次會多出一筆 |
| 讀取失敗 | 顯示讀取失敗，草稿仍是「正在儲存」，可以重試 |

  - 編輯既有訂單時編號不變，不會多出訂單，但寫入已經完成時，再次儲存會因為內容和基底不同而顯示衝突。所以還原「正在儲存」的編輯草稿時，也先比對資料庫目前的內容：

| 讀到的結果 | 處理 |
| --- | --- |
| 欄位和要儲存的內容相同，照片也已經換成要儲存的那幾張 | 視為已經存好，送出 `OrderUpdated` 並結束表單，不寫入 |
| 和要儲存的內容不同、訂單已經刪除，或還在儲存中而只把照片換成內容相同的另一張 (看不出有沒有寫入) | 照常開啟表單，再次儲存時比對基底 |
| 讀取失敗 | 顯示讀取失敗，草稿仍是「正在儲存」，可以重試 |

  - iOS 不使用還原，行為不變。
  - 表單可能一開啟就是已經存好、沒有內容可以顯示，畫面要能在這時關閉。
- 決策來源：保存範圍是使用者決定；草稿的內容與還原方式沿用 `12`；保存與讀不回來時的做法由對齊本文件的子代理選定 (2026-12-25)；儲存進行中的處理見 `decisions.md`。

### 暫存照片的刪除

- 由 `OrderEditStore` 刪除，和寫入使用同一種不會被取消的 effect；兩個平台的 Coordinator 都不處理。時機是：確認捨棄、衝突時捨棄、移除照片、超過上限、表單結束後才送到的照片、儲存成功後沒有寫進訂單的照片，以及還原時發現已經存好的草稿。
- 只呼叫 `Store.close()` 不刪除：系統收起畫面時也會關閉 Store，之後要用草稿還原，先刪掉照片就回不來。沒有確認捨棄就結束的 Activity 留下的檔案，由啟動清理刪除 (超過一天的暫存檔)。
- 路徑不是直接放在暫存目錄時不刪除任何檔案。刪除失敗只記錄，不告知使用者：使用者不能處理，啟動清理會再刪一次。
- 決策來源：見 `decisions.md`。

### 訂單編輯的衝突與失敗

- 訂單編輯與確認合併共用一個表單，畫面依 `OrderEditState.content.phase` 顯示，規則都在共用 Store，Android 只實作畫面。文字與 iOS 相同：

| 階段 | 畫面 | 使用者的選擇 |
| --- | --- | --- |
| `Conflict(fields)` | 說明訂單已在別處更新而沒有儲存，逐一列出不同的欄位，並列目前的內容與使用者輸入的內容 | 「以最新內容繼續」送出 `ConflictContinueTapped`，保留使用者改過的欄位；「捨棄我的修改」送出 `ConflictDiscardTapped` |
| `Conflict` 且 `fields` 是空的 | 同一個畫面，只有說明與兩個選擇 | 同上 |
| `Deleted`、`Missing` | 說明訂單已經不在 | 只能關閉 |
| `SourcesChanged` | 說明要合併的訂單已經變動 | 只能關閉 |
| `LoadFailed` | 說明讀取失敗 | 重試或關閉 |

- `problem` 是 `SAVE_FAILED` 或 `MERGE_FAILED` 時，表單保留全部輸入並顯示錯誤，可以再次儲存。`PHOTO_UNAVAILABLE` 時說明有照片的檔案不能讀取 (`orders.edit.message.photoUnavailable`)，輸入同樣保留。
- 照片欄位的衝突以縮圖並列，經同一個照片載入程式，讀不到時顯示佔位圖。以最新內容繼續時，已被別處移除的照片由 Store 拿掉並回報張數，畫面說明一次。
- 返回手勢送出 `CancelTapped`，由共用 Store 決定：有未儲存的修改時先確認，儲存中與衝突畫面不關閉 (使用者要在兩個選擇中選一個)，和 iOS 相同。
- 其他畫面的衝突由各自的共用 Store 回報，Android 以和 iOS 相同的文字顯示：開團表單與四種主檔表單在儲存時發現內容已被改過 (可以載入最新內容) 或已刪除、開團的收款更新遇到訂單已變更 (`CampaignNotice.RECEIPT_ORDER_CHANGED_ELSEWHERE`)、訂單清單與詳情更新狀態時訂單已變更。
- 畫面關閉後才失敗的寫入由 `14` 的通知告知，不在這裡處理。
- 決策來源：衝突的規則與文字沿用 `12`；Android 的畫面由對齊本文件的子代理依 iOS 的現況選定 (2026-12-25)。

### 搬移順序、分組與畫面層盤點

- 開工閘門的盤點 (比照 `12` 的 1.2)：逐份讀現行規格，判定「共用 Store 已涵蓋／Android 要實作／不適用」，以 `:bridge` commonMain 的 19 個 `Koin.build<Feature>Store` 列出每個 Store 與它需要的平台能力，對出每個畫面。Android 要實作而規格只寫 iOS 做法的需求，補進本 change 的 delta：先問再關、鍵盤與焦點、字串規則、選取狀態與裝飾圖示、Store 的時區與西曆、App 鎖的名稱、第一次開啟的語言與圖表說明。`13` 加上的首次使用頁與收集的開關由 Android 另外實作畫面。
- iOS 的 UI 測試逐條對到 Android 的測試，逐列結果與不適用的理由寫在 `ui-test-mapping.md` (不適用的是舊資料遷移、iPad 並排、iOS 系統搜尋列與 iOS 測試工具本身)。規則已由共用模組的測試涵蓋時，Android 測試只驗接線：點了有反應、文字與狀態正確、寫入一次。兩邊用同一批種子資料 (`:debug-support`)，Android 以 `androidTestImplementation` 依賴它：App 本身不需要種子，也不會進到任何安裝檔。
- 格式化：iOS 的金額、百分比與日期格式在 Swift 的 FormatStyle。由 Swift 測試以現行 FormatStyle 錄製 `shared/fixtures/platform/formatting-cases.json` (zh-Hant 與 en)，Android 的格式化 (`ui/format/`) 以同一份案例表在 JVM 測試驗證，在 `ParityFixtures.kt` 登記為由 Android App 驗證的案例表 (`androidAppFixtures`)。標準如下 (使用者決定 (2026-12-22))：
  - 金額與百分比：和 iOS 錄製的文字逐字元相同，不接受平台差異。系統的格式化結果不同時，Android 自行指定樣式與符號來對齊。
  - 日期與時間：可以有空白或標點的差異，年月日與時間的順序和內容要相同。判定方式是把兩邊的文字拆成連續的數字與連續的文字，兩串依序完全相同 (例如 `Dec 22` 與 `Dec. 22` 可接受，`12/22` 與 `22/12` 不可)。每個有差異的案例在表中寫明 Android 的文字與理由。
  - 樣式與貨幣符號由 App 指定，不用系統的 `NumberFormat`：系統的結果依 Android 版本而異，做不到逐字元相同。App 語言是英文時用英文格式，其他一律用正體中文，和字串資源的選擇一致。浮點數照 iOS 的 `Decimal(Double)` 轉換，會影響剛好一半時的捨入。
  - 日期一律用 Store 回報的時區與西曆：清單依哪個時區分日，標題就寫哪一天；裝置用佛曆或民國曆時，年份仍是西元。
  - 匯率時間兩種語言都是 `M/d HH:mm` (例如 `4/26 14:05`)。
  - 目前沒有任何標成平台差異的案例。案例表不收只用在 iOS 的格式 (遷移的時間戳、檔案大小) 與字串資源決定的文字 (客戶分級、今天與昨天)。
  - 未採用把格式化搬進 commonMain (會在最後階段改 iOS 的畫面層)。
- 分組：先做共用的部分，再做五組畫面，最後整合。每組改的檔案不重疊，各組可以平行；熱點檔 (導覽、共用元件、字串、格式化、綁定的組裝) 集中在共用的部分先寫完，畫面組需要改時交給整合的人。

| 階段 | 組 | 內容 |
| --- | --- | --- |
| 共用 | 共用 Store | 行事曆提醒、草稿、暫存照片與供 Android 使用的介面，含 iOS 對應的程式與測試 |
| 共用 | 導覽 | Coordinator、返回堆疊、鎖定、根畫面、manifest、導覽案例表 |
| 共用 | 元件與字串 | App 設計系統的元件、色盤、圖示、兩份 `strings.xml` |
| 共用 | 測試工具與圖表 | 種子、替身、畫面操作的工具、圖表、幣別選擇器 |
| 共用 | 格式與掃描 | 格式化、案例表的錄製、視覺值的掃描 |
| 畫面 | 甲 | 更多、設定、客戶名單、匯率、報價 |
| 畫面 | 乙 | 主檔 (類別、付款方式與更正、訂單來源、對帳狀態、費用項目)、AI 摘要的 sheet |
| 畫面 | 丙 | 開團 (清單、詳情、編輯、結算) 與行事曆 |
| 畫面 | 丁 | 訂單清單與詳情、批次更新狀態、總覽、分析 |
| 畫面 | 戊 | 訂單編輯與照片、草稿、衝突、合併 |
| 整合 | | 接線、平台能力與後端、跨畫面的流程、無障礙檢查 |

- 合併期間，還沒有 Route 的 key 先接只有標題的空畫面；全部接完後以搜尋確認沒有剩下。
- 每組完成後以 Compose UI 測試走過主要流程；截圖參考圖 (淺色、深色) 與 UI automation 截圖在整合時一起處理，因為它們要等截圖工具試錄與真的平台能力。
- 決策來源：依架構審查建議；格式化的標準是使用者決定 (2026-12-22)，日期差異的判定方式由主對話代選，其餘見 `decisions.md`。

### 遺失的照片與照片檢視

- 3.0.0 沒有備份、還原與匯出的畫面 (使用者決定 (2026-12-27))，所以從雲端還原後不說明照片為何不在，只以佔位圖顯示；雲端備份的範圍不變 (`14`)。
- 遺失照片的畫面依 `order-photo-attachments` 的佔位圖需求 (`14`)，出現在編輯表單的縮圖、衝突畫面的縮圖、合併的照片選擇與照片檢視，不崩潰、不刪除照片紀錄。每個畫面用同一個圖示。共用 Store 沒有「遺失」的標記，由照片載入程式讀取檔案時判斷。
- 照片檢視推進訂單表單，用關閉鈕或返回離開，關閉後輸入不變 (iOS 現況相同)；支援雙指縮放與點兩下放大，放大時左右拖曳不換頁。讀取的大小是顯示長邊的兩倍，放大後仍清楚。
- 決策來源：拿掉備份、還原與匯出的畫面是使用者決定 (2026-12-27)；其餘見 `decisions.md`。

### 視覺、元件與無障礙守門

- `AndroidVisualTokenScanTest` (JVM) 掃描 `ui/` 下的 Kotlin 原始碼，以下寫法只允許出現在允許清單，每一項附理由，沒有畫面使用的例外也會失敗：
  - 尺寸：`dp`、`sp`、`em` 的換算與 `Dp(...)`、`dimensionResource`。
  - 顏色：`Color(...)`、具名的顏色與 `colorResource`；`Color.Unspecified` 與 `Color.Transparent` 可以用。
  - `androidx.compose.material3` 的元件：只允許在 `ui/designsystem/` 與允許清單內使用，其他畫面一律經 LeoKit 或 App 設計系統 (直接用 Material 元件會繞過 LeoKit)。`ui/designsystem/` 內的尺寸與顏色仍受檢查。
- 整個檔案的例外只有兩個，新增數值時不必逐一登記，也不會散到其他檔案：
  - `ui/designsystem/LedgerPalette.kt` 是唯一可以寫顏色字面值的檔案：LeoKit 沒有分類色、總覽卡片的漸層與熱度圖的深淺。數值和 iOS 相同，依深色模式提供；分類色只用在圖形，不拿來寫文字。
  - `ui/designsystem/chart/ChartDefaults.kt` 是唯一可以寫圖表尺寸的檔案：LeoKit 沒有圖表元件，也沒有對應的尺寸。
  - 另外 `BLIcons.kt` 只例外 `Color.Black`：圖示的路徑要有填色，顯示時一律由呼叫端著色。
- **App 圖示**：以向量重畫 iOS 的圖示，分成前景、背景與單色三層 (adaptive icon)，圖案在 66 dp 的安全範圍內；單色層給 Android 13 以上的主題圖示使用。
- **圖示**：LeoKit 的圖示不夠用，其餘以手寫的 `ImageVector` 集中在 `BLIcons.kt`，路徑取自 Material Symbols (Rounded、weight 400、24 dp，和 LeoKit 的規定相同)，檔案開頭註明來源與 Apache License 2.0。不用 `material-icons-extended`：它包含上千個用不到的圖示，樣式也和 LeoKit 不同。
- **圖表** (`ui/designsystem/chart/`)：長條圖、甜甜圈、折線與熱度圖以 Compose `Canvas` 繪製。
  - 每張圖有一段摘要；每個資料點都能逐一朗讀名稱與數值，順序和畫面相同。Compose 沒有對應 iOS `AXChartDescriptor` 的 API，所以 `chart-accessibility` 的需求改成平台中立的寫法。
  - 甜甜圈每一段有一個等高的朗讀區域；負值以 0 計算占比，朗讀時仍說出原本的數值。空圖表說明沒有資料；熱度圖沒有資料的格子不朗讀。
  - 可捲動的長條圖由最新的一筆開始；數值範圍是最小到最大值，一定包含 0。
  - 熱度圖的數字依格子的顏色選黑或白，對比至少 4.5:1；費用區段的顏色不含綠與紅。
- **AI 摘要的 Markdown**：App 設計系統的 `BLMarkdownText` 只支援標題、清單與粗體，串流到一半的片段也能顯示。要表格或程式碼區塊時再換函式庫。
- Compose UI 測試以字級 200% 檢查主要畫面沒有被截斷的關鍵文字；互動元件都有 TalkBack 可讀的說明 (以 semantics 斷言)；觸控目標至少 48 dp。
  - 訂單列、開團列與 KPI 磁磚以 `mergeDescendants` 合成一站，不另外組字串；選取的列有 `selected`；勾選圖示、頭像與其他裝飾圖示不朗讀。
  - 開團與主檔表單的失敗原因，包括儲存失敗、被規則擋下、載入最新內容失敗與資料已被刪除，出現時都捲進畫面並朗讀，和 iOS 相同；表單先被載入中的畫面換掉、回來才顯示原因時也一樣。
- 決策來源：對應 iOS 的 `VisualTokenScanTests` 與 `12` 的「LeoKit 沒有的元件留在 App 設計系統」；依架構審查建議；例外與圖表的做法見 `decisions.md`。

### 發佈與正式版前的檢查

- **縮減後的行為測試**：`:app` 加一個 `optimized` build type，設定繼承 release (R8 縮減、不可除錯)，以 debug 簽章，套件名稱加上 `.optimized`，其他模組用 release。另建測試模組 `apps/android/optimized-test/` (`com.android.test`，self-instrumenting)，只以 UI Automator 從 App 外面操作，不引用 App 的類別：R8 會改名，在 App 行程內的測試要加保留規則才能執行，等於改掉要測的東西。
  - 測試子集：新增一筆訂單後結束行程再開仍在、編輯草稿在系統終止行程後恢復、返回堆疊恢復到同一個詳情。匯率與 AI 摘要要連到後端，由下一項的手動確認涵蓋。
  - `optimized` 的後端與 Firebase 設定預設是空的：自動測試每次都清除資料，會一直換成沒有登記過的 debug token，也違反「測試不初始化 Firebase」。要確認縮減後的 App 能使用後端時，以 `-PoptimizedUsesBackend=true` 建置並手動操作，這時以 App Check 的 debug provider 連測試環境：Play Integrity 只認得由 Google Play 安裝的 App。release 的相依仍不含 debug provider，由 `checkReleaseModules` 一起檢查。
  - 在 7.2 執行，不進 CI：需要模擬器。暫時以 `ignoreFrom` 忽略 DataStore 的 consumer rule，確認測試會失敗，再還原。

- 收尾順序與 `14` 相同：PR (含版號) 合併 → 從審查過的提交建出 release，在模擬器確認 → `14` 封存之後，在 feature branch 切出的短命分支 archive，不等 feature branch 合併回 `main`；已經合併時改以 `main` 為基準。確認不通過時修正後重做。
- 上傳到 Google Play 不屬於本 change (使用者決定 (2027-01-02))：要上傳的 build 只從 `main` 出，使用者依 Migration Plan 表完成「從 Google Play 安裝測試前」的設定，正式環境才會接受 Android App 的請求；步驟在 `apps/android/README.md` 的「發佈」。
- 以 `-PrequireBackendSettings=true` 執行 `:app:checkPlayBundle` 檢查 AAB (見「建置設定：後端主機與 Firebase 識別碼」)。同一個提交的 release 在模擬器確認可以啟動、沒有同意時沒有收集與上傳，並走一輪代購流程 (開團、接單、對帳)。需要 Android 手機的項目略過 (使用者決定 (2027-01-01))：Play Integrity 只有從 Google Play 安裝的 build 才驗得到，所以正式環境的匯率與 AI 摘要、使用紀錄的上傳在本 change 沒有實測，清單與影響在 `decisions.md`「略過 Android 實機驗證」。
- 正式版的發佈不屬於本 change (使用者決定 (2027-01-01))：發佈由使用者在 Play Console 操作，時間取決於審核，archive 不等它。上架順序維持使用者的決定 (2026-12-22)：iOS 先上架 3.0.0，Android 的第一個正式版也是 3.0.0，在 iOS 之後上架。發佈前要做的核對依規格：上架順序與公開發佈前的手機確認見 `kmp-migration-governance`「Each phase closes in a fixed order」，發放憑證的前提見 `api-key-handling`「A release is submitted for review only while the precondition for issued credentials holds」，資料安全表單見 `telemetry-transparency`「The Google Play data safety form matches the telemetry that the app sends」，逐項的填法在 `apps/android/README.md`。
- 沒驗到的範圍寫進紀錄：Block Store 的雲端還原需要經 Play 發佈的 App、直傳需要重設目標裝置，本 change 只在模擬器驗「解除安裝再重裝」。
- 決策來源：上架順序是使用者的決定；上傳前的設定檢查與收尾順序依架構審查建議；上傳到 Google Play 與正式版的發佈不作為 task 是使用者的決定。

## Implementation Contract

- **平台綁定**：`:app` 少交一個能力時不能編譯，`:bridge` 少註冊一個能力時它的測試失敗並指出型別；以正式的 `makePlatformBindings` 建立並關閉 19 個 Store 的 instrumented 測試通過；`platform/unavailable/` 不存在；每個綁定有 JVM 單元測試或模擬器上的測試 (行事曆、生物辨識、Photo Picker 另以 UI automation 實測並截圖)。
- **導覽**：`navigation-cases.json` 的每一列通過；Compose UI 測試涵蓋分頁內返回、行程還原到同一個詳情、鎖定時蓋住已開啟的表單與 sheet 而且解鎖後輸入還在、沒有接關閉要求的表單不關閉；根畫面的 Store 在每一層都關閉之後才關閉一次。
- **先問再關**：每個表單以返回鍵與返回手勢關閉，有修改時出現確認，選繼續編輯後內容還在；沒有修改時直接關閉。以 sheet 顯示的 (篩選與四種主檔表單) 另外驗下滑與點擊外側：有修改時留在原位，沒有修改時關閉。
- **偏好設定與語言**：Android 的 `PreferenceStorage` 以 `preferences-cases.json` 的每個案例通過 (「沒有任何保存值」的語言欄除外)；寫入後重啟仍保留；已啟用 App 鎖的冷啟動，第一個狀態就是鎖定；在 App 內切換語言後，系統的個別 App 語言設定相同，DataStore 沒有語言的 key；英文裝置第一次開啟時設定頁顯示英文，只改預設幣別時系統的個別 App 語言仍未設定；切換語言後重開 App 仍是該語言。
- **設定檔毀損**：以讀不懂的內容開啟時，讀到的都是預設值而且留下紀錄；紀錄寫不進去時原本的內容還在；說明出現在首次使用頁與一般介面之前，看過後重開不再出現，第二次毀損時再說明；說明期間旋轉與返回都不略過它；帳本打不開時先顯示帳本的畫面；訂單與收集紀錄的選擇不變。
- **收集紀錄**：沒有選擇或不同意時沒有預設的 `FirebaseApp`；已經同意時在第一個 Activity 之前開啟三種收集；使用中才同意時先刪除舊的當機報告、執行速度等到下次啟動；關閉時三種都停止並刪除使用紀錄與未送出的報告；SDK 失敗時 App 照常啟動。首次使用頁不能略過，選擇後不再出現，設定頁顯示同一個值。同意寫不進檔案時不開始收集；撤回寫不進檔案時仍立刻停止，重新開啟後再詢問一次。合併後的 release manifest 有廣告識別碼的權限、有 `FirebaseInitProvider`，或任何一種收集沒有預設關閉時，`:app:checkReleasePrivacy` 失敗並指出名稱。
- **後端請求**：`BackendClient` 以 Ktor `MockEngine` 與假的 token 來源執行 `backend-client-cases.json` 的每一列，「error classification」中後端請求的六列都有測試；token 只在標頭，以假 token 搜尋網址、錯誤與 log 沒有結果；主機為空或含不允許的字元時沒有送出請求。
- **匯率與幣別清單**：`:network` 以 `currency-catalog-cases.json`、`exchange-rate-cases.json` 與 `shared/backend-contract/` 的樣本通過，每個樣本和 `future/` 的同一份讀出相同的結果；`4.7123` 的文字原樣交給共用程式碼，spec「rate text」的六種錯誤寫法都是解析失敗；匯率頁顯示 `source` 的名稱與更新時間，沒有 `source` 時不出現任何供應商名稱；iOS 的依賴沒有 `:network`。
- **App 驗證**：幣別清單還有效、啟動後沒有使用需要後端的功能，也沒有同意收集時，沒有任何 `FirebaseApp` (第一次開啟會更新幣別清單，這時就建立 `app-check`，和使用者的選擇無關)；不同意收集時仍能取得匯率，而且只建立 `app-check`；release 的執行期相依不含 debug provider；登記模擬器的 debug token 後，debug build 的設定頁、匯率頁與 AI 摘要都能從測試環境取得內容。
- **建置設定**：沒有任何屬性時 debug 與 release 建置成功；`-PrequireBackendSettings=true` 而缺少任一設定時失敗並指出名稱，輸出不含值；`:app:checkPlayBundle` 在放入假的 `sk-ant-` 文字時失敗，還原後通過。
- **照片**：4000×3000 的測試圖正規化後最長邊 1600、為 JPEG；直拍照片方向正確 (UI automation 截圖)。
- **行事曆**：設定提醒時才要求權限；拒絕與寫入失敗顯示不同訊息；儲存有提醒的開團時只要求一次，結果由清單顯示一次；沒有權限時關閉提醒或刪除開團，提醒已關閉或開團不在，而且說明事件沒有移除；instrumented 測試把提醒表的識別碼改成另一個事件的識別碼後，刪除開團與改期都不動到該事件，改期另外建立新事件。
- **草稿**：Compose UI 測試在訂單編輯輸入內容後以「不保留活動」或終止行程的方式重建，內容與照片參照還在；重建之前訂單在別處被改過時，儲存後出現衝突畫面，別處的修改仍在；暫存照片不在時移除並說明一次；讀不懂的草稿以原本的參數開啟表單；在儲存進行中保存的草稿還原後，已經寫入時表單關閉而且帳本只有一筆該訂單，沒有寫入時表單可以再次儲存；其他表單的輸入不保存。
- **暫存照片**：確認捨棄後暫存檔不存在；行程終止而草稿還在時，暫存檔保留。
- **衝突與失敗**：Compose UI 測試涵蓋「訂單編輯的衝突與失敗」表中的每一列；以最新內容繼續後，使用者改過的欄位保留輸入、其他欄位是最新內容。每個有寫入的畫面離開後才失敗時，根畫面顯示一次通知。
- **遺失照片**：檔案不在或雜湊不符時，編輯表單的縮圖、合併的照片選擇與照片檢視顯示佔位圖，訂單可以儲存，照片紀錄仍在。
- **格式化**：Android 的格式化以 `formatting-cases.json` 通過；金額或百分比的案例被標成平台差異時測試失敗；日期案例的差異超出空白與標點、或沒有理由時測試失敗；同一時刻在兩個時區得到不同的日期，裝置用其他曆法時年份仍是西元。
- **流程**：每組的 Compose UI 測試通過，iOS UI 測試的對照表沒有空白列；截圖參考圖逐張審查；UI automation 截圖紀錄。
- **守門**：`AndroidVisualTokenScanTest` 故意寫 `13.dp` 或在畫面直接用 Material 3 的 `Button` 時失敗並指出檔案與行；字串的掃描在寫死百分比或兩個變數沒有位置參數時失敗；CI 的截圖比對在參考圖不同時失敗，正體中文正確繪製。
- **發放的憑證**：從 `sealed-key.json` 的私鑰導出的公鑰和樣本相同，並解出樣本寫明的明文，換私鑰或換 `info` 都失敗；三份憑證樣本與各自的 `future/` 版本讀出種類、內容與 `expiresAfter`；產生一次摘要後，App 資料目錄的所有檔案 (含偏好設定、資料庫與不進備份的目錄) 搜尋不到憑證。
- **自填的金鑰**：`SecureCredentialStorage` 的 JVM 測試以假的 Block Store 涵蓋加密可用與不可用的 `shouldBackupToCloud`、不可用時讀取回報沒有、存失敗回報類別；有 Google Play services 的模擬器上以 instrumented 測試實際存取與清除，並依官方流程確認解除安裝再重裝後仍在；儲存後偏好設定檔與 App 的其他檔案搜尋不到金鑰值；輸入中的金鑰在行程重建後不存在。
- **AI 摘要**：`LKAISummaryGenerator` 的 JVM 測試以 Ktor `MockEngine` 涵蓋串流、每一種 `LKAIException` 的對應與取消，並執行 `ai-summary-failure-cases.json` 的每一列；模擬器連測試環境，以發放的憑證與自填金鑰各產生一次摘要 (截圖寫進紀錄)，`optimized` 也產生一次。
- **模型**：選單內的每個模型都有 Android 的實測紀錄，六次摘要都在 30 秒內完成；沒通過的有使用者的決定。
- **範圍外**：雙欄版面、資料匯入、App 內備份、還原與匯出、自訂的統計事件、資料遷移狀態頁、後端的程式與契約、Wear OS。

## Risks / Trade-offs

- [LKAIKit 的 Android 版在接入之前還沒有在實機或模擬器上執行過] → AI 摘要維持在最後一組，其他畫面與無障礙檢查不依賴它；task 6.3 在模擬器與 `optimized` 各產生一次摘要，問題出在函式庫時回報 LKAIKit 並等修正版，不在 App 內繞過。
- [Block Store 的登入還原整合被官方建議改用 Restore Credentials，Block Store 的 Play 資格規則被稱為 legacy] → Restore Credentials 不適合存任意 API 金鑰，目前的選擇仍合理；日後 API 被淘汰時要搬 (使用者決定，只列風險)。
- [能控制裝置的人可以取出發放的憑證] → 和 iOS 相同，使用者已知情並接受 (`01-backend-service`)；憑證最多 1 小時失效，損失由正式工作區的花費上限封住，懷疑有人持續取得時暫停發放。
- [不是從 Google Play 安裝，或沒有 Google Play services 的裝置通不過驗證] → 匯率、報價與 AI 摘要顯示驗證失敗，帳本功能照常；有自填金鑰時 AI 摘要仍可使用。
- [選單內的模型在 Android 上超過 30 秒，或不接受請求] → 出 build 前逐一實測，沒通過時由使用者決定做法。
- [Play Integrity 的登記錯誤只有從 Google Play 安裝的 build 才看得到] → 先以 debug provider 在測試環境驗證其他部分，公開發佈前再以從 Google Play 安裝的 build 在手機上驗證；登記錯誤修正後要重開 App，因為 SDK 會停止嘗試一天。
- [開發用的 debug token 也能通過正式環境] → 和 iOS 相同：token 只留在開發者的機器，外流時在 Firebase 主控台刪除即失效。
- [雲端備份不含照片：同一台裝置解除安裝再重裝時資料庫從雲端還原，照片全部不見且無法復原] → 照片以佔位圖顯示，訂單仍可編輯；App 內不說明原因 (使用者決定 (2026-12-27))。
- [Performance 的建置外掛升級後可能和 AGP、Kotlin 不相容] → 目前的版本已經以 release 建置確認；升級時再確認一次，不相容時拿掉外掛，少了網路請求的時間，列為和 iOS 的差異並請使用者決定。
- [沒有同意時，Analytics 是否完全不送出請求只有官方文件的說明，部分元件沒有公開原始碼] → 在模擬器的 release 以 `adb logcat` 確認同意之前沒有收集與上傳。
- [讀不到收集紀錄的選擇時，SDK 自己保存的開關可能還是開啟；使用者再次同意時，這之前留下的當機紀錄可能先被送出] → SDK 啟動時就會讀它自己的開關，App 來不及先關閉。發生的條件是同意過、那個檔案讀不到、之前有未送出的紀錄、之後又同意；內容是使用者先前同意過的種類，所以接受。使用者選擇不同意時不建立預設的 `FirebaseApp`，Crashlytics 與 Performance 的開關沒有作用。Analytics 不同：這次沒有啟動它，所以不會刪除先前的使用紀錄，它自己保存的開關也仍是開啟；沒有 Google Play 服務而且留有排定的上傳時，可能仍會送出 (推測，沒有實測)。內容同樣是先前同意過的種類，也接受。
- [帳本毀損時換手機，新手機會是空的帳本] → 毀損的帳本不產生新的備份 (`14`)，也沒有匯出的畫面；發生機會很低，合併 `14` 之前告知使用者。
- [Navigation 3 或截圖工具的 API 在 apply 時有變動] → 依當時的官方文件實作，選定的版本寫進版本目錄；截圖工具仍是實驗性，以試錄確認並釘選版本，升級時重跑一次本機與 CI 的比對 (使用者決定，只列風險)。
- [LeoKit 缺少本 change 需要的元件或 token] → LeoKit 沒有的元件留在 App 設計系統，只用 LeoKit tokens；需要改 LeoKit 時在 LeoKit repo 發新的 Maven Central 版本，再更新 `14` 釘選的版本。
- [Block Store 需要 Google Play services] → 不可用時讀取回報沒有，儲存失敗明確顯示錯誤，不改存到其他地方。
- [沒有螢幕鎖的裝置沒有端對端加密] → 這類裝置的自填金鑰與帳本都不上雲，金鑰只在換機直傳時帶過去。
- [Block Store 不在兩台使用中的 Android 裝置之間同步，與 iOS 的 iCloud 鑰匙圈不同] → 只在設定新裝置時還原；設定畫面不宣稱「已同步到其他裝置」。
- [還原後舊裝置的行事曆事件經 Google 帳號同步到新裝置，識別碼不同，改期時建立了新事件而舊事件沒有移除] → 重複的事件由使用者在行事曆刪除；寧可重複也不刪錯事件。
- [啟動時同步讀 DataStore 拖慢冷啟動] → 只有一個小檔；以冷啟動時間的量測寫進紀錄，過慢時再評估。
- [Android 的行事曆 App 不一定顯示全天事件的提醒，負的提醒分鐘數也沒有官方說明] → 前者是系統 App 的行為，模擬器只確認系統行事曆的資料與排定的時間，顯示與通知需要 Android 手機，本 change 沒有驗證 (見 `decisions.md`「略過 Android 實機驗證」)；後者不行時改成在提示時間開始的定時事件。
- [兩個平台的日期輸出無法完全對齊] → 只接受空白與標點的差異並註明理由；超出這個範圍時在 Android 指定樣式對齊，仍做不到才請使用者決定。
- [`navigation-cases.json` 由人工維護，iOS 改導覽時不會自動發現不同] → 案例的規則逐條對照 iOS 的 Coordinator 測試寫成；改 `12` 的導覽規則時要一起改案例表 (寫進 `shared/README.md`)，iOS 之後也可以用同一份檔案驗證。
- [幾組畫面平行撰寫，各自的測試通過不代表接起來也通過] → 接線與跨畫面的流程測試在整合時由同一個人完成，才算完成畫面。

## Migration Plan

**使用者要做的事**：

| 時點 | 服務 | 動作 |
| --- | --- | --- |
| 接上 App Check 前 | Firebase | 在既有的專案登記 Android App (`com.leoho.buyledger`)，不需要下載設定檔；確認它在 Google Analytics 有自己的資料串流，「Google 信號」與 Crashlytics 的記憶體快照收集都是關閉 |
| 接上 App Check 前 | GitHub | 在 `backend-test` 新增 secret `FIREBASE_ANDROID_APP_ID`，再以一次測試環境的部署套用：合併回 `main` 之前，由 Android App 的 PR 合併時觸發，或在最近一次的部署選 `Deploy Test` 的 Re-run job (只限 30 天內的部署)；合併回 `main` 之後才能從 `main` 手動執行 (手動執行只有預設分支上的流程才有)。正式環境會停在等待核准，這時先拒絕，不要放著：它會擋住之後的部署，也不能重新執行 |
| 接上 App Check 前 | 本機 | 在 `~/.gradle/gradle.properties` 加上「建置設定：後端主機與 Firebase 識別碼」的六個屬性 |
| 第一次執行後 | Firebase | 登記模擬器的 debug token |
| 從 Google Play 安裝測試前 | Google Play Console | 把 App 連結到 Firebase 專案的 Google Cloud 專案 (操作的帳號要是該專案的擁有者) |
| 從 Google Play 安裝測試前 | Firebase | 在 App Check 以 Play Integrity 登記 Android App：填 Play App Signing 憑證的 SHA-256，`PLAY_RECOGNIZED` 與 `LICENSED` 都設為必要 |
| 從 Google Play 安裝測試前 | GitHub | 在 `backend-production` 新增 secret `FIREBASE_ANDROID_APP_ID`，再從 `main` 手動執行部署流程並核准正式環境 |

Android 的 App ID 是獨立的 secret，不會動到 iOS 的 (`02-backend-deployment`「每個平台的 App ID 各自一個 secret」)。部署流程會先檢查它屬於 Android，job 摘要列出的平台要有 iOS 與 Android。

- 本 change 對共用模組的修改限於 Non-Goals 列出的項目：開團提醒與暫存照片改由共用 Store 處理，iOS 的 Coordinator 不再轉送。iOS 看得出來的改變只有兩項：沒有行事曆權限時關閉提醒或刪除開團會告知，以及近 8 週沒有訂單時熱度圖的朗讀 (見 `decisions.md`)。以 iOS 單元測試與 snapshot 確認；UI 測試只跑受影響的類別 (`CampaignEditUITests` 與 `CampaignEditDateRowUITests`)。
- release 在模擬器確認並走完一輪代購流程後 archive，不等 feature branch 合併回 `main`。
- 回退：還沒有上傳任何 build，不需要停用；`:network` 只有 Android 使用，revert 不影響 iOS；共用模組的小改以 revert 該 PR 回退；要讓後端不再接受 Android，刪除該環境的 secret `FIREBASE_ANDROID_APP_ID` 並重新部署，iOS 不受影響。
