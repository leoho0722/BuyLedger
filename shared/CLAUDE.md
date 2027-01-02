# 共用模組 (shared) 協作指引

跨平台通用規範見根目錄 [`CLAUDE.md`](../CLAUDE.md)；建置指令、模組清單與排錯見 [`README.md`](README.md)。完整需求見 `openspec/` 的 `kmp-shared-module` 規格。

## 模組與依賴

- **模組只能依賴較低層的模組，Koin 只由 `:bridge`、SQLDelight 與 SQLiter 只由 `:data`、Tink 只由 `:network` 依賴**，`./gradlew checkModuleLayers` 會擋下違規。
  - `ModuleLayers` 也決定模組要編譯哪些平台，`buyledger.shared-module` 依它建立 target；只給 Debug 建置與測試使用的模組標 `isDebugOnly`，共用模組裡只有 `:bridge` 可以依賴。
  - `apps/android` 不在這個檢查的範圍：它只能以 `debugImplementation` 或 `androidTestImplementation` 依賴標了 `isDebugOnly` 的模組，由 `:app:checkReleaseModules` 擋下進入 release 的依賴；新增或刪除這種模組時，一起改 `apps/android/app/build.gradle.kts` 的清單。
  - 新增模組時同時改三處：`settings.gradle.kts`、`build-logic` 的 `ModuleLayers`、`kmp-shared-module` 規格的模組表。
- **模組一律套用 `buyledger.shared-module` 外掛**，target、SDK 版本與 Swift 模組名稱都由它決定，各模組不自行設定。
  - 套件是 `com.leoho.buyledger.shared.<模組名去掉連字號>`，Swift 模組名是 `BuyLedgerShared<模組名的大駝峰>`，例如 `:core-model` 是 `BuyLedgerSharedCoreModel`；`:bridge` 是 `BuyLedgerShared`。
- **Kotlin、Gradle 與 AGP 版本釘在 `gradle/libs.versions.toml` 與 wrapper，三者要一起升**：Kotlin 每個版本只支援特定範圍的 Gradle 與 AGP。
  - Swift Export 還是 Beta，Kotlin 的修補版也可能改變產生的 Swift 介面與執行行為，所以升級另開 PR，照 [`README.md`](README.md#升級-kotlin) 的步驟重跑互通測試。

## 公式 (`:domain`)

公式要改成什麼由使用者決定。怎麼改依主題有沒有 Swift 版本而不同，對照見 [`fixtures/parity/README.md`](fixtures/parity/README.md)。

- **還有 Swift 版本的主題，兩邊的結果要逐位相同，改公式時一起改**：在同一個 PR 改 Swift 與 Kotlin、由 Swift 重錄 `fixtures/parity/`，並讓 Kotlin 的對照測試通過。
- **只有 Kotlin 版本的主題 (`campaign-summary`、`customer-rows`、`dashboard-stats`、`fee-entry-resolution`、`insights-stats`、`quote-pricing`) 不重錄**：在同一個 PR 改 Kotlin 與 JSON 的期望值，增減案例時一起改 `ParityFixtures` 的 `caseCount`。沒有 Swift 端比對，案例不見時只有這個數字會發現。
- **改營收歸屬、客戶列資格、成長率、開團收單或付款方式旗標之前，先讀根目錄 `.claude/rules/ios-data-layer.md` 的「跨檔不變式」**：哪些訂單計入、哪些口徑刻意不同只寫在那裡，修改 Kotlin 檔案時不會自動載入。
- **新的公式主題要登記**：加進 `build-logic` 的 `ParityFixtures`，負責的模組套用 `buyledger.parity-fixtures` 並寫 `<主題>Parity`。沒有套用外掛時檢查與編譯都會通過，那份對照檔就沒有人驗證。
- **除法與捨入只經 `LedgerDecimal`**，不用 `/`、`divide`，也不自己建立 `DecimalMode`：`BigDecimal` 會記住 `DecimalMode`，之後的加法與乘法也會跟著捨入。
  - 比率 (毛利率、成長率) 是最後結果，用 `ratio`，捨入到小數 10 位。除法的結果還要再捨入時用 `quotient`：先捨入到小數 10 位再捨入一次，剛好一半的值會多進一位。
  - `quotient` 往零截斷到 50 位有效數字，只當中間值。交給 Swift 或保存的數值最多有效數字 38 位、小數 128 位，超過時 `CanonicalDecimal` 寫得出來、讀不回來：先捨入到需要的位數，不捨入時以 `truncatedToCanonicalDigits` 往零捨去，和 Swift `Decimal` 截斷的方向相同；相乘的結果超過時也一樣。
  - `truncatedToCanonicalDigits` 在整數部分超過 38 位時回傳 `null`，由呼叫端當成沒有結果或計算失敗處理，不以 0 代替。
  - 外幣換算只用 `FXRateSnapshot.twdAmount`，它的結果已經捨去到這個位數，呼叫端不自己相除或再捨去。
  - `Double` 只用於進度條與走勢圖的比例，不參與金額計算。
- **去掉頭尾空白用 `trimmedWhitespace()`**，不用 `trim()`：兩者包含的字元不同，去掉的空白會和 Swift 不一樣。
- **比對與分組名稱用 `nameKey`**，不直接用 `==`：同一個字可能有兩種 Unicode 寫法，Swift 視為相同，Kotlin 的 `==` 視為不同。編號不用。
- **名稱排序由參數傳入的 `NameCollator` 決定**，排序結果相同時最後以 `compareCodePoints` 決定先後，順序才不會隨資料的排列改變。
- **現在的時間與時區以參數傳入** (`Instant` 與 `LedgerCalendar`)，不讀取系統的時鐘 (`Clock.System`) 與時區 (`TimeZoneContext.System.currentTimeZone()`)；`:core-model` 與 `:domain` 讀取時 `checkModuleLayers` 失敗。

## 帳本資料庫 (`:data`)

- **改資料表時，`.sq`、新的 `.sqm` 與新版本的快照一起提交**，步驟見 [`README.md`](README.md#修改資料表)；已經隨 build 發出的版本不可改寫 `.sqm` 與快照，否則使用者的資料庫升級後會和程式預期的結構不同。新增第一個 `.sqm` 之前，先讓 iOS 區分升級失敗與檔案毀損，否則會引導使用者移開完好的帳本。
  - `.sq` 與 `.sqm` 只用 SQLite 3.32 以前的語法，dialect 不可高於 `sqlite-3-30-dialect`：這是規格訂的上限，低於兩個平台內建的版本；需要較新的語法時先改規格，並確認最低支援的 Android 與 iOS 都能執行。
  - 原生的 `PRAGMA` 只寫在 `DatabaseHandle` 與各平台的 `DriverFactory` (連線的設定)。
  - 連線的 `synchronous = FULL` 與 iOS 的 `fullfsync` 不可拿掉：照片在提交後立刻刪除，提交還沒寫進儲存裝置就斷電時，訂單會指向已經刪除的照片。
  - Android 在開啟之前就指定 WAL，不在 `onConfigure` 切換：切換會在每次開啟時改寫檔頭，只是讀取也會改變檔案。
  - Android 在開啟之前檢查帳本用唯讀的連線：可寫的連線關閉時會把 WAL 併入主檔，毀損或版本較新的檔案就會改變。只有 `-journal` 還有內容時例外，要由可寫的連線復原。
- **連線只由 `DatabaseHandle` 擁有**，repository 每次操作都向它取用，不保存連線或查詢物件：資料庫會在 App 執行中關閉再開啟，保存的連線會寫進已經搬走的檔案。
  - 標註 `@LedgerLifecycleApi` 的操作 (建立資料庫、整份寫入、清空帳本、移開目錄) 只給 `:migration`、只給 Debug 建置與測試使用的 `:debug-support`，以及 `:data` 的 `LaunchLedger.kt` 使用，其他共用模組的正式原始碼或建置設定 opt in 時 `checkModuleLayers` 失敗；`apps/android` 由它的 `SourceRulesTest` 檢查。
  - **平台的啟動準備只經 `LaunchLedger` 開啟、建立與移開帳本**，原因與可以選的處置由 `LaunchFailureReason` 決定，平台不另外對照；`LaunchFailureReason` 的名稱會寫進移開的紀錄，不可改名。`LaunchLedger` 是公開介面而不需要 opt in，所以由各平台的原始碼掃描限制誰可以使用，`:presentation` 由 `checkModuleLayers` 擋下。
  - `:data` 不提供刪除資料庫檔案的操作。
- **`DatabaseHandle`、寫入器、repository 與 `StoreRuntime` 只由 `:bridge` 建立**，其他模組以參數接收：另外建立的寫入器不和原本那一個排隊。
  - 建立入口標示 `@LedgerAssemblyApi`，新增同性質的公開入口時一起標示；`:bridge` 以外的正式原始碼或建置設定 opt in 時 `checkModuleLayers` 失敗，`apps/android` 由它的 `SourceRulesTest` 檢查。共用模組的測試由 `buyledger.shared-module` 整批 opt in，測試檔不寫 `@OptIn`。
- **帳本的寫入一律包在 `LedgerWriter.write` 內**，不在外面呼叫 `DatabaseHandle` 的寫入函式：繞過它的寫入不排隊，畫面也不會重新讀取。
  - 會寫資料庫的檔案都要登記在 `build-logic` 的 `LedgerWriteCallers`，否則 `checkModuleLayers` 失敗；帳本的 repository 與不屬於帳本的內容 (例如快取) 分開列。
  - 新增帳本的 repository 時，另外加進 `WriteFunctionTable` 與 `WriteFunctionRegistrationTest`：這兩處漏加時沒有檢查會提醒。
- **iOS 清空或移開帳本一律經 `:migration` 的 `LedgerReset`**，不另寫刪除資料表或檔案的程式：它會擋下仍是主要來源的帳本，清掉後資料救不回來。
  - 移開時 (`moveAside` 與 `moveAsideWithoutOpening` 都是) 呼叫端要交出平台狀態檔中有效的退役時間，沒有時才傳 `null`：舊檔讀不到或沒有這筆紀錄時，新的資料庫就不知道平台資料庫已經退役，之後遺失平台的狀態檔會自動匯入過期的資料。
- **移開帳本一律用 `moveLedgerAside`，兩個平台都不自己組合關閉連線、改名與建立**：它不開啟也不讀取被移開的資料庫，檔案毀損時也能用，中斷後可以重做。
  - 移開前先把目標記在資料庫目錄之外 (iOS 是遷移狀態檔)，回傳 `MOVED` 之前不清除紀錄：順序相反時，App 中斷後不知道要接著做，會把新的空資料庫當成原本的帳本。
  - 重做要在開啟資料庫之前，用紀錄的同一個目標：換成新的目標時，剛建立的資料庫會再被移開一次。
  - `LedgerReset` 與 `moveLedgerAside` 新增步驟時，一起補中斷後重做的測試。
- **複製或搬移資料庫檔案時，`-wal` 與 `-shm` 一起處理**，而且先關閉連線：最近的寫入可能只在 `-wal`。
- **金額、費率與比例的欄位一律是 `TEXT`，內容是 `CanonicalDecimal` 的字串**；讀不懂的值回報資料毀損，不以 0 代替。
- **repository 的公開函式不出現 SQLDelight 的型別**，失敗以 `PersistenceResult` 回傳，不丟出例外。
- **查詢不以 SQL 的 `=` 比對名稱**：先讀出名稱，用 `nameKey` 比對，再以讀到的原字串刪改。編號可以用 `=`。
- **照片只以檔案路徑進出** (`PhotoInput`、`PhotoFile`)；放置檔案、寫入資料列與刪除檔案都經 `DatabaseHandle.writePhotos`，分開做會刪到別的訂單正要使用的檔案。
  - `PhotoInput.Staged` 只接受直接位於 `.staging/` 的檔案，讀出的 `PhotoFile` 路徑不可當成暫存檔交回。
  - **交給 `OrderEditStore` 的暫存檔由它以 `StagedPhotos.discard` 刪除，平台只刪除沒有交出去的** (匯入完成時表單已經關閉)：表單還在使用的檔案被平台刪掉時，訂單就存不了檔。
  - 只呼叫 `close()` 不刪除暫存檔：畫面可能是被系統收起，之後還要用草稿還原；沒有還原的由開啟資料庫之後的定期清理刪除。
- **檔案不在的照片仍屬於訂單**：雲端備份不含照片，還原後只有資料列。存檔沿用有資料列引用的照片時不檢查檔案，也不因為檔案不在而刪除資料列，否則使用者改一個欄位就會失去照片的紀錄或存不了檔。
  - 畫面依照片的雜湊由各平台的 `OrderPhotoLoader` 讀檔並驗證內容，遺失或毀損時顯示佔位圖示；不改用 `fetchOrderPhotos`，它只比對檔案大小。
  - 需要整組檔案的流程用 `fetchPhotoFiles`，有一張讀不到就失敗，才不會把少了照片的訂單當成完整的。
- **`MigrationMeta` 只用 `MigrationMetaKey` 列出的鍵**，新增鍵時決定清空帳本與移開資料庫之後是否保留；`MigrationIssue` 不可寫入名稱、備註與金額，主檔以 `#<位置>` 指出。值的格式要讓回退目標讀得懂，條件見根目錄 `.claude/rules/ios-data-migration.md`。
  - 描述帳本內容或哪一邊是主要來源的鍵，讀取時要以 `importCompletedAt` 或 `landedAt` 判斷是否已過時：回退用的 2.7.0 不認得新的鍵，清空與移開時會原樣保留，內容卻已經換掉。
  - 帳本能不能當成主要來源，以 `completionMarkerKeys` 列出的完成標記判斷 (匯入完成、裝置上沒有舊資料、使用者選擇從空白開始)，不只看 `importCompletedAt`；三種都沒有時，內容可能只寫了一半。
  - 移開時會帶到新資料庫的鍵，讀不懂時不可回報失敗：新資料庫也會一直讀不出狀態。
- **還需要能換回之前的 build 時，不新增持久化列舉的 case、欄位或值的格式，也不升資料庫版本**：回退用的 build 讀的是同一個檔案，讀不懂時使用者就換不回去。
- **改了寫入規則就在同一個 PR 改 `repository-scenarios` 的期望值，改了 checksum 的序列化就重錄 `fixtures/dataset/`**：前者只有 Kotlin 版本，直接改 JSON；後者兩邊都要算，匯入時以它確認 SwiftData 與共用資料庫相同。

## 畫面的 Store (`:presentation`)

- **有自己的 `Destination`、會從不只一處開啟，或壽命和父層不同的畫面，才是獨立的 Store**。只改父層狀態或由父層寫入的 sheet、選擇器與提示，是父層狀態的欄位：拆開後條件要經平台的 Coordinator 來回傳遞，iOS 與 Android 各寫一份。
  - 多個畫面共用的子狀態寫成 data class 加純函式，副作用由宿主的 reducer 產生，放在不屬於任何一個畫面的套件。
- **四個主檔管理 Store (`lookups/` 的 `management`、`paymentmethods`、`ordersources`、`feeitems`) 的契約同形**：狀態、清單內容、表單的 `Add`／`Edit`、`LookupNotice` 與共同意圖的名稱要一起改，只有該主檔特有的欄位可以不同。
- **狀態、意圖與輸出宣告在 `commonMain`**，頂層狀態是 data class。給畫面的內容放 `content` 等公開屬性，只給 reducer 用的工作資料 (讀到的帳本、上次的設定) 宣告 `internal`。
  - 副作用回報用的意圖宣告 `internal`，Swift 才看不到也送不出。
  - 整份帳本內容放進狀態時，包成以實例比較的類別，不直接放清單：每次改變狀態都會逐欄比對，`toString()` 也會印出客戶資料。
- **會影響顯示哪些項目、順序、分組與可否操作的推導放在狀態**，平台只做格式化與版面：放在平台時，iOS 與 Android 各寫一次也各測一次。
- **reducer 是純函式**：現在的時間、設定與識別碼在副作用裡讀取，經意圖帶回。
- **只依賴介面**：讀取用 `LedgerQuerySource`，寫入與平台能力用各自的介面。
  - `:data` 只引用介面與值型別 (列舉、`sealed`、`data class`、`value class`、標註類別)：引用一般類別、`object`、`make…` 工廠或以萬用字元匯入時 `checkModuleLayers` 失敗。要給 Store 用的值型別宣告成 `data class`，做不到時登記在 `build-logic` 的 `PresentationDataAccess`。
- **會改變資料的副作用用 `Effect.Commit`，其他用 `Effect.Run`**：`Run` 在畫面關閉時取消，寫到一半會留下不完整的結果。
  - 同一個 Store 的多個 `Commit` 之間，只有一開始就寫入的才保證依送出順序；先讀再寫的可能被後送出的超車。
  - **編輯的基底在開啟表單時以寫入介面的 `fetchCurrent…()` 讀取，不用訂閱收到的內容**：訂閱可能還沒收到剛才的寫入，拿來當基底時，連續兩次存檔會誤報衝突。只改一個欄位的寫入在同一個 `Commit` 內重讀再寫。
  - **使用者沒有要求的寫入 (例如自動收單) 要寫明 `LateFailureNotice.LOG_ONLY`**：預設會在畫面關閉後才失敗時告知使用者。帳本已經寫好、還有事情要告知時也用 `CommitResult.Failed`。
  - **Store 關閉後才完成的 `Commit` 不會送出它的意圖與輸出**：其他畫面不可只靠輸出 (例如 `CampaignDeleted`) 保持正確，要能從帳本的訂閱得到同樣的結果。
- **介面語言只由 `AppSessionStore` 的狀態提供，由它觀察偏好得到**：設定頁的 Store 只寫入偏好，不另外以輸出通知；有兩個來源時，視窗之間的語言會不同。
- **寫入偏好只用 `PreferencesRepository.update { it.copy(…) }` 改自己的欄位**，不寫回畫面手上的整份設定：`transform` 收到的是目前保存的內容，寫回整份舊值會蓋掉別處剛改的欄位。
  - `transform` 裡不可再呼叫 `update`：兩次寫入使用同一個鎖，裡面那一次會一直等外面結束，執行緒就此停住。
- **帳本的訂閱與重新讀取用 `observeLedger`、`observeLookupCatalog` (主檔) 與 `reloadLedger`**，不自己收集 `results`。主檔可能只有部分種類讀取失敗：reducer 要逐種看 `failures`，失敗的種類保留原本的內容，不換成空清單。訂閱與之後的計算是兩個副作用：寫在一起時，計算失敗會連訂閱一起結束，之後的變更畫面都收不到。
- **一個 Store 需要多個查詢的結果彼此一致時，用 `observeStatisticsLedger` 合成一個訂閱** (總覽與分析的訂單和開團)，不各自訂閱：它等兩個查詢讀到同一個變更序號才回報。開團改名同時改訂單與開團，各自訂閱時會用新的訂單配舊的開團算出錯誤的結果。
  - 需要其他查詢的組合時，照它的做法比對 `LedgerQueryResult.changeSequence`。
- **新增一種帳本查詢時一起改三處**：`LedgerQueries` 的屬性與 `makeLedgerQueries`、`LedgerQueryLoader` 的讀取函式，以及 `:debug-support` 的 `LedgerQueryTarget` 與 `FaultyLedgerQueryLoader`：替身逐一實作介面、不用 `by delegate`，漏寫時編譯失敗；`LedgerQueryTarget` 指定錯時編譯不會提醒，UI 測試模擬不出它讀取失敗的畫面。
- **`OrderEdits`、`CampaignEdits` 或 `LookupEdits` 新增寫入函式時，在 `:debug-support` 的替身指定它的 `LedgerWriteTarget`**：替身逐一實作介面、不用 `by delegate`，漏寫時編譯失敗；改回委派時，新增的寫入會悄悄略過故障注入。新增寫入目標時，iOS 的 `BLUITestLedgerWriteFault` 一起補。
- **`CampaignListStore` 由平台在帳本可以使用時建立，不等開團畫面出現**：自動收單由它執行，行事曆提醒的結果也由它告知，畫面第一次出現才建立時，啟動時不會收單，提醒失敗也要等到那時才告知。
- **常駐分頁 (總覽、訂單、開團、分析) 的 Store 建立之後，平台要對不在畫面上的分頁先送一次 `TabVisibilityChanged(false)`**，之後切換分頁時告知離開與顯示的分頁：Store 沒有收到之前視為自己在畫面上，帳本每次改變時，看不到的分頁也會重新計算。漏掉顯示的那一次時，畫面會停在離開時的內容。
- **`OrderListState.isFilterResultPending` 是 `true` 時，平台不可以依 `rows` 收合訂單詳情**，等 `OrderListOutput.FiltersChanged` 送出再檢查：這時的列還是舊的內容，會把符合新條件的詳情關掉。整理失敗時它回到 `false`，不會送出通知。
- **表單在存檔成功的同一個 `Commit` 內直接要求 `CampaignReminderQueue`，不經輸出與平台的 Coordinator**：表單可能在存檔途中關閉，關閉後輸出不會送出，提醒就不會建立。
  - 結果由要求的那個視窗的清單告知一次；那個視窗沒有清單時由其他視窗代收，都沒有時留到下一個清單建立。開團的三個 Store 因此都要帶同一個 `windowId`，帶錯時通知會出現在別的視窗。
  - 提醒全部做完的結果放在清單的 `reminderFeedback`，不加進 `CampaignNotice`：它的每一種都以要按掉的對話框告知。平台等表單、確認框與通知都關閉才短暫顯示，顯示完再送 `ReminderFeedbackShown`；先送時，被蓋住的那一次使用者看不到。詳情寫入中也先等：刪除完成之前共用程式碼還不會收回提示，會再顯示一次。
- **建立、重建、移除開團的提醒事件與刪除開團，一律經整個 App 共用的 `CampaignReminderQueue` 的 `request` 與 `deleteCampaign`**：它們依開團逐一執行，也請每個視窗收回不再正確的成功提示；繞過時兩個視窗會各建一個事件，而且只有一個事件的識別碼會留下，另一個再也移除不掉。
- **畫面出現時送 `ScreenAppeared`，由 reducer 決定要不要讀取**：Store 建立時就開始讀取，會發出網路請求的畫面以 `hasAppeared` 略過第一次出現，否則開啟時送出兩次請求；只讀本機資料的畫面不必略過。
- **輸入欄的文字以狀態為準，焦點與開關鍵盤由平台持有**：reducer 收到每次按鍵的完整文字，讀不懂時狀態不變；不把焦點放進狀態。唯一的例外是輸入中的自填金鑰，它只留在平台的畫面，儲存時才送出一次。
- **費時的計算包在 `compute`**：副作用的其他部分在主執行緒執行。
- **表單存檔成功後停在不能再送出的狀態，直到畫面關閉**：回到可編輯時，第二次送出會以舊的內容當基底，和自己剛才的存檔衝突。
- **失敗的紀錄只寫種類與欄位名稱**，不寫例外的訊息，它可能帶有客戶名稱與金額。副作用鍵帶參數時，log 只寫型別名稱。
- **每個 Store 都以 `testStore` 測試**：每個意圖造成的狀態變化、副作用回報的意圖、輸出與錯誤都要說明，漏掉時測試失敗。
- **Store 在 `commonMain` 的 `make<Feature>Store` 建立**，依賴由 `:bridge` 的 `Koin.build<Feature>Store()` 取出，並在 `:bridge` 的 `StoreBindingsTest` 執行一次；Koin 以去掉泛型的類別當鍵，不登記 `Store` 與個別的查詢。
- **iosMain 的 `<Feature>Store` 是給 Swift 的具體型別，只轉呼叫泛型的 `Store`**，不加邏輯；Android 直接使用泛型的 `Store`。文件其他地方寫的 `OrderEditStore`、`AppSessionStore` 等名稱，指兩個平台共用的那個 Store。
- **`LedgerOrder` 新增表單可以修改的欄位時，`OrderEditSaveRules.kt` 的 `LedgerOrder.applying(input)` 要一起補**：它以 `copy` 只換列出的欄位，漏列時照樣編得過，使用者修改的值不會存進去，也沒有錯誤。同時把欄位加進 `OrderEditSaveRulesTest` 的 `orderToSave_既有訂單改了每個欄位_全部寫入`。

## 平台能力 (`:capabilities`)

- **介面只留原始能力，會影響保存的值或顯示結果的規則放在共用程式碼**：偏好的鍵名、預設值與格式在 `PreferencesCodec`，AI 摘要的時間上限、截斷與憑證選擇在 `AISummaryReducer` 與 `AICredentialResolver`，後端憑證的保留、期限與換新在 `IssuedAICredentialSource`，模型選單的保存與更新在 `AIModelMenuRepository`，實際使用的模型由 `AIModelSelection` 決定。
  - 平台實作一定得帶規則時 (下面的後端請求、AI 憑證與模型選單、AI 摘要的失敗分類、匯率與幣別清單)，規則寫在這一節，並錄成 `fixtures/platform/` 的案例表，每個平台的實作都要通過同一份。

    | 介面 | 形狀 | 平台負責 |
    | --- | --- | --- |
    | `ExchangeRateProvider` | `suspend` | 請求、解析與錯誤分類 |
    | `CurrencyCatalogProvider` | `suspend` | 請求、快取、過期判斷與錯誤分類 |
    | `AISummaryGenerator` | `suspend` 加 `emit` | 憑證依種類放進對應的標頭、串流與錯誤分類，不設時間上限 |
    | `BackendAIService` | `suspend` | 向後端取得一次憑證或模型選單、每次產生新的金鑰對並解開內容；保存、到期與換新由共用程式碼決定 |
    | `SecureCredentialStorage` | `suspend` | 依帳號名稱讀寫使用者自填的金鑰，失敗分類並寫紀錄 |
    | `PreferenceStorage` | 同步，變更通知用 `suspend` 加 `emit` | 依鍵讀寫原始值 |
    | `BiometricAuthenticator` | 同步查詢，驗證用 `suspend` | 系統驗證畫面 |
    | `TelemetryCollector` | `suspend` | 執行期間套用使用者對收集紀錄的選擇，沒有同意時刪除裝置上還沒傳出、刪得掉的紀錄；啟動時由平台自己依保存的選擇設定 |
    | `CalendarReminderScheduler` | 同步查詢權限，其餘 `suspend` | 要求權限、建立與移除事件；兩者都帶開團識別碼，給要自己記錄事件屬於哪個開團的平台使用 |
    | `SystemSettingsOpener` | 同步，不等待結果 | 開啟 App 的系統設定頁 |
    | `LedgerCalendarSource` | 同步 | 目前的時區與一週的第一天 |
    | `AppEnvironmentEvents` | `suspend` 加 `emit` | 回到前景、時區與日期改變 |
    | `AppLaunchPreparer` | 同步取得初值，通知用 `suspend` 加 `emit` | 開啟資料庫、資料遷移與執行使用者選的處置 |

- **主內容能不能顯示由 `AppSessionStore` 依 `LaunchReadiness` 決定，平台只回報結果與執行處置**：平台自己判斷時，App 鎖定與啟動準備的先後兩個平台各寫一份。
  - `DataAvailable` 之前不建立其他 Store：帳本可能還在匯入或搬移。
  - 主內容可以顯示之後，更新幣別清單由它要求，平台不另外觸發；更新失敗不影響主內容。
  - 處置帶著使用者做選擇時的 `explanation`，原因已經改變時不執行：否則針對舊原因選的處置 (例如移開資料庫) 會用在新的狀態。
- **有沒有舊版資料以 `LegacyDataState` 交給畫面**，沒有舊版資料的平台回報 `ABSENT`：畫面不依平台名稱決定要不要提供資料遷移的入口。
- **Store 呼叫會等待的能力時用 `…OrFailure`、`…OrEmpty` 或轉成串流的擴充函式**，不直接呼叫介面的成員：平台丟出的錯誤要先轉成失敗結果。匯率與幣別清單轉成 `NetworkFailure.Unclassified`，不借用 `Api` 的代碼，否則畫面會把不存在的代碼顯示給使用者。
- **平台能力只經 `IosPlatformBindings` 與 `AndroidPlatformBindings` 交給共用模組**，兩者的分組相同，新的能力兩邊都加：每個能力是一個沒有預設值的參數，少給一個就不能編譯。
- **能力介面不用 `Store` 後綴**，它留給 `:presentation` 的畫面；例外是 `:data` 的 `PhotoStore`。
- **金鑰以 `SecretText` 傳遞，不放進狀態、輸出、例外訊息與紀錄**。意圖只有一個例外：儲存自填金鑰的 `SettingsIntent.AIKeySaveTapped`，處理後不保留。
- **憑證一律經 `AICredentialResolver` 取得：使用者自己的金鑰優先，沒有或讀不到才用後端發放的**。自己的金鑰不送到 BuyLedger 的後端。
  - 供應商拒絕自己的金鑰，或沒有給它權限時，回報 `OwnKeyRejected`，不改用發放的憑證、不重送，也不刪除已存的金鑰：使用者會以為仍在使用自己的額度，而且只有他們能更換。
- **後端發放的 AI 憑證只經 `IssuedAICredentialSource` 取得，整個 App 共用一份**：各自建立時，同時開始的兩個摘要會各取一次憑證。
  - 憑證只放在記憶體，不寫進檔案、Keychain 或偏好設定。
  - 供應商回報驗證失敗時才呼叫 `replace`，每個摘要一次；回報沒有權限時不呼叫，換新也不會成功。
  - 換到的憑證又被拒絕時呼叫 `discard`，不再換新：留著它，下一次摘要會先用一次已知無效的憑證。
  - `scope` 傳入壽命和 App 相同的範圍：用畫面的範圍時，關閉一個視窗會讓另一個視窗的摘要失敗。
- **Android 讀取後端的回應只經 `:network` 的 `BackendResponseDecoder`，不另外建立 `Json`**：kotlinx.serialization 預設遇到不認得的欄位就失敗，後端多加一個欄位，已安裝的 App 就讀不到內容。讀不懂時回傳 `null`，不把例外往外傳，它的訊息會引用回應的內容。
  - 請求只經 `BackendClient` 送出，不另外建立 `HttpClient`：App Check、逾時、重試與錯誤分類都在它裡面。網址只由 `BackendUrls.forHost` 組成；主機不能使用時沒有網址，也就不會送出請求。
  - `:app` 只經 `makeBackendNetworkBindings` 交出 HTTP engine、主機與 `AppCheckTokenSource`，不自己組裝 `BackendServices`，組裝才只有 `:bridge` 一處。
  - 每次取得 AI 憑證都以 `AICredentialKeyPair.generate()` 產生新的金鑰對，不保存也不重複使用。
- **AI 摘要的模型只經 `AIModelSelection` 決定**：`Preferences.aiSummaryModel` 是使用者的選擇，`null` 代表跟隨預設，不是實際使用的模型。
  - 選擇模型時保存 `AIModelSelection.choice(…)` 的結果：直接保存預設模型的代碼，之後後端換了預設也不會跟著換。
  - 選單沒有保存的模型時改用預設，不改寫保存的值：後端重新開放時選擇就會恢復。
  - 整個 App 共用一份 `AIModelMenuRepository`，`scope` 傳入壽命和 App 相同的範圍：畫面關閉或等待逾時之後才收到的選單仍會保存。
- **後端請求 (`backend-client-cases.json`)**：
  - 每個請求附上 App Check token；AI 憑證用 limited-use token，其他路由用一般的 token。
  - 只有回應 401 時換新 token 再送一次，其他結果都不重試；第二次仍是 401 時是 `AppVerificationFailed`。
  - 拿不到 token 時不送請求：連不上 App Check 或逾時是 `Transport`，其他原因是 `AppVerificationFailed`。
  - 先看狀態碼再讀內容：API Gateway 自己回的錯誤沒有後端的格式。
  - 帶憑證或使用者內容的請求都不跟隨轉址，AI 摘要也一樣：跟隨時標頭與內容會送往新的主機。
- **AI 憑證與模型選單 (`backend-ai-service-cases.json`)**：
  - 憑證只有狀態碼 400 而且錯誤代碼是 `unsupported_provider` 時是 `NotOffered`；401 依上面的規則，其他非 2xx 都是 `Http`，讀不懂或解不開是 `Decoding`。
  - 模型選單由平台交出回應中的全部供應商，包含這個版本不支援的：共用程式碼照樣保存，讀取時以 `AIModelMenu.provider(id)` 找，App 更新後不必重新取得就能使用。
  - 憑證的種類不認得時照樣解開並交出原文，由共用程式碼決定能不能使用。
- **AI 摘要的失敗分類 (`ai-summary-failure-cases.json`)**：
  - 憑證無效是 `InvalidKey`，沒有權限是 `PermissionDenied`，不可合併：共用程式碼只在前者換新憑證，後端暫停發放時供應商回報的是後者，換新也不會成功。
  - 串流途中的錯誤事件和錯誤回應用相同的分類，之前收到的片段照樣交出；例外是認不得的錯誤類型：錯誤回應依狀態碼分類，串流途中沒有狀態碼，是 `Decoding`。
  - 案例的輸入是供應商的回應原文。升級 LKAIKit 後失敗代表它的分類改變，先確認畫面與換新憑證的行為再重錄。
- **匯率 (`exchange-rate-cases.json`)**：
  - 匯率在回應中是字串，整段文字符合 [`backend-contract/README.md`](backend-contract/README.md) 的寫法才轉成數值，全程不經過浮點數；其他寫法與 JSON 數字都算讀不懂。寫法只在契約定義，平台不另訂。
  - 回應的基準幣別和請求的不同，或缺少 `base`、`updatedAt`、`rates` 時算讀不懂：用現在的時間代替會讓舊匯率看起來剛更新。
  - 來源是選填，沒有時交出 `null`，不補上供應商名稱：後端可能已經換了供應商。
- **幣別清單 (`currency-catalog-cases.json`)**：
  - 有效時間由呼叫端傳入，剛好到期算過期；快取的時間比現在晚時算沒有過期。
  - 只有拿到非空的清單才替換快取並更新時間：空清單、請求失敗與寫入失敗都保留原本的內容。讀不到快取時不送請求。
  - 缺少 `codes` 算讀不懂，不當成空清單；讀取快取時依名稱規則排序，不論有沒有過期。
- **匯率與幣別清單的失敗只有四種**：連線失敗是 `Transport`、無法完成 App 驗證是 `AppVerificationFailed`、狀態碼不是 2xx 是 `Http`、內容讀不懂是 `Decoding`。後端的錯誤代碼不交給畫面。
- **案例表由平台交給共用模組的實作執行** (iOS 是 `SharedExchangeRateProvider`、`SharedCurrencyCatalogProvider`、`SharedBackendAIProvider` 與 `SharedAISummaryGenerator`)，不是它們底下的 Service：轉成共用失敗類別的那一段寫錯時，案例表才會失敗。

## 對 Swift 公開的介面

- **只有 `:bridge` 決定 Swift 看得到什麼**：它的公開宣告，加上這些宣告提到的其他模組型別。
  - `:bridge` 以 `implementation` 依賴其他模組；改成 `api` 會把整個模組匯出給 Swift。只有 `androidMain` 用 `api`：Android App 直接使用這些模組的型別，不影響 Swift 介面。
  - `commonMain` 與 `iosMain` 中不給 Swift 用的宣告寫 `internal`，包含只給 `androidMain` 或測試用的。
  - `data class` 的屬性寫 `internal` 只隱藏屬性：建構式與 `copy` 仍會把參數的型別匯出，只給 Kotlin 用的內容放進狀態時要看介面摘要確認。
- **`:bridge` 只放 Koin 定義、轉呼叫的入口與組態值型別**：跨平台介面、值型別與對映放在擁有該概念的模組，不為了讓 Swift 測試比對結果而新增入口，兩端的一致性以 `fixtures/` 的對照資料各自驗證。
- **公開介面不可出現 `BigDecimal`、`StateFlow`、`SharedFlow`、Kotlin 陣列、泛型、`Any`、Koin 或其他第三方型別**，不論宣告在哪個模組；`checkSwiftInterface` 會擋下。
  - 金額、費率與比例以 `CanonicalDecimal` 的字串交給 Swift，由 Swift 轉成 `Decimal`；`BigDecimal` 到 Swift 是無法使用的空型別。
  - Kotlin 陣列的每個元素各跨一次語言，而且由 Swift 建立時會終止 App；清單用 `List`。
  - 參數型別帶泛型的函式 (例如 `Box<String>`) 不會報錯，只會從 Swift 介面消失，新增入口後要確認摘要裡有它。
- **`:bridge` 直接依賴的第三方套件 (coroutines 除外) 與 `:domain` 設為 `HIDDEN`**，`xcodeIntegration` 與 `swiftPackageIntegration` 兩邊都要設：只設一邊時，檢查讀到的介面和 App 實際編譯的不同。
- **改動公開介面時執行 `./gradlew :bridge:updateSwiftInterface`，摘要 `bridge/api/BuyLedgerShared.swift-api.txt` 一起提交**，不手動修改。
- **例外不可跨到 Swift**：沒有接住的 Kotlin 例外會讓 App 直接終止，失敗以 sealed 結果型別表達，只有一種失敗原因時可以用 `null`；coroutine 的取消照常傳出，不轉成失敗結果。
- **`:bridge` 的每個入口與它的型別的方法都要有 `SharedBridge/` 的 Swift 測試呼叫**：提到 `HIDDEN` 模組型別的函式可以編譯，呼叫時才終止 App。
- **`:bridge` 的型別不可和 App 的型別同名**：它們在 Swift 有短名稱，同名時編譯失敗。上一條與這一條由 `SharedBridgeInterfaceTests` 檢查。
  - 短名稱來自 `rootPackage`，其他模組不設定，它們的型別只有完整路徑，可以沿用 App 的名稱。
- **不靠參數預設值**：預設值不會匯出，Swift 必須傳全部參數；需要省略時另外宣告函式。
- **給 Swift 的 `suspend` 函式不回傳要由呼叫端釋放的物件**：取消和回傳同時發生時，Swift 可能只收到取消，物件就沒有人釋放。
- **只給 Debug 使用的入口放 `:bridge` 的 `src/iosDebugMain/kotlin`**，不放進 `iosMain`：Release 不編譯這個目錄。
  - `./gradlew check` 也不編譯它，改完要加上 `-Pbuyledger.debugBridge=true` 編譯一次。
  - 它只留入口，種子資料、寫入內容與讀回照片的工具、讀寫失敗的替身這類和平台無關的實作放 `:debug-support`，Android 才能使用同一份。
  - 新增入口函式時，把名稱加進 `apps/ios/scripts/embed-kotlin-shared.sh` 最後的名單：Release 建置只檢查名單上的入口。

## 非同步、串流與檔案

- **Swift 實作的介面，需要等待的成員宣告成 `suspend`，其他宣告成同步**：不傳完成回呼，也不向 Swift 要可取消的工作物件，取消會自動傳到 Swift 的 `Task`。
  - 同步成員可能在任何執行緒被呼叫，包含主執行緒，Swift 的實作不可等待或切換 actor；會阻塞的 I/O 由 Kotlin 在背景 dispatcher 呼叫。
  - Swift 端在實作內接住錯誤並回傳失敗結果，只有自己的 `Task` 被取消時可以拋出 `CancellationError`。
  - Swift 端收到取消後要盡快返回：Kotlin 會等實作結束才繼續。
- **Kotlin 呼叫平台的 `suspend` 成員，取得結果後要寫入前先 `ensureActive()`**：取消之後仍會收到 Swift 回傳的值。
  - 例外由 `:core-model` 的 `callPlatform` 轉成失敗結果，不另寫 `try`：自己沒有被取消卻收到取消例外時也算失敗。
  - 結果一定要記錄的呼叫 (例如建立行事曆事件後要存識別碼)，連同記錄放進同一個 `Effect.Commit`，不呼叫 `ensureActive()`：分開放時，取消會讓事件已建立、識別碼卻沒有存。
- **Swift 要送一串值時，介面宣告一個 `suspend` 成員，參數是 Kotlin 提供、只有 `emit` 的物件**，Swift 送完就返回；Swift 建不出 Kotlin 的 `Flow`。
  - `emit` 在函式返回之前可以從任何執行緒呼叫，返回之後不可再呼叫。
- **給 Swift 的狀態宣告成 `Flow`，並另給一個讀取目前值的函式**，畫面第一次顯示才不必等第一個值。
- **只處理一次的輸出 (例如關閉畫面) 留在 Kotlin，由 Swift 以同步呼叫取走**：取消收集與送出同時發生時，`Channel` 型 `Flow` 會遺失一個值。
  - 通知有輸出的串流也要是有目前值的狀態，重新收集時才不會錯過。
- **會持續執行的物件提供 `close()` 或 `cancel()`**，Swift 在擁有者釋放時呼叫，不只靠 `Task` 取消。
- **照片等二進位內容只傳檔案路徑**，Kotlin 分段讀取；狀態裡只放參照 (例如雜湊與大小)。
- **`iosMain` 使用 Apple 規定要申報原因的 API (檔案時間、磁碟空間等) 時，同步更新 App 的 `PrivacyInfo.xcprivacy`**：共用模組編進 App 的執行檔，沒有自己的隱私清單，漏申報會在上傳後被退件。

## 從 Swift 使用

- **匯出的列舉不可以有名為 `rawValue` 的屬性，保存用的代碼叫 `storedValue`**：Swift Export 替每個列舉產生 `rawValue: Int32`，同名時 App 無法編譯，而 Kotlin 的建置不會發現。
- **交給 Swift 的清單、`Set`、`Map` 與 `Flow` 不以列舉為元素，改放包住它的資料類別** (例如 `OrderStatusOption`)：Swift 端編譯得過，讀取時 App 終止；單一的列舉不受影響。只給 Kotlin 使用的集合標 `@HiddenFromObjC`，違反時介面檢查會失敗。
- **長期存在的 Kotlin 物件要經 `KotlinReference` 才能跨 `Task` 或 actor**：匯出的型別都不是 `Sendable`；data class 與列舉先轉成 App 的型別，不替 Kotlin 型別加 `@unchecked Sendable`。
  - 只包裝設計成可以在任何執行緒使用的物件 (例如 repository)；畫面的 Store 由 `@MainActor` 型別直接持有，不包裝，所以只提供同步函式與 `Flow`：直接持有的物件呼叫 `suspend` 函式時編譯失敗。
  - 函式的參數也收 `KotlinReference`，每次使用時才取 `.object`：以 Kotlin 型別當參數，函式內呼叫它的 `suspend` 函式會編譯失敗。
  - `KotlinReference.object` 維持計算屬性，改成儲存屬性時，以屬性持有它的 `@MainActor` 型別無法呼叫 `async` 函式。
- **每個共用模組宣告一個命名空間別名，名稱是 `Shared<模組名>`** (例如 `SharedData`)，全部放在 App 的 `Core/SharedBridge/SharedNamespaces.swift`，不在各處寫完整路徑：不加開頭時 `Data` 會和 Foundation 的型別相撞。
- **沒有 `await` 的迴圈大量讀取 Kotlin 物件時，每一批包進 `autoreleasepool`**：讀過的物件要等 autorelease pool 清空才釋放。
- **收到的值在 `@MainActor` 上寫進畫面狀態**：`await` 之後只會回到呼叫端原本的 actor，不會自動切到主執行緒。
- **實作 Kotlin 介面的 Swift 類別不靠 `deinit` 的時間點**：要等 Kotlin 回收才會釋放。

## 依賴注入

- **Koin 只出現在 `:bridge`**：其他模組以建構子接收依賴，module 定義都放在 `:bridge`。
  - module 寫成函式，不寫成 `val`：Koin 的單例存在 `Module` 物件裡，重複使用同一個 `Module` 會讓測試環境和全域容器共用單例。
- **Swift 只透過 `SharedEnvironment` 不帶泛型的函式取用物件**：App 用 `initKoin(configuration:bindings:)` 建立一次全域容器，再以 `appSharedEnvironment()` 取用；測試用 `makeSharedEnvironment(configuration:bindings:)` 建立自己的環境，不重設全域容器。
  - 儲存位置與固定時間由 `SharedConfiguration` 傳入，共用模組不自行決定檔案放在哪裡。
  - 測試刪除暫存目錄之前先 `close()`，否則連線還開著。
- **Android 只透過 `AndroidSharedEnvironment` 取用物件，公開介面不出現 Koin 的型別**：App 用 `startSharedKoin(context, configuration, bindings)`，測試用 `makeSharedEnvironment(context, configuration, bindings)`，以 `copy` 換掉 bindings 裡的平台能力。
  - 測試需要共用模組自己建立的物件時，用標示 `@SharedTestingApi` 的函式取出或取代，不讓測試直接操作容器；新增這種入口時一起標示。
- **兩個平台的 `close()` 都呼叫 `closeSharedObjects`**，關閉的步驟只加在那裡。
- **對外提供的型別都要加進 `SharedKoinVerifyTest` 的 `ExposedTypes`**：Koin 的 `verify()` 只檢查建構子參數，沒有列進去的型別漏註冊時測試不會失敗。
- **時間與識別碼一律注入 `Clock` 與 `IdGenerator`**：`Clock.System` 與 `Uuid.random()` 只出現在 `CoreModule.kt`。
  - 識別碼用大寫 UUID，和 Swift 的 `UUID().uuidString` 相同，兩端寫進同一份資料時才比得起來。

## 排版

- **Kotlin 的排版由 ktlint 決定，範圍是整個版本庫**：改完 Kotlin 後在 `shared/` 執行 `./gradlew ktlintFormat`，不手動調整它換行的位置，CI 以 `ktlintCheck` 擋下違規。
  - 規則只在根目錄的 `.editorconfig` 開關，並以註解寫明理由；單一檔案的例外用 `@file:Suppress("ktlint:standard:<規則>")`。
  - `=` 後面的運算式本體不以註解開頭：ktlint 會把註解移到簽名的同一行，改寫在運算式裡面。

## 命名

- **兩個字母的縮寫全部大寫，三個字母以上只大寫第一個**，例如 `AISummaryStore`、`FXStore`、`HttpBackendAIService`；在小寫開頭的名稱最前面時全部小寫，例如 `aiSummary`。這是 Kotlin 官方的規範，和 Android 的風格指南不同，照它寫才和 Swift 端的名稱一致。
  - Swift Export 產生 `sealedType()` 的 case 時只把第一個字母轉成小寫，所以 `AISummaryRequested` 在 Swift 寫成 `.aISummaryRequested`。
  - 相連的縮寫分開算，不合成一個：`LKAISummaryGenerator` 是 `LK` 與 `AI`。
  - `Id` 不算縮寫，寫成 `orderId`；套件名稱全部小寫相連，例如 `aisummary`、`orderdetail`。
  - 對照檔的測試類別由檔名產生，檔名用到新的兩個字母縮寫時，加進 `ParityFixtureSource` 的 `twoLetterAcronyms`。
  - 保存設定用的鍵 `settings.useAiSummary` 不可以跟著改，改了會讀不到使用者原本的設定。

## KDoc

- **每個宣告都要有 KDoc，包含 `private`、`override` 與測試**，`./gradlew checkKDoc` 會擋下缺漏；區域變數、區域函式、`init` 與匿名 `object` 的成員不用寫。
  - 每個參數與型別參數寫 `@param`，主要建構式的 `val`／`var` 寫 `@property`，回傳值不是 `Unit` 時寫 `@return`，例外會離開函式時寫 `@throws`。Kotlin 官方建議少用這些標籤；這裡和 iOS 端的寫法一致，也才能自動檢查。
  - 有兩種缺漏檢查不出來，要自己確認：運算式本體沒有寫回傳型別時的 `@return`，以及 `@throws`。
  - 測試函式只寫一句，以「驗證」開頭，不寫標籤。
- **寫簽名看不出來的事**：單位、範圍、排序、空值的意思與失敗的條件，不重複名稱已經說明的內容。

## 測試

- 兩個平台都要成立的行為寫在 `commonTest`；Koin 的 `verify()` 只能在 JVM 執行，放 `androidHostTest`。
- **`:data` 的 `commonTest` 也在 Android 裝置上執行**，只在裝置上成立的行為放 `androidDeviceTest`：電腦上的測試用 JDBC，不會用到 Android 的驅動與系統內建的 SQLite。
  - 改到 `.sq`、`.sqm`、`AndroidDriverFactory` 或照片檔案的操作時，在 API 36 與最新版的模擬器各跑一次 `./gradlew :data:connectedAndroidDeviceTest`；CI 只編譯它，不執行。
  - `commonTest` 要自己建立資料庫時用 `fileDriverFactory()` 或 `memoryDriverFactory()`，不直接使用平台的驅動；`androidHostTest` 與 `androidDeviceTest` 各有一份實作。
  - 測試不假設資料庫裡只有自己的資料表：Android 會另外建立 `android_metadata`。
- **讀取對照檔的模組套用 `buyledger.parity-fixtures` 外掛**，載入與比對的程式共用 `parity-support/`，不在模組裡另寫一份。
  - Android 的名稱排序由 App 實作，共用模組在 Android 的對照測試改用只支援英數名稱的 `NaturalAsciiCollator`，正式程式不可使用它。
- 測試命名與結構比照 iOS：`方法_情境_預期結果`，本體分 Given / When / Then。
