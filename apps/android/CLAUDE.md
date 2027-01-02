# Android 平台指引

本檔記錄 `apps/android` 隨時適用的硬規則與 gotcha；跨平台規範見根目錄 [`CLAUDE.md`](../../CLAUDE.md)，共用模組的規則見 [`shared/CLAUDE.md`](../../shared/CLAUDE.md)，環境設定與建置指令見本目錄 [`README.md`](README.md)。

## 建置設定

- **`:app` 不可套用 `org.jetbrains.kotlin.android`**：AGP 內建 Kotlin，套用後建置直接失敗。根專案以 `apply false` 宣告它，只為了讓共用模組的 Kotlin 版本取代 AGP 內建的版本，不可刪除。
- **共用模組已經決定的版本一律讀 `sharedLibs`** (匯入 `shared/gradle/libs.versions.toml`)：Kotlin、AGP、SDK 與 coroutines 不在 `gradle/app.versions.toml` 重複宣告，兩邊不同時組合建置會失敗或混用兩個版本。
  - `gradle/app.versions.toml` 只放 App 用到、共用模組沒有的函式庫。
  - 升級 `shared/` 的 Gradle 或 JDK 時，一起改這裡的 `gradle-wrapper.properties` 與 `gradle-daemon-jvm.properties`；`./gradlew checkBuildVersions` 在不同時失敗。
- **`compileSdk` 的次版本不可低於 LeoKit 編譯時使用的次版本**：AAR 記錄了這個下限，較低時建置失敗。升級 LeoKit 時一起確認它的 `compileSdkMinor` 與 Compose BOM。
- **`:app` 的建置不會檢查共用模組的分層**，改到 `shared/` 時另外執行 `./gradlew :shared:checkModuleLayers`。
- **release 建置會縮減與改名類別**：靠類別名稱或反射運作的程式要在 `app/proguard-rules.pro` 加規則，並以 `:app:assembleRelease` 與 `:optimized-test` 的測試確認；Debug 建置看不出這種問題。
  - `:optimized-test` 不引用 App 的類別，也不為了測試加保留規則：那會改掉要測的東西。`optimized` 的套件名稱多了 `.optimized`，因為測試會清除 App 的資料。

## 架構

- **畫面只經共用的 Store 讀寫資料**：狀態來自 `state`，修改以 `send` 送出意圖，不直接使用 repository、`LedgerWriter` 或 `DatabaseHandle`。
  - Store 一律由 `AndroidSharedEnvironment` 的 `make<Feature>Store` 建立，不在 `:app` 自己組裝，兩個平台的依賴才會只列在一處。
- **不在 `:app` 重寫共用的公式或規則**：金額、統計、排序與驗證都用共用模組的結果，畫面只負責格式化。需要新的計算時加進 `shared/`。
- **畫面之間的導覽只經 Coordinator**，畫面不自己切換；目的地用共用的 `Destination`，Coordinator 的名稱和 iOS 相同。
  - 有自己的 Store 的 sheet 與對話框才是返回堆疊的 entry，Store 在 entry 移除時關閉；在畫面裡另外開啟時沒有人關閉它的 Store。
  - 確認框、選擇器與篩選等只改變所在畫面狀態的呈現，由那個 Store 的狀態決定要不要顯示，不推入返回堆疊：兩處都記錄時會不一致。
  - 每個分頁各自以 `rememberDecoratedNavEntries` 保存 entry：共用一份時，切換分頁會被當成移除而關閉其他分頁的 Store。
  - `storeViewModel` 的 `handleOutput` 壽命比畫面長，只能使用 Coordinator，不可以用畫面的狀態或 `Context`。
- **一個畫面的確認框與通知同時最多一個，先後順序寫成一般函式**：每個功能一個 `sealed interface XxxDialog` 與 `xxxDialog(...)`，由 Store 的狀態回傳要顯示的一個或 `null`，在 JVM 測試順序；畫面只用一個 `when` 顯示它，照 `ui/orders/list/OrdersDialogs.kt` 的寫法。各寫各的 `if` 時，兩個視窗會疊在一起。
  - 清單與詳情都要顯示時各放一份，由 Coordinator 的 `openDetailId` 與 `isPresentingItem` 決定只由最上面的畫面顯示，不用 `LocalLifecycleOwner` 判斷：開啟動畫期間下層的畫面仍是 STARTED，會疊成兩層，或蓋在剛開啟的表單上。
  - 要等畫面自己的 sheet 關閉時，把 sheet 是否還在當成函式的參數；要等關閉動畫播完時，照 `LookupPresentations` 用巢狀的 `PresentationTracker` 取得。
  - 疊在 sheet 上的確認框 (捨棄修改、合併) 屬於那個 sheet，不列入這個函式。
  - 短暫顯示的訊息用 `BLToastState` 傳給 `BLScreen`，照 `ui/campaigns/CampaignReminderToast.kt` 的寫法：有確認框或通知時等它關閉才顯示，訊息自己消失後才告知 Store；顯示被取消時不告知，否則使用者沒看完的那一則不會再出現。
- **四個根畫面的 Store 由 `AppCoordinator` 在帳本可以使用時一起建立，不跟著畫面建立或關閉**；其他畫面才用 `storeViewModel`。分頁還沒開過時，訂單分頁的徽章、自動收單、帶著篩選前往訂單與開團提醒的結果都已經要用到它們。
  - 分頁的顯示與隱藏只由 `AppCoordinator` 告知，畫面不送 `TabVisibilityChanged`；切換分頁一律用 `select`，不直接呼叫 `navigation.selectTab`：漏掉顯示的那一次，畫面會停在離開時的內容。
  - 輸出由 `CollectRootOutputs` 收取，Route 不收：分頁不在畫面上時，輸出仍要處理。
  - 根畫面的 Store 要最後關閉：其他畫面關閉時處理的輸出，可能還要送意圖給它們。
  - `RootStores` 新增 Store 時也加進 `handles`：漏掉時照樣能編譯，但它的輸出沒有人處理，也不會關閉。
- **關閉表單時先問再關，由 Store 決定要不要關閉**：每個表單以 `OnDismissRequest` 把關閉要求交給 Store，收到它的輸出才移除自己。沒有接的表單不會關閉，返回鍵也沒有作用，只有偵錯版會記錄。
  - 返回堆疊上的 sheet 先收起才回報，所以它的 Store 收到要求後一定要關閉。可能要先詢問的 sheet 不放進返回堆疊，由畫面以 `BLSheet` 開啟，有還沒儲存的內容或正在存檔時讓 `isDismissBlocked` 是 `true`，否則 sheet 會先收起再出現。
- **表單的原因固定放在畫面裡，沒有原因時傳 `null`，不要只在有原因時才放** (`BLFormProblem`、`LookupProblemMessage` 與包住它們的元件)：行程終止後還原的表單會留著上一次捲動到的原因，少了清除的機會，再次出現相同原因時不會捲進畫面，看起來像按了儲存沒有反應。
- **草稿只有訂單表單保存，內容一律用共用 Store 狀態的 `draft`**，還原時以 `decodeOrderDraft` 讀回，不自己挑欄位保存：草稿帶著編輯前的內容，少了它，還原後存檔就看不出別處的修改，會直接蓋掉。
  - 讀不懂的草稿照原本的方式重新開啟表單，並告知使用者先前的修改沒有還原。
  - 有沒有衝突由 Store 判斷 (`OrderEditPhase.Conflict`)，畫面只顯示它列出的欄位並送出使用者的選擇，不自己比對內容。
- **根層級要蓋住主內容時傳 `isContentVisible = false` 給 `TabbedNavDisplay`，再疊上自己的畫面，不新增 `RootScreen`**：`RootScreen` 換成別的內容時整個 `MainContent` 會移除，每一層的 Store 跟著關閉，輸入到一半的內容也會消失。`RootScreen` 只放主內容出現之前的階段，蓋住主內容的畫面由 `mainCover` 決定。
- **`ui/` 的匯入只能由上往下**：功能 → `components/` → `designsystem/` → `overlay/`、`format/`，由 `SourceRulesTest` 掃描。功能之間不互相匯入，兩個以上功能共用的畫面放 `components/`；`ui/app/` 是組裝處，不受限制。
  - `ui/designsystem/` 的元件不認得領域，只收自己的資料型別，由畫面把共用模組的狀態轉成它；轉換寫成一般函式，在 JVM 測試。
  - `ui/components/` 放多個功能共用、收領域型別的元件，例如訂單列；只有一個功能使用的元件留在那個功能的目錄。Material 元件的例外只適用 `ui/designsystem/`，這裡和畫面一樣受檢查。
  - `ui/navigation/` 只匯入 `overlay/`：導覽與設計系統都要使用 `PresentationTracker`，所以它獨立放在 `ui/overlay/`，兩者才不會互相依賴。
- **App 的啟動不可以碰資料庫**：`BuyLedgerApplication.onCreate` 只呼叫 `startSharedKoin` (交給它的平台功能會讀偏好設定，並在使用者同意時開始收集紀錄)，不開啟資料庫、不清理照片，也不建立 App 層級的 Store。系統為了備份等工作也會建立行程，此時開啟的連線會讓備份讀到不完整的檔案。
  - 整個行程共用的物件由 `BuyLedgerApplication.dependencies` 在第一個 Activity 取用時才建立。
- **只有特定目錄或檔案可以使用的 API 與元件，能以掃描判斷的都列在測試的 `guards/SourceRules.kt`**：`:app` 只有一個模組，放錯地方也能編譯，由 `SourceRulesTest` 掃描 `src/main` 的原始碼。新增這種限制時加一條規則，不另寫掃描測試；要看用途才能判斷的 (例如 `LocalLifecycleOwner`) 只寫在本檔，審查時確認。
  - 掃描只讀 `src/main/kotlin/` 裡 App 套件目錄的 Kotlin 檔案，所以程式都放在那裡，其他位置與其他會進 App 的來源集只放 `variantSources` 列出的檔案；依建置種類不同的程式先寫成 `src/main` 的函式參數，做不到時才加。
- **開啟與移開資料庫只由 `AndroidLaunchPreparer` 做**，它使用共用模組的 `LaunchLedger`，其他程式碼不使用 `LaunchLedger`、`DatabaseHandle` 與 `LedgerLifecycleApi`：使用中的帳本被關閉或改名會遺失寫入。
- **App 自己的檔案都由 `AppDirectories` 決定位置**，每個檔案一個屬性，KDoc 寫明會不會備份；其他程式碼收 `File`，不使用 `filesDir`、`noBackupFilesDir` 或自己組檔名，測試才隔離得到。
  - 資料庫的目錄裡只放帳本的檔案：移開帳本時整個目錄一起改名，其他檔案會跟著被移走。

## 平台能力

- **共用模組的平台能力只由 `makePlatformBindings` 組成 `AndroidPlatformBindings` 交出**，畫面不直接呼叫 Android 的服務來代替；`:app` 不依賴 Koin。
  - 語言、週起始日與系統時鐘只在這個函式與 `BuyLedgerApplication.dependencies` 讀取，再以參數交給實作；其他程式碼不呼叫 `Locale.getDefault()` 或系統時鐘。隨機的檔名由 `AppDependencies` 產生。
- **時區只由 `DeviceTimeZone` 讀取，以 `StateFlow` 交給畫面與共用模組**：各讀各的時，使用者在 App 執行中更改時區後，畫面的日期和共用模組分日分月的結果會不同。畫面收集它，不保存取得當時的值。
- **偏好設定在 `makePlatformBindings` 建立時就讀完，不先給預設值再更新**：已經啟用 App 鎖定時，冷啟動的第一個畫面會露出帳本。
  - 設定檔毀損時，先寫下重設的紀錄才換成預設值，使用者看過說明之後才刪除紀錄：順序相反時，中途結束的行程會改回預設值卻沒有說明。紀錄寫不進去時保留原本的內容，下次開啟再試。
  - App 語言只由系統保存，不寫進偏好設定檔：使用者也能在系統設定更改，存兩份會不一致。目前的語言讀 `app_language_tag` 這則字串資源，不自己比對裝置的語言清單；畫面格式的 `currentLocale` 也由它決定，文字與金額才會是同一種語言。例外是一週的第一天，依裝置的系統語言 (`systemLocale`)：它跟著地區，不因為 App 改用另一種語言而改變。
  - 是否同意收集紀錄存在自己的檔案，由 `TelemetryConsentFile` 同步寫入，不放回 DataStore：在背景寫入時，使用者撤回之後寫不進去也不會有人知道，下次開啟又會開始收集。
- **App Check 與使用紀錄各用一個 FirebaseApp，不共用**：`makeAppCheck` 在第一次需要後端時建立具名的那一個；預設的只由 `FirebaseTelemetrySdk` 在使用者同意後建立，因為建立它就會裝上當機處理器並開始計時。其他程式不建立、也不取得預設的 FirebaseApp。
  - 前提是具名的 FirebaseApp 不會啟動收集紀錄的 SDK。升級 Firebase 時重跑 `FirebaseInitializationTest`，它只看得出 Crashlytics；Analytics、Performance 與工作階段要讀新版的原始碼，確認仍只跟著預設的 FirebaseApp。
  - manifest 移除了 `FirebaseInitProvider`，加入其他 Firebase 套件時不可恢復。沒有設定、只使用帳本而且沒有同意，或執行測試時，都不該建立任何 FirebaseApp。
  - 使用者同意之前，Analytics 靠 manifest 的 `firebase_analytics_collection_enabled=false` 才不收集：它可能在 FirebaseApp 建立之前就開始。`checkReleasePrivacy` 檢查這些設定、`FirebaseInitProvider` 與廣告識別碼的權限。
  - 只收集 SDK 自動產生的紀錄，不加自訂事件、使用者屬性、自訂 trace 或非致命錯誤；要加之前先更新同意頁的文字、隱私權政策 (`apps/website`) 與 `README.md` 的資料安全性清單。帳本打不開等已處理的失敗只寫系統 log。
  - Crashlytics 的記憶體快照 (heap dump) 不產生也不上傳：快照包含帳本的內容與使用者的金鑰。它啟動時一定會向系統登記，所以啟動之後要立刻取消，主控台的開關也保持關閉。
  - 後端的主機與 Firebase 的識別碼只由 `BackendSettings.fromBuild()` 讀取，再交給 `makePlatformBindings`；測試傳空的設定，才不會連到真的後端，只有驗證「不初始化 Firebase」的測試傳齊全的假設定，沒有設定時本來就不會初始化；`optimized` 的設定預設也是空的，手動確認時才加上 `-PoptimizedUsesBackend=true`。
  - App Check 的 debug provider 只放 `src/appCheckDebug/`，`checkReleaseModules` 會擋下它進入 release。
  - HTTP engine 只由 `makePlatformBindings` 建立一個，後端與 AI 摘要共用；不加 interceptor 或記錄請求的外掛，也不跟隨轉址：標頭裡有 token 與金鑰，跟隨轉址會送往新的主機。唯一的例外是建置時的 Performance 外掛，它只讀去掉 query 的網址、方法、大小、狀態碼、內容類型與時間；升級 `firebaseBom` 時要重新確認。
- **裝置或設定不支援的能力回報不可用或空的結果**，不回傳假資料、不寫死匯率或幣別，畫面才會顯示空狀態。
- **需要 Activity 的能力只經 `ActivityBridge` 提出要求，不保存 Activity**：旋轉後原本的 Activity 已經銷毀，由 `ActivityBridge` 把等待中的要求接到新的 Activity。
  - 開啟別的畫面並等待結果時，用固定名稱的 `ActivityResultType`：Activity 重建後以同一個名稱重新註冊，才收得到結果。
- **移除行事曆的事件之前，先確認它是本 App 為同一個開團建立的** (`CUSTOM_APP_PACKAGE` 與 `CUSTOM_APP_URI`)，不符時不刪除並回報成功：事件的編號是這台裝置的流水號，還原到新裝置後，同一個編號可能是使用者自己的事件。
  - 移除時沒有權限就回報沒有移除，不在途中詢問權限。
- **名稱排序的比較會大量呼叫 `IcuNameCollator`**，語言的來源不可以有跨行程呼叫，例如 `AppCompatDelegate.getApplicationLocales()` 與 `LocaleManager`。

## 備份

- **`backup/` 不使用 `BuyLedgerApplication`、`AppDependencies` 與共用容器**：系統在受限的行程執行它，不會建立 App 自己的 `Application`。
- **資料庫的檢查在 `onFullBackup` 的第一次呼叫 (計算大小) 就要丟出例外**：系統每次備份呼叫兩次，第二次才丟出時，傳輸端已經開始取代上一份備份。
- **`AppDirectories.files` 裡的檔案預設會進雲端備份，上限 25 MB**：大檔在 `data_extraction_rules.xml` 排除，不該跟著還原的檔案放 `AppDirectories.noBackup`。
- **備份與還原期間的行程沒有 `BuyLedgerApplication`**：使用者此時仍可能開啟 App，manifest 裡的元件要以 `as?` 取得它，沒有時結束自己。不要終止行程，否則會中斷備份，或留下只還原一部分的檔案。

## 畫面與字串

- **畫面一律包在 `LKTheme` 內**，顏色、字級與間距用 LeoKit 的 tokens 與元件；`LKTheme` 也設定 Material 3 的顏色與字級，LeoKit 沒有的元件才直接用 Material 3。
- **視覺數值與 Material 元件由 `AndroidVisualTokenScanTest` 守門**：畫面不寫死 `dp`、`sp` 與顏色；要用允許清單以外的 Material 元件時放進 `ui/designsystem/`，或在測試的 `allowances` 加一項並寫理由。
- **金額、百分比、數字、日期與名稱的格式一律用 `ui/format/`**，不用系統的 `NumberFormat` 或日期樣式：系統的結果依 Android 版本而異，而金額要和 iOS 逐字元相同。`formatting-cases.json` 由 iOS 錄製，不手改。
- **顯示的文字只放字串資源**：`res/values/` 是正體中文 (預設)，`res/values-en/` 是英文，兩份一起改；缺少翻譯時 Lint 失敗。
  - 新增語言的目錄 (`values-*`) 時要一起改 `app/build.gradle.kts` 的 `localeFilters`：沒有列出的語言會在建置時移除，而且不會有任何錯誤。
  - 含數量的文字用 `plurals`，兩個以上的變數都要有位置，百分比以格式化後的文字傳入，由 `LocalizedTextScanTest` 掃描。
  - 筆數先以 `formatCount` 轉成文字，用 `%1$s` 帶入：`%d` 沒有千分位，和 iOS 不同。例外只有單獨顯示的數字，不加千分位：總覽的進行中訂單 (數字和說明)、訂單分頁的徽章，以及訂單清單標題列的數字 (朗讀的說明仍要加)。其他整數 (次數、張數、週數) 在 `LocalizedTextScanTest` 的 `integerAllowances` 加一項並寫理由。
  - 使用者輸入的名稱照原文顯示，不改大小寫，也不拿去查字串資源。
  - 資源名稱和 iOS 的鍵對應 (`orders.edit.label.addOrder` → `orders_edit_label_add_order`)，文字以 iOS 為準，改文字時兩個平台一起改，由 `CrossPlatformTextTest` 比對。iOS 已經有的文字要用同一個名稱，否則不會比對；刻意不同時在它的 `allowances` 加一項並寫理由。
- **畫面、sheet 與對話框關閉自己時用 `TabBackStack.remove(id)`，不用 `pop()`**：關閉的通知可能重複，`pop()` 會多移除下層的畫面。
  - 使用那一層所屬分頁的返回堆疊，不用目前選取的分頁：編號只在一個分頁內不重複，關閉之前可能已經切換分頁。
- **輸入欄一律用 `BLTextField`、`BLNumberField` 或 `BLSearchField`**，不用 `LKTextField`，也不把 Store 的文字直接綁到輸入元件的 `value`：狀態比輸入晚一步送達時會換回舊的文字，注音的組字會中斷。
- **輸入中的自填金鑰只放 `AIKeyInputModel`，不用 `rememberSaveable` 或 `SavedStateHandle`**：保存的畫面狀態由系統寫到 App 以外的地方，行程結束後仍留著。由 `SourceRulesTest` 掃描 `ui/settings/AIKey*.kt`；掃描看不到共用元件，所以 `BLTextField` 的 `isSecret` 欄位在重建 Activity 時也只保存鍵盤與游標，不保存文字。
- **選單、對話框與 sheet 只用 `ui/designsystem/` 的元件**，畫面不直接用 `LKMenu`、`LKDialog`、`LKSheet` 或 Material 的視窗，由 `SourceRulesTest` 掃描：設計系統的元件顯示期間會登記 `TrackPresentation`，寫入失敗的通知才會等它們關閉，不會疊在上面。設計系統新增開啟視窗的元件時也要登記；升級 LeoKit 後有新的開啟視窗的元件時，加進 `SourceRules` 的清單。
  - sheet 或對話框的內容有捲動或頁碼時，在視窗外以 `rememberSaveableStateHolder()` 建立保存狀態，內容以 `WindowContent` 包住：視窗有自己的保存狀態，鎖定 App 時會一起消失，解鎖後就回到最上方。沒有開啟視窗時仍留在畫面上的元件，關閉時要呼叫 `clearWindowContent()`，否則在鎖定期間關閉後，下次開啟會停在舊的位置。
  - 返回堆疊上的表單、sheet 與對話框不必登記，寫入失敗的通知由 `isPresentingItem` 得知它們開著。
- **訂單照片只由 `OrderPhotoLoader` 讀取，以 `BLPhotoThumbnail` 或 `BLPhotoViewer` 顯示**，畫面不自己讀檔或解碼：它核對內容的雜湊，並縮小到顯示的大小。
  - 檔案不在、內容和紀錄不符與不能解碼都回傳 `null`，一律顯示同一個佔位圖，不移除照片的紀錄，訂單仍可以儲存：雲端備份不含照片，還原後每一張都是這樣。
  - 挑選的照片由 `StagedPhotoWriter` 寫成暫存檔；交給 Store 之後由共用模組搬移或刪除，平台只刪除沒有交出去的檔案。
- **LeoKit 的元件不足時在 LeoKit 修正後升版**。`ui/designsystem/` 目前保留下列元件，因為 LeoKit 的元件缺少需要的參數；LeoKit 提供後改用它，並移除自己的元件：
  - `BLSheet`、`BLOptionPicker` (`LKSheet`)：標題列不能放關閉與動作的按鈕，標題不是 TalkBack 的標題；不能停用手勢，使用者收起而呼叫端不關閉時也不會重新顯示。
  - `BLConfirmDialog`、`BLNoticeDialog`、`BLTextPromptDialog` (`LKDialog`)：固定是確認與取消兩個按鈕，不能放輸入欄位，說明放不下時不能捲動，也不能停用點外側關閉。
  - `BLTextField`、`BLNumberField`、`BLSearchField` (`LKTextField`)：不能指定鍵盤的種類與動作、焦點、密文、尾端的按鈕、行數上限與自動填入。
  - `BLNavigationRow`、`BLSelectionRow`、`BLMenuRow` 等表單的列 (`LKListRow`)：標題只有一行、不能停用，字級放大時不會改成上下排列。
  - `BLScreen` (`LKAppBar`)：高度固定，字級放大時不會跟著變高。
  - `BLIconButton` (`LKButton`)：一定要有文字。
  - `BLPlainButton` (`LKButton` 的 `Plain`) 不是缺少參數，LeoKit 0.3.0 停用時會在文字後面畫半透明的黑底，修正後改回 `LKButton`。
  - `BLStatusStrip` (`LKBanner`)：沒有讀取中的轉圈，動作固定在訊息下方，不能放在同一列。
  - `BLTintedProgress` (`LKProgress`)：只有品牌色與成功色，而且一定會朗讀名稱。
  - `BLSkeletonBlock` (`LKSkeleton`)：沒有卡片大小的形狀。
  - `BLHeroCard` (`LKCard`)：不能指定漸層的底色。
  - `LKStepper` 與 `LKSegmentedControl` 沒有停用的參數，訂單表單以 `disabledAppearance` 補上外觀。
  - `BLMenu` 不是缺少參數，它在 `LKMenu` 外加上登記與先收起再執行，LeoKit 升版後仍要保留。
- **操作的進度與結果用 `AnnouncedBanner` 顯示，不直接用 `LKBanner`**：`LKBanner` 第一次出現時 TalkBack 不會朗讀。
- **巢狀捲動的來源是 `UserInput` 不代表使用者正在捲動**：Compose 把取得焦點的欄位捲進畫面時也是這個來源。要在捲動時收起鍵盤或關閉東西，用 `dismissKeyboardOnScroll()` 的做法，另外確認手指正在拖曳。
- **重建 Activity 時，拆除畫面送出的改變不可以寫回保存的狀態**：`isChangingConfigurations` 為真時略過，否則會蓋掉旋轉前的焦點與輸入中的內容：Compose 拆除畫面時會再保存一次，改到已經交給系統的那一份。
- **Route 只收它用到的東西，不收 `AppDependencies`**；由 `ui/app/AppScreen.kt` 取出再傳入。

## 測試

測試放在能執行它的最低一層：

| 層 | 位置 | 測什麼 |
| --- | --- | --- |
| JVM | `app/src/test/` | 不碰 Android 框架的程式，以及 `guards/` 對原始碼的掃描 |
| 截圖比對 | `app/src/screenshotTest/` | 每個畫面在淺色與深色下和參考圖相同 |
| Instrumented | `app/src/androidTest/` | 需要系統實作的行為：`android.icu`、SQLite、檔案與系統服務 |
| Compose UI | `app/src/androidTest/` | 畫面、導覽與設定變更 |

- 共用的公式與 Store 規則在 `shared/` 測試，這裡不重複。
- 需要模擬器的測試在 CI 只編譯不執行，改到相關程式時在本機跑。
- 開啟正式畫面的測試先以 `TestInstallation.start` 開始行程，使用自己的檔案；沒有開始時 `MainActivity` 取用物件就會丟出錯誤，不會退回裝置上已有的帳本。
  - `overrides` 一定要指定：一般測試用 `withMockPlatform(...)`，驗證正式實作的測試只傳那一項，例如 `withMockPlatform(preferences = device.preferences)`。
  - 新增平台能力時，`withMockPlatform` 會編譯失敗，在那裡決定用替身或沿用正式的實作。
  - 先寫入種子資料再開啟畫面的測試用 `testing/SeededAppRule`。
  - 時區由 `TestProcess.timeZone` 設定，畫面與共用模組一起改變。
- 檢查文字有沒有被截斷用 `testing/TextLayouts.kt` 的 `isTruncated`，不用 `hasVisualOverflow`：從語意樹取得的排版結果以可用的最大寬度計算，完整顯示的文字也會被當成超出。
- 新增畫面時把 Preview 設為 `internal`，只呼叫 `XxxScreen` 並傳入固定的內容，再於 `screenshotTest/` 加一個 `@PreviewTest` 函式呼叫它；缺少時 `ScreenshotCoverageTest` 失敗。
  - 對話框與 sheet 在截圖裡是空白的，列在它的 `dialogPreviews`，外觀在模擬器上確認。
  - 容許的差異只在 `app/build.gradle.kts` 的 `testEngineInput.threshold` 設定，不為單一畫面放寬。
  - 截圖會拍到的大面積內容要變淡時，用 `Box` 疊一層半透明的背後底色 (整頁的內容是 `bgCanvas`)，不用 `Modifier.alpha`：圖層混合的捨入在 Mac 與 CI 不同，整塊會差一個色階，本機錄的參考圖在 CI 比對失敗。
- 逐鍵組字的測試不使用裝置的輸入法，它會結束不是自己開始的組字：單獨顯示的欄位用 `testing/MockInputMethod`，完整流程用 `openInputConnection()`，它會先停用裝置的輸入法，關閉畫面時還原。
- 檢查剛寫入的內容時直接讀帳本 (例如 `TestProcess.orderIds()`)：新建立的 Store 可能先收到其他畫面上一次讀到的內容。
- 只給測試使用的共用模組 (`:debug-support`) 以 `androidTestImplementation` 依賴；直接或間接進入 release 時，`checkReleaseModules` 會讓 release 建置失敗。
- **升級 Ktor 或 LKAIKit 時，全部 `io.ktor` 的函式庫要是同一個版本**：engine 由 App 依 `shared/` 的版本目錄宣告，`HttpClient` 由共用模組與 LKAIKit 帶進來，LKAIKit 使用較新的版本時只有它會提高；版本不同時編譯得過，執行時才失敗。由 `checkReleaseModules` 檢查。
- `androidTest` 的 assets 就是 `shared/fixtures/parity/`，要用對照檔時直接讀，不複製。

## 程式風格

- KDoc、命名與測試寫法和 `shared/` 相同，見 [`shared/CLAUDE.md`](../../shared/CLAUDE.md)；`checkKDoc` 不檢查這裡，審查時自行確認。
- Kotlin 的排版由 ktlint 檢查，指令在 `shared/` 執行，見 [`shared/CLAUDE.md`](../../shared/CLAUDE.md) 的「排版」。
