# 決策與審查紀錄

代替使用者做的決定與審查結果。使用者確認過的項目另外註明。

## 開工檢查 (2026-12-26)

`14` 的程式先在分支上完成，當時的進場條件 (`13` 已封存、feature branch 已併回 `main`、iOS 3.0.0 的送審結果) 還沒有成立。條件之後由使用者改變，結果見「在 iOS 送審前合併」。

1.2、2.1、2.2、3.2、3.3 與 4.1 的內容都已完成，驗證結果寫在本檔對應的段落。它們直接或間接依賴 1.1，所以等 1.1 成立後才一起勾選 (主對話代選)；未採用先勾選：`tasks.md` 會顯示後面的工作做完、進場條件卻還沒成立。

### 已經可以確認的項目 (1.1)

- Store 清單：`:bridge` 的 `Koin.build<X>Store` 有 19 個，和 design 相同：AISummary、AppSession、CampaignDetail、CampaignEditForm、CampaignList、Customers、Dashboard、FeeItemManagement、FX、Insights、LookupManagement、OrderDetail、OrderEdit、OrderList、OrderMerge、OrderSourceManagement、PaymentMethodManagement、Quote、Settings。
- `05` 之後的 SQL：沒有新增 `.sqm`；`.sq` 新增的是單筆查詢、`INSERT OR IGNORE`、`total_changes()` 與子查詢計數，都是 SQLite 3.30 就有的語法。dialect 仍是 `sqlite-3-30-dialect`，沒有放寬。

### LeoKit 的版本與主題對應 (1.2)

- 座標 `io.github.leoho0722:leokit:0.3.0`，從 Maven Central 取得。
- 2026-12-26 用空的 `GRADLE_USER_HOME`、沒有任何套件庫帳號的環境執行 `:app:assembleDebug :app:assembleRelease :app:checkReleaseModules`，8 分 19 秒成功；LeoKit 的 `.pom` 與 `.aar` 都下載到這個空的快取。debug APK 53.4 MB，未簽署的 release APK 6.0 MB。這次建置還沒有 LKAIKit。
- `LKTheme` 把 `colors.toMaterialColorScheme()` 與 `typography.toMaterialTypography()` 交給內層的 `MaterialTheme`，直接使用的 Material 元件會用到 LeoKit 的顏色與字級；深色由 `LeoKitThemeTest` 驗證。

### 八項開工前的審查項目 (1.3)

測試類別以實際的名稱為準，和 tasks.md 的建議名稱不同時看這張表。

| 項目 | 採用的方案 | 未採用的做法與理由 | design 段落 | 測試 |
| --- | --- | --- | --- | --- |
| 移開資料庫 | `:data` 的 `moveLedgerAside`，由 `LedgerReset` 與 `AndroidLaunchPreparer` 共用；匯出已移除 | `:app` 另寫一份：兩邊對中斷的處理會不同 | 資料庫毀損不自動刪除 | `LedgerMoveAsideTest`、`LedgerMoveAsideFailureTest`、`AndroidLaunchPreparerTest` |
| 呈現項目的 Store 由誰持有 | sheet 與對話框也是返回堆疊的 entry，由 `OverlaySceneStrategy` 顯示；每個分頁各自裝飾自己的 entry | 放在返回堆疊之外：關閉時機與輸出沒有依據 | Store 的持有方式與 Navigation 3 | `StoreLifecycleTest`、`StoreViewModelTest`、`TabNavigationTest` |
| 需要 Activity 的能力 | `ActivityBridge` 保存等待中的請求，旋轉後接到新的 Activity，Activity 結束時回報取消 | 綁定直接持有 Activity：旋轉後會用到已經結束的 Activity | 需要 Activity 的能力經 `ActivityBridge` | `ActivityBridgeTest`、`ActivityResultRequestTest` |
| 資料層的情境程式 | 放在 `:data` 的 Android device test，直接執行 commonTest | 抽成測試支援模組：要公開只給測試用的型別 | 建置版本的單一來源與 Android 上的資料層驗證 | `:data:connectedAndroidDeviceTest` |
| CI 也建 AAB | `android` job 另跑 `:app:checkPlayBundle`，它會先建出 AAB 再檢查內容 | 只建 APK：上傳的產物要等發佈當天才第一次建置 | CI 加不簽章的 release 建置 | PR 的 CI：整個 `android` job 13 分 18 秒，時限 30 分鐘 |
| 文字輸入欄位 | 欄位自己保存文字、游標與組字，每次改變立刻送出完整的文字；只有別處改變或 Store 調整過的文字才取代它 | 送出意圖後立刻讀回 Store 的文字：取得焦點時不能決定游標的位置，較晚送達的舊狀態會蓋掉組字。`TextFieldState` 加 `snapshotFlow`：晚一次派送，立刻離開可能掉字 | Store 的持有方式與 Navigation 3 | `FieldInputStateTest`、`BLTextFieldTest`、`BLSearchFieldTest`、`TextBindingAlternativesTest`、`OrderEditInputTest`；以 Gboard 的注音鍵盤逐鍵輸入、選字與刪除都正常 (`15` 的 `decisions.md`「自動測試與建置」的手動檢查) |
| 幣別主檔的更新時機 | `AppSessionStore` 在主內容可以使用之後要求一次 | 兩個平台各寫一份：時機會不同 | 幣別清單由 `AppSessionStore` 要求更新 | `AppSessionLaunchTest` |
| `:debug-support` 支援 Android | 模組加上 Android target，只給 Debug 與測試使用 | Android 另寫種子：兩個平台的測試資料會不同 | CI 加不簽章的 release 建置 | `checkModuleLayers`、`:app:checkReleaseModules` |

### 平台綁定和 design 不同的地方 (2.3)

發放的憑證、自填金鑰的保存與後端服務還沒有綁定：`BackendAIService` 要等 `03`、保存自填金鑰的 `SecureCredentialStorage` 要等 `13` 的 4.1 提供介面，在那之前 AI 摘要沿用內建金鑰的讀取方式，Android 沒有內建金鑰，所以回報沒有設定金鑰。`15` 接上後端時一起換掉。

### 函式庫的版本 (3.1)

| 函式庫 | 版本 | 選用依據 |
| --- | --- | --- |
| Compose BOM | 2026.09.00 | 和 LeoKit 0.3.0 編譯時相同；2026-12-26 查到的最新穩定版是 2026.12.00，等 LeoKit 升級時一起換 |
| Navigation 3 (`navigation3-runtime`、`navigation3-ui`) | 1.2.2 | 最新的穩定版；裝飾 entry 的寫法依官方文件的多堆疊範例 |
| Lifecycle (含 `lifecycle-viewmodel-navigation3`) | 2.11.1 | 最新的穩定版 |
| AppCompat | 1.8.0 | 最新的穩定版；Android 12 的個別 App 語言需要 |
| DataStore Preferences | 1.3.0 | 最新的穩定版 |
| LeoKit | 0.3.0 | 使用者決定從 Maven Central 取得 |

最新與否以 2026-12-26 的 Google Maven 為準。版本集中在 `apps/android/gradle/app.versions.toml`；Kotlin、AGP、coroutines 與 SQLDelight 讀 `shared/` 的版本目錄。

### 乾淨環境的建置 (1.2、3.1，2026-12-27)

以空的 `GRADLE_USER_HOME` 與沒有建置產物的工作目錄執行 `:app:assembleDebug :app:assembleRelease`，沒有設定任何 Gradle 屬性：`BUILD SUCCESSFUL in 4m 57s`，254 個工作執行 248 個。`:app:dependencyInsight --configuration releaseRuntimeClasspath --dependency leokit` 解析到 `io.github.leoho0722:leokit:0.3.0`，`.aar`、`.pom` 與 `.module` 都由 Maven Central 下載。

### 突變檢查 (2.3、3.1、2026-12-26)

故意改壞一處，確認對應的檢查會失敗，再還原並確認通過。每一項都抓到：

| 改壞的地方 | 失敗的檢查與訊息 |
| --- | --- |
| `androidPlatformModule` 拿掉 `NameCollator` 的註冊 | `AndroidEntryPointsTest.makeSharedEnvironment_交來平台功能_容器取得同一個實作`：`NoDefinitionFoundException` |
| `makePlatformBindings` 少交 `storeFaultReporter` | `:app:compileDebugKotlin`：`No value passed for parameter 'storeFaultReporter'` |
| `shared/` 的 Gradle wrapper 改成另一個版本 | `checkBuildVersions`：列出 `apps/android` 與 `shared` 各自的版本 |
| `shared/` 執行 Gradle 的 JDK 改成另一個版本 | `checkBuildVersions`：列出兩邊的 JDK 版本 |
| `:app` 以 `implementation` 依賴 `:debug-support` | `:app:checkReleaseModules`：release 不可以包含這個模組 |

### 備份與還原的實測 (4.1、4.2、2026-12-26)

種子帳本有 5 張照片，另外在 `LedgerMovedAside/` 放 64 KB 的資料庫與 30 MB 的檔案。每次都移除再重新安裝，前後各取出 `files/` 與 `no_backup/`，比對 23 張資料表的 `.dump` 雜湊與每個檔案的 SHA-256。

| 情境 (Android 37) | 備份的結果 | 重新安裝之後 |
| --- | --- | --- |
| 雲端備份 (本機傳輸，加密參數) | `Success`，30 MB 的移開檔案沒有造成超過配額 | 23 張資料表相同；`OrderPhotos/` 與 `LedgerMovedAside/` 不存在；紀錄檔只有還原時間；開啟 App 先說明訂單照片沒有還原 |
| 裝置直傳 (`D2dTransport`，指定還原 `D2D` 資料組) | `Success` | 23 張資料表、5 張照片、移開的資料庫與 30 MB 檔案的 SHA-256 都相同；紀錄檔只有還原時間，沒有雲端備份的時間；開啟 App 直接進入總覽 |
| 雲端備份成功一次後毀損 (第 2 頁起覆寫 32 KB) | `Transport rejected package`，紀錄檔寫下中止時間 | 沒有任何資料：本機傳輸在中止時刪除上一份，符合預期 |
| 毀損時裝置直傳 | `Transport rejected package`，紀錄檔寫下中止時間 | 新裝置沒有任何資料，和第一次安裝相同 |
| 備份期間開啟 App (6 次備份、48 次開啟) | 6 次都是 `Success` | 沒有閃退 |

| 情境 (Android 12) | 備份的結果 | 重新安裝之後 |
| --- | --- | --- |
| 雲端備份 (本機傳輸，加密參數) | `Success` | 23 張資料表相同；`OrderPhotos/` 與 `LedgerMovedAside/` 不存在；紀錄檔只有還原時間；開啟 App 先說明訂單照片沒有還原 |
| 裝置直傳 (本機傳輸標成直傳的資料組，2026-12-27) | `Success` | 23 張資料表、5 張照片與移開的資料庫的 SHA-256 都相同 |
| 雲端備份成功一次後毀損 | `Transport rejected package` | 沒有任何資料，開啟 App 是第一次使用的畫面 |
| 毀損時裝置直傳 | `Transport rejected package` | 新裝置沒有任何資料 |
| 備份期間開啟 App (6 次備份、48 次開啟) | 6 次都是 `Success` | 沒有閃退 |

- **官方的 `test_d2d.sh` 不能代表換機**：它靠重新安裝時的自動還原，系統這時套用雲端備份的排除規則 (AOSP `FullRestoreEngine` 只在還原的資料組是直傳、而且由還原工作指定時才套用直傳規則)，照片只剩下第一張。改以 `bmgr restore` 指定資料組，design、tasks 與 README 已改。決策來源：主對話依 AOSP 原始碼與實測代選。
- **毀損時直傳得到空的新裝置**：符合 design 的「不交出任何檔案」。替代做法是照樣傳送毀損的檔案，讓使用者在新裝置處理；沒有採用，因為舊裝置上的檔案仍在，而且 App 會在舊裝置顯示資料庫不能使用的畫面。這一項已在 2026-12-27 告知使用者 (4.2)。
- Android 12 的映像沒有登入帳號，Google 的傳輸不列出直傳的資料組，所以改用本機傳輸 (`is_device_transfer=true`)，再以 `bmgr restore` 指定資料組。
- 還沒做：登入 Google 帳號後以 Google Play 服務的傳輸做一次中止 (要使用者登入)。

## 移除備份、還原與匯出的畫面 (2026-12-27)

使用者決定：Android 3.0.0 不包含「備份、還原、匯出」功能；系統的自動備份保留，App 的畫面不提它。實作時確定的範圍：

| 項目 | 處理 | 理由 | 替代做法 | 決策來源 |
| --- | --- | --- | --- | --- |
| 第一次開啟的說明、還原後照片遺失的提示、設定頁的備份區段 | 移除 | 內容都在說明系統備份 | 只保留照片的提示：使用者仍會看到備份的說明 | 使用者 |
| 備份的紀錄 (開始、完成、中止、超過配額、還原) | 移除，連同可注入的時鐘與紀錄檔 | 沒有畫面讀取 | 保留給之後的功能用：沒有使用處的程式沒有人會維護 | 主對話代選 |
| 匯出移開的帳本 | 移除入口與寫出 ZIP 的程式 | 使用者決定不提供匯出 | 只留在資料庫失敗畫面：仍是匯出功能 | 使用者 |
| 移開帳本 | 保留；文字改成和 iOS 相同，只說檔案會改名保留、不會刪除 | 帳本不能使用時要有辦法繼續記帳；沒有匯出，不能承諾可以取回 | 一併移除：毀損後 App 不能使用 | 主對話代選 |
| 資料庫毀損時的說明 | 不再建議解除安裝後還原 | 不提系統備份；解除安裝也會刪除裝置上的原檔 | 保留說明：和使用者的決定不符 | 主對話代選 |
| 備份前檢查資料庫、毀損時中止、雲端備份的加密條件與排除照片 | 不變 | 系統備份保留，仍要避免毀損的檔案取代好的備份 | 移除自訂的 `BackupAgent`：毀損的檔案會被備份 | 主對話代選 |
| `countMissingPhotos` | 移除 | 只給還原後的提示使用 | 保留：沒有使用處 | 主對話代選 |

- 下面各表的 B3、B4、B7、B8、N5、N6、X1-1、X2-2、X2-7 與 X2-8 因此不再適用；X1-8、Y1 至 Y5 仍然有效，其中提到匯出的部分除外。「備份與還原的實測」提到的紀錄檔與說明是移除之前的版本，備份與還原的結果本身不受影響。
- 毀損時換手機，裝置直傳會得到空的新裝置 (Android 37 實測)；舊裝置上的檔案仍在，App 會在舊裝置說明帳本不能使用。使用者若已經清除舊裝置，資料就找不回來；這一點已在 2026-12-27 告知使用者。

## 先行部分：專案骨架 (2026-12-25)

這一部分不依賴 `11` 至 `13`，先在自己的分支撰寫；合併仍等 task 1.1 的條件成立。撰寫時由實作的子代理選定，由主對話核對後採用；實測結果以各提交的審查為準。

| 編號 | 項目 | 決定 | 理由 | 替代做法 | 決策來源 |
| --- | --- | --- | --- | --- | --- |
| A1 | 名稱排序 | `IcuNameCollator` 依語言保存一份凍結的規則，語言改變時換掉；規則視為相同時依字碼排序 | 只有兩個字串完全相同時才回傳相同，清單的順序不會不固定 | 每次比較都建立規則：清單排序太慢 | 實作者選定，主對話採用 |
| A2 | App 語言的來源 | Android 12 讀 AppCompat，Android 13 以上讀 application context | Android 12 的 AppCompat 只把語言套用在 Activity；Android 13 以上避免每次比較都跨行程呼叫 | 兩個版本都讀 AppCompat：每次比較都跨行程 | 實作者選定，主對話採用 |
| A3 | 週起始日 | 用 `java.util.Calendar` | 不必為一個值加 `androidx.core` | 用 `androidx.core` 的地區偏好：之後畫面需要時再換 | 實作者選定，主對話採用 |
| A4 | 共用容器重複建立 | 丟出錯誤，Release 也一樣 | 代表程式寫錯，兩份容器會各自寫同一個資料庫 | 照 iOS 只在 Debug 檢查：Release 會悄悄出現兩份 | 實作者選定，主對話採用 |
| A5 | 還沒實作的行事曆與驗證 | 行事曆權限回報「受限制」，驗證一律失敗 | 畫面不會詢問做不到的權限；驗證不會被當成通過 | 丟出未實作的錯誤：開啟畫面就會當掉 | 實作者選定，主對話採用 |
| A6 | 雲端備份 | 先設 `allowBackup="false"`，備份規則寫好 (4.2) 再開 | 沒有規則時會備份到不完整的資料庫；Android 12 以上這個設定不會關掉裝置之間的轉移 | 先開啟：還原後可能讀到只有一半的檔案 | 實作者選定，主對話採用；B1 至 B8 完成後改為開啟 |
| A7 | CI 的分工 | `android` job 不重跑 `checkModuleLayers`，由同樣條件觸發的 `shared-tests` job 執行 | 同一個檢查不用跑兩次；本機的 `./gradlew check` 仍會執行 | 兩個 job 都跑 | 實作者選定，主對話採用 |
| A8 | `close()` 的步驟在兩個平台各寫一次 | 先保留，`15` 開始前再看能不能收進 `commonMain` | 現在收會改到 iOS 正在使用的關閉順序 | 立刻收斂：和 `12` 改同一批檔案 | 主對話代選；已由 X3-4 取代 |
| B1 | 備份前的檢查用哪一種連線 | 先唯讀執行 `quick_check`，通過後才以可寫的連線 checkpoint | 可寫的連線關閉時會併入 WAL，毀損的檔案會被改動 | 同一條連線：WAL 有內容時資料庫檔的 SHA-256 會變 | 實作者選定，主對話採用 |
| B2 | 檢查放在哪一次呼叫 | 系統每次備份呼叫 `onFullBackup` 兩次，檢查放在第一次 (只計算大小) | 第一次丟出例外時大小是 0，傳輸端會拒絕；第二次才丟出時，系統會把空的備份回報為成功，可能取代好的備份 | 放在第二次或兩次都檢查：前者有上述問題，後者多讀一次整個檔案 | 實作者依 AOSP 原始碼選定，主對話採用 |
| B3 | 沒有加密的雲端備份 | 不記錄開始與完成 | 規則要求加密，系統不會交出任何檔案 | 照記：沒有螢幕鎖的裝置會顯示備份過 | 實作者選定，主對話採用 |
| B4 | 裝置直傳超過上限 | 不記錄 | 設定頁的狀態只描述雲端備份 | 照記：會誤顯示雲端備份已停止 | 實作者選定，主對話採用 |
| B5 | 裝置直傳時資料庫毀損 | 一樣中止並記錄 | 規格沒有排除直傳；毀損的檔案轉移過去也不能使用 | 只在雲端備份時中止 | 實作者選定，主對話採用；新裝置得到什麼由 4.2 實測後回報使用者 |
| B6 | 毀損以外的原因讓檢查做不完 | 丟出原本的例外，不記成毀損 | 不能確認完整就不取代好的備份，也不誤報毀損 | 照常備份 | 實作者選定，主對話採用 |
| B7 | 紀錄寫不進去 | 只寫 log，不影響備份 | 空間不足時不該因此沒有備份 | 中止備份 | 實作者選定，主對話採用 |
| B8 | 紀錄檔的原子寫入 | `java.nio` 改名加上 `fsync` | `android.util.AtomicFile` 不能在 JVM 測試執行 | 只在裝置上測試 | 實作者選定，主對話採用 |

## 共用模組與 iOS 的部分 (2026-12-25)

| 編號 | 項目 | 決定 | 理由 | 替代做法 | 決策來源 |
| --- | --- | --- | --- | --- | --- |
| K1 | 移開資料庫的共用函式 | `:data` 的 `moveLedgerAside`，一般函式而不是 `DatabaseHandle` 的擴充 | 擴充函式會被 `checkModuleLayers` 當成帳本的寫入而要求登記 | 讓 `:migration` 支援 Android：只為一個函式多編譯整個模組 | 實作者選定，主對話採用 |
| K2 | 讀取照片檔的兩種需求 | 新增 `fetchPhotoFiles` 給要整組檔案的呼叫者，`fetchOrderPhotos` 改成列出每一列並標記遺失 | 寫回與比對仍要「少一張就失敗」 | 用參數切換：回傳型別得同時表示兩種結果 | 實作者選定，主對話採用 |
| K3 | 檔案大小不符 | 視為遺失，不重算雜湊 | 和原本的判斷相同，列出照片不會變慢 | 每次重算雜湊 | 實作者選定，主對話採用 |
| K4 | 遺失的數量 | 以資料列計算，同一張照片被多筆訂單引用時各算一次 | 和「哪些訂單有遺失的照片」一致 | 以不重複的檔案計算 | 實作者選定，主對話採用 |
| K5 | 設定頁的舊版資料 | `makeSettingsStore` 固定傳 `ABSENT` | Android 沒有舊版資料 | 由 `:app` 傳入 | 實作者選定，主對話採用 |
| K6 | 照片檢視的說明 | 用系統的 `ContentUnavailableView`，朗讀成一個元素 | 深淺色與大字級由系統處理 | 自行排列圖示與文字 | 實作者選定，主對話採用 |
| K7 | 在裝置上驗證資料層 | `:data` 的 Android device test 直接執行 commonTest | 情境程式只有一份 | 抽成測試支援模組：要公開只給測試用的型別 | 實作者選定，主對話採用 |
| K8 | `AppDependencies` 與 `StoreRuntime` 的建立 | App 的平台綁定可以使用 `LedgerAssemblyApi`，寫進它的說明與 `shared/CLAUDE.md` | `StoreRuntime` 的主執行緒由平台決定，只能在平台綁定建立 | 由 `:bridge` 建立：要把 Android 的 Looper 帶進共用模組 | 主對話代選；已由 X3-2 取代，iOS 的主執行緒判斷本來就在共用模組 |

## 導覽與畫面的部分 (2026-12-25)

| 編號 | 項目 | 決定 | 理由 | 替代做法 | 決策來源 |
| --- | --- | --- | --- | --- | --- |
| N1 | 已經移開但建立空的帳本失敗 | 保留紀錄檔，只提供重試 | 沒有帳本可以移開，下次啟動也要接著做 | 仍顯示移開：會再移開一次 | 實作者選定，主對話採用；處理不變，範圍依 X1-10 擴大到改名成功但同步失敗 |
| N2 | 還原備份的說明何時顯示 | 毀損與版本較新時都顯示；建立失敗時不顯示 | 前兩者仍可還原，後者沒有東西可還原 | 只在毀損時顯示 | 實作者選定，主對話採用；已由 X1-1 取代，版本較新時不再顯示 |
| N3 | 寫入失敗通知的元件 | Material 的 `AlertDialog` 套 LeoKit 的顏色與字級 | `LKDialog` 固定有兩個按鈕 | 等 LeoKit 支援單一按鈕 | 實作者選定，主對話採用 |
| N4 | 需要重開 App 的文字 | Android 另寫一句 | iOS 的說法不適用 | 沿用 iOS | 實作者選定，主對話採用 |
| N5 | 匯出的狀態 | 整個行程一份 | 旋轉或關閉 sheet 時匯出不中斷 | 跟著畫面 | 實作者選定，主對話採用 |
| N6 | 匯出的入口 | 資料庫失敗畫面，以及客戶名單的頁尾 | 現在只有這個分頁，標題列不放少用的功能 | `15` 有設定頁後搬過去 | 實作者選定，主對話採用；要不要提供匯出由使用者確認 |
| N7 | 客戶列 | 自己排版，不用 `LKListRow` | 它沒有放頭像的位置 | 請 LeoKit 增加 | 實作者選定，主對話採用 |
| N8 | 還沒有畫面的目的地 | 11 種都忽略，只記錄型別名稱 | 名稱與編號不寫進 log | 無 | 實作者選定，主對話採用 |

## 審查後的修正 (2026-12-25)

審查發現的修正分成三部分進行：X1 是帳本、啟動與備份，X2 是檔案挑選器、匯出與導覽，X3 是和共用模組的銜接。

| 編號 | 項目 | 決定 | 理由 | 替代做法 | 決策來源 |
| --- | --- | --- | --- | --- | --- |
| X1-1 | 還原備份的說明何時顯示 (取代 N2) | 只在確定毀損時顯示 | 重新安裝會刪除裝置上的帳本；版本較新時檔案是好的，更新 App 就能開啟 | 版本較新時也顯示：使用者可能白白失去最近的資料 | 實作者選定，主對話採用 |
| X1-2 | 資料庫檔沒有內容的條件 | schema 版本是 0 而且有照片就算，不看有沒有資料表 | 照片在 schema 提交後才會有，版本 0 加照片一定不正常 | 只認 0 位元組或沒有任何資料表：只剩部分資料表時仍會建立新帳本 | 實作者選定，主對話採用 |
| X1-3 | 0 位元組的檔案加上有內容的 `-wal` | 也算沒有內容 | 建立途中不會出現；開啟它會讓 SQLite 刪掉 `-wal` | 只看照片：沒有照片的帳本會失去 `-wal` 裡的訂單 | 實作者選定，主對話採用 |
| X1-4 | `quickCheck` 與 `checkIntegrity` 並存 | 保留 `quickCheck` 給 iOS，另加 `checkIntegrity` | iOS 的行為與 Swift 介面不改變 | 直接改 `QuickCheckResult`：Swift 介面會變 | 實作者選定，主對話採用；已由 X1-4b 取代 |
| X1-5 | 版本正確但缺少資料表 | 算這次開不起來 | SQLite 沒有回報毀損；重試不成功仍可移開 | 算毀損：會建議解除安裝，但沒有證據 | 實作者選定，主對話採用 |
| X1-6 | 備份或還原期間開啟 App (行程只有基底 `Application`) | 結束 Activity，不終止行程 | 系統在工作結束後會自己終止這個行程 | 終止行程：會中斷備份，或留下只還原一部分的檔案 | 實作者選定，主對話採用 |
| X1-7 | 移開沒有開始而改選重試 | 取消移開；刪不掉紀錄時不開啟帳本 | 否則下次啟動會移走正在使用的帳本 | 保留紀錄：使用者繼續記帳後，帳本被移走 | 實作者選定，主對話採用 |
| X1-8 | 移開沒有開始而直接關閉 App | 下次啟動仍接著移開 | 使用者已經確認，spec 也這樣規定 | 每次重新詢問 | 實作者選定，主對話採用 |
| X1-9 | 重試後原因不同 | 只說明新的原因，不加失敗文字 | 新的說明已經告訴使用者發生什麼 | 兩個都顯示 | 實作者選定，主對話採用 |
| X1-10 | 改名成功但同步失敗 (擴大 N1) | 回傳 `DATABASE_NOT_CREATED`，只提供重試 | 帳本已經不在原位，說「沒有移開」不正確；重做會再同步一次 | 新增第四種結果：畫面與處置都相同 | 實作者選定，主對話採用 |
| X1-11 | 失敗文字的位置 | 標題下方一處 | 重試與移開共用；重建畫面後一定看得到 | 每個按鈕旁各一處 | 實作者選定，主對話採用 |
| X1-12 | 打不開但沒有毀損時的選項 | 先提供重試，移開放在後面，不建議解除安裝 | 空間不足或讀寫錯誤時帳本是好的；一直打不開時仍要有出口 | 維持只給移開：使用者可能刪掉完好的帳本 | 主對話依程式碼審查建議決定 |
| X1-4b | 移除 `quickCheck` (取代 X1-4) | 兩個平台都用 `checkIntegrity` | 兩個方法跑同一個檢查，iOS 只看是否通過，合併後結果相同 | 繼續並存：同一件事有兩個名稱 | PR #78 的審查提出，主對話採用 |
| X2-1 | 避免收到舊的結果 | 名稱固定，第一次註冊時丟棄當下送達的結果 | 行程終止後，新的行程要知道名稱才接得到選好的檔案 | 每次不同的名稱：接不到孤立的結果，舊結果也會一直留在保存的狀態裡 | 實作者選定，主對話採用 |
| X2-2 | 行程終止後才送達的位置 | 接著寫進選好的檔案 | 使用者已經選好位置，直接完成最符合預期 | 刪掉空檔並顯示失敗：使用者要重做一次 | 實作者選定，主對話採用 |
| X2-3 | 從頭開啟畫面時等待中的要求 | 以取消收尾 | 新的 Activity 收不到原本 Activity 的結果，不收尾會一直顯示匯出中 | 設定逾時：使用者可能真的選很久 | 實作者選定，主對話採用 |
| X2-4 | 對話框的 strategy | 和 sheet 共用 `OverlaySceneStrategy`，不用 Navigation 3 的 `DialogSceneStrategy` | 官方的只能移除最上層，分不出是哪一層要關閉 | 保留官方的，在 `onBack` 判斷：拿不到是哪一層提出的 | 實作者選定，主對話採用 |
| X2-5 | scene 怎麼知道自己是哪一層 | 以 metadata 帶分頁與編號 | 編號只在分頁內不重複；切換分頁後才收到通知也不會移錯 | 解析 `contentKey` 字串，或用目前的分頁：前者依賴字串格式，後者會移錯分頁 | 實作者選定，主對話採用 |
| X2-6 | 不重複推入相同的畫面 | 放在 `TabBackStack.push` | 所有畫面都適用，不必每個 Coordinator 各寫一次 | 按鈕各自防止連點：容易漏 | 實作者選定，主對話採用 |
| X2-7 | 何時清除匯出的結果 | sheet 從返回堆疊移除時 (`ViewModel.onCleared`) | 旋轉不會清除，每一種關閉方式都會 | `DisposableEffect`：旋轉時也會清除 | 實作者選定，主對話採用 |
| X2-8 | `refreshMovedAside()` 的範圍 | 重新讀取，也清除之前的結果 | 內容已經多了一份，「已匯出」不再正確 | 只重新讀取：使用者會以為新移開的那份也匯出了 | 實作者選定，主對話採用 |
| X2-9 | 怎麼看出重複關閉 | 測試以堆疊計算 `close()` 的次數 | Store 沒有其他可以觀察的結果 | 在共用的 Store 加計數：為了測試改正式程式 | 實作者選定，主對話採用 |
| X2-10 | 時區在哪裡收集 | `BuyLedgerApp` 收集一次，往下傳 `ZoneId` | 失敗畫面也要用；Route 與預覽只需要一個值 | 每個 Route 各收 `StateFlow`：每個畫面都要記得收集 | 實作者選定，主對話採用 |
| X3-1 | Android 平台綁定的入口 | `:bridge` 公開 `AndroidPlatformBindings`，每個能力一個具名參數，`:app` 不依賴 Koin | 少一個能力就不能編譯；另列清單的檢查要靠人同步，`verify()` 也分不出同型別的兩個實例 | 保留 `List<Module>`，另外公開必要能力的清單：`:app` 仍能覆寫容器的任何型別 | 架構審查建議，主對話採用；形狀由實作者選定 |
| X3-2 | `StoreRuntime` 的建立 (取代 K8) | `:presentation` androidMain 的 `makeStoreRuntime`，由 `:bridge` 註冊 | iOS 已經這樣做；`:app` 不再需要 `LedgerAssemblyApi` 的例外 | 把 `@OptIn` 縮到一個私有函式：例外仍在 | 架構審查建議，主對話採用 |
| X3-3 | `kotlinx-coroutines-android` 的位置 | `:presentation` 的 androidMain 自己宣告；`:app` 直接使用協程，所以也依賴 | `makeStoreRuntime` 需要它提供的 `Dispatchers.Main`；CI 不啟動 App，只由 `:app` 提供時，被移除也不會有檢查失敗 | 只由 `:app` 依賴：實作者原本的選擇，架構複查指出沒有檢查會發現 | 架構複查建議，主對話採用 |
| X3-4 | 兩個平台的 `close()` (取代 A8) | commonMain 的 `closeSharedObjects()`，不受取消影響 | Android 原本會被取消打斷，逾時後目錄被刪除時連線還開著 | 只在 Android 補上：下次還會不同 | 架構審查建議，主對話採用 |
| X3-5 | 時區改變的通知 | application context 登記 `ACTION_TIMEZONE_CHANGED`，值讀 `EXTRA_TIMEZONE` | App 在前景時也會收到；行程被快取時由系統補送 | 回到前景時重讀：前景中的更改看不到 | 實作者選定，主對話採用 |
| X3-6 | 時區改變的事件 | 本 change 就實作 `AppEnvironmentEvents` 的這一部分 | 只有畫面的日期更新、統計的分日與分月不更新，兩者會對不上 | 等 `15` 一起做：中間的版本會不一致 | 實作者選定，主對話採用 |
| X3-7 | 測試取出與取代共用物件的方式 | `ledgerAccess()` 取出、`copy`、`replaceLedgerAccess()` 取代，標示 `@SharedTestingApi` | 和 bindings 的 `copy` 是同一種寫法；測試不必認得 Koin 的註冊方式 | 開放任意的 Koin 模組：正式程式也拿得到 | 實作者選定，主對話採用 |
| X3-8 | `:app` 掃描測試的範圍 | 合併成 `SourceRulesTest`，除了架構審查的四條，另加檔案位置、時區、`ui/` 的 `AppDependencies` 與 `SharedTestingApi` | 這幾項也是放錯地方仍能編譯、只靠文字的規則 | 保留兩個掃描測試：同一種檢查有兩份寫法 | 實作者選定，主對話採用 |
| X3-9 | 擋下 `:debug-support` 進入 release | Gradle 任務檢查依賴圖，接進 `preReleaseBuild` | R8 的檢查在方法被 inline 時看不出來；它也會刪掉沒用到的依賴，看不出設定錯誤 | R8 的 `-checkdiscard` | 實作者選定，主對話採用 |
| X3-10 | 前幾名客戶 | 放在共用的 `Loaded`，是計算屬性 | 建構子不變，Swift 與測試的建立方式不用改，內容也不會和清單不同 | 建構子多一個參數：兩份內容可能不一致 | 實作者選定，主對話採用 |
| X3-11 | `makePlatformBindings` 還用不到的參數 | `activityBridge` 與 `directories` 先收下，以 `@Suppress("UNUSED_PARAMETER")` 標明 | 需要 Activity 或檔案的能力加入後不必改簽章與測試工具 | 用到時再加：測試工具與裝置測試要再改一次 | 實作者選定，主對話採用 |
| Y1 | 資料庫檔案不見了，但照片或 `-wal` 還在 | 和沒有內容的檔案相同：不建立新帳本，顯示毀損，備份也中止 | 新安裝與雲端還原都不會有照片；建立新帳本會讓照片在期限後被清掉，備份也會以空的內容取代雲端那一份 | 當成第一次啟動：資料會在沒有提示的情況下遺失 | 主對話依複查建議決定 |
| Y2 | 移開沒有開始時的說明 | 說明下次開啟會接著移開，可以重試時另外說明重試會保留原本的帳本 | 「重試」和「重新開啟 App」的結果相反，不說明時看起來像遺失資料 | 重新開啟時再詢問一次：使用者已經確認過，且和 X1-8 不一致 | 主對話依複查建議決定 |
| Y3 | 取消移開時刪除紀錄 | 刪除後同步所在的目錄，沒有寫進儲存裝置時視為沒有刪除 | 斷電後紀錄重新出現時，下次啟動會移走正在使用的帳本 | 只刪除檔案 | 主對話依複查建議決定 |
| Y4 | 進度與結果的朗讀 | `AnnouncedBanner` 以窗格標題通知，匯出與失敗畫面共用；失敗畫面每次執行處置都換一個 | `LKBanner` 的即時區域在第一次出現時不會朗讀；很快就再次失敗時，畫面不會經過執行中的狀態 | 修改 LeoKit：要等新版本，之後再向 LeoKit 提出 | 主對話依複查建議決定 |
| Y5 | 共用容器入口的守門 | `makeSharedEnvironment` 標示 `@SharedTestingApi`；`SourceRules` 限定容器、App 層級的 Store、現在時間與語言的使用位置 | 放錯地方也能編譯，正式環境照常運作，只有測試會拿到錯的物件 | 只寫在 `CLAUDE.md` | 架構複查建議，主對話採用 |
| Y6 | 備份前後怎麼比對帳本 | 取出兩份資料庫，以 `sqlite3` 的 `.sha3sum` 比對每張表的內容，照片另比對檔名的雜湊；規格、design 與 task 4.2 改成這個說法 | 還原之後、App 開啟之前就能比，不會混進 App 開啟時的修復；涵蓋每張表，比資料集檢查碼的範圍大 | 用 App 計算資料集檢查碼：要先開啟 App，也要在正式程式留一個只給測試用的入口 | 主對話代選 |
| Y7 | 帳本只是開啟、沒有寫入時，檔案內容也會改變 | 開啟之前就指定 WAL，不在開啟過程中切換；為此直接宣告 `androidx.sqlite` 的 framework 套件 | 在 `15` 的裝置測試發現：先以預設模式開啟再切換，檔頭每次都會重寫；開啟失敗或唯讀的情況也可能動到檔案 | 接受改寫：無法以檔案內容確認 App 沒有動過帳本，備份也會因此認為每天都有變更 | 主對話代選 |

## 審查紀錄 (2026-12-25)

三位審查者都沒有參與實作，審查時只讀程式碼與文件，沒有執行建置與測試。修正後的程式仍要在編譯與裝置上驗證，結果寫進各 task 的紀錄。

### 程式碼審查一：平台、啟動、備份、移開與匯出、共用模組

| 發現 | 程度 | 處理 |
| --- | --- | --- |
| 選擇匯出位置時行程終止，之後每次匯出都收到上一次的位置，使用者選的檔案是空的 | 必修 | 已修正 (X2-1、X2-2) |
| 任何開啟失敗都當成帳本不能用，空間不足時也建議解除安裝 | 建議 | 已修正 (X1-1、X1-12) |
| 資料庫檔還在但沒有內容時當成第一次啟動，照片之後會被清掉，雲端備份也會被取代 | 建議 | 已修正，備份也會中止 (X1-2、X1-3) |
| 備份期間開啟 App 可能閃退 | 建議 | 已修正 (X1-6)，由 task 4.1 在模擬器確認 |
| 移開已經完成但紀錄還在時，之後新帳本打不開會一直卡住 | 建議 | 已修正：目標與原位的資料庫檔都在時，刪除紀錄後照一般方式開啟 |
| 移開沒有做完時不顯示真正的原因 | 建議 | 已修正：原因寫進移開的紀錄 |
| 重試再失敗時沒有提示 | 建議 | 已修正，TalkBack 也會朗讀 (X1-9、X1-11) |
| 改名成功但同步失敗時，畫面說資料沒有變更 | 建議 | 已修正 (X1-10) |
| Activity 被銷毀後從頭開啟時，匯出可能一直停在進行中 | 建議 | 已修正 (X2-3) |
| 旋轉與行程終止後接回結果、匯出失敗、毀損與暫時錯誤的區分都沒有測試 | 建議 | 已補測試 |
| Google Play 服務的傳輸在中止後是否保留上一份，以及還原後各版本的行為，讀程式碼看不出來 | 待實測 | 由 task 4.1 與 4.2 實測 |

### 程式碼審查二：畫面、導覽、Store 的生命週期、字串與 iOS

| 發現 | 程度 | 處理 |
| --- | --- | --- |
| 併入新的基準時，45 個 iOS 檔案退回 `11` 修正之前的版本 | 必修 | 主對話從基準取回，沒有重錄基準圖 |
| 關閉的動畫期間再按一次返回，會多關一層 | 建議 | 已修正 (X2-4、X2-5) |
| 快速點兩下會推入兩層相同的畫面 | 建議 | 已修正 (X2-6) |
| 行程終止後的還原沒有測試走過真正的格式，失敗時也沒有記錄 | 建議 | 已補測試，失敗時記錄例外的類別 |
| 兩個 sheet 情境的測試不完整，看不出重複關閉 | 建議 | 已補測試 (X2-9) |
| 匯出的三個情境沒有標記，其中一個沒有測試 | 建議 | 已補測試與標記 |
| 照片檢視說明文字的淺色與深色基準圖還沒有加入 | 建議 | 已補上 `SnapshotSharedTests` 的 `blPhotoViewer_照片讀不到_顯示說明`，淺色與深色各一張，逐張確認不是空白 (2026-12-26) |
| 匯出的入口在旋轉時先消失再出現 | 建議 | 已修正：由 `MovedAsideExporter` 保存有沒有移開過 |
| 匯出的結果一直留著，重開時還沒操作就顯示已匯出 | 建議 | 已修正 (X2-7、X2-8) |
| 建立帳本再試仍失敗時沒有回應 | 建議 | 已修正 (X1-11) |
| 時區改變後日期不更新 | 建議 | 已修正 (X2-10、X3-5) |

### 架構審查

| 發現 | 程度 | 處理 |
| --- | --- | --- |
| `apps/android/CLAUDE.md` 的 sheet 規則和 spec、共用規則與程式矛盾 | 必修 | 主對話改寫：有自己 Store 的 sheet 與對話框才是返回堆疊的一層 |
| 平台綁定以 Koin 模組交出，漏綁定不會編譯失敗，`:app` 也能覆寫任何型別 | 建議 | 已修正 (X3-1、X3-7) |
| `:network` 若由 `:app` 組裝，會變成第二個組裝根 | 建議 | 交給 `15`：現在還沒有這個模組 |
| `StoreRuntime` 為 `:app` 開了 `LedgerAssemblyApi` 的例外 | 建議 | 已修正 (X3-2) |
| Route 收整個 `AppDependencies` | 建議 | 已修正：Route 只收用到的物件，由根畫面取出再傳入 |
| 畫面的日期與統計各自讀時區 | 建議 | 已修正 (X3-5、X3-6) |
| CI 不編譯裝置測試，共用型別改變時不會發現 | 建議 | 已修正：`android` 與 `shared-tests` job 都編譯，不執行 |
| `:app` 內的分層只有一條掃描測試 | 建議 | 已修正 (X3-8) |
| `PreferenceStorage` 是同步介面，Android 載入完成之前讀取會讓冷啟動不上鎖 | 建議 | 交給 `15`：本 change 的綁定不保存偏好設定，也沒有 App 鎖 |
| App 自己的檔案位置散在各處，平台綁定拿不到測試隔離的目錄 | 建議 | 已修正：集中在 `AppDirectories` |
| 兩個平台的 `close()` 已經不同 | 建議 | 已修正 (X3-4) |
| 測試沒有替換物件時會寫進裝置上真正的帳本 | 建議 | 已修正：沒有替換時丟出錯誤 |
| Android 重寫了 iOS 畫面挑選前幾名客戶的規則 | 建議 | 已修正，iOS 也改讀共用的名額 (X3-10) |
| 沒有檢查擋下 `:debug-support` 進入 release | 建議 | 已修正 (X3-9) |
| design 的函式名稱和介面不同 | 建議 | 已改成 `currentReadiness()` |
| 根畫面的 Store 可能比各層先關閉，之後送達的輸出會遺失 | 建議 | 交給 `15`：本 change 沒有常駐的根 Store，由 `15` 以測試確認 |
| 表單沒有接關閉要求時會直接關閉並遺失輸入 | 建議 | 交給 `15`：本 change 沒有表單 |
| 寫入哪一個行事曆、語言設定的鍵名、金鑰儲存要能等待，都還沒有定案 | 建議 | 交給 `15` 與提供這些能力的 change |
| 單一 `:app` 模組、`:bridge` 以 `api` 公開四個模組、備份 agent 直接使用 SQLite 等取捨 | 可接受 | 不改：各有理由，`:app` 的掃描測試限制了主要風險 |

### 修正時另外發現的項目

| 發現 | 處理 |
| --- | --- |
| 資料庫檔整個不見但照片還在時，仍會建立空的帳本，照片之後會被清掉 | 已修正 (Y1) |
| 匯出畫面的結果可能不會由 TalkBack 朗讀 | 已修正 (Y4)，實際的朗讀由裝置驗收確認 |
| 在失敗畫面匯出完成、再重試開啟成功後，第一次開啟匯出的 sheet 仍顯示已匯出 | 不改：那次匯出確實完成 |

### 複查 (2026-12-25)

原本的三位審查者各自複查自己提出的項目，只看修正的差異，三位都沒有必修。複查之後又改了下表的項目，這些改動由沒有寫它們的審查者再看一次。

| 發現 | 處理 |
| --- | --- |
| 資料庫檔案不見了但照片還在時，仍會建立空的帳本；備份也會照常交出 | 已修正 (Y1) |
| 移開沒有開始時，「重試」與「重新開啟 App」的結果相反，畫面沒有說明 | 已修正 (Y2) |
| 取消移開時，刪除紀錄沒有寫進儲存裝置 | 已修正 (Y3) |
| 連續第二次重試仍失敗，或匯出的結果出現時，TalkBack 可能不朗讀 | 已修正 (Y4) |
| `makeSharedEnvironment`、容器與 App 層級 Store 的入口沒有守門；現在時間與語言的限制只寫在文字 | 已修正 (Y5) |
| `kotlinx-coroutines-android` 由 `:app` 提供，移除時沒有檢查會發現 | 已修正 (X3-3) |
| `shared/CLAUDE.md` 的子項掛在錯的條目下；`remove(id)` 沒有寫明要用哪個返回堆疊 | 已修正 |
| 「移開已完成但紀錄還在」與時區改變的通知沒有真實檔案或正式綁定的測試 | 已補裝置測試 |
| 照片檢視說明文字的淺色與深色基準圖還沒有加入 | 已補上，同上 |
| `AndroidNetworkBindings` 的形狀、`replaceLedgerAccess` 的呼叫時機、固定時間的單一來源、只掃描 `src/main` | 交給 `15` |

上表的改動由審查平台、啟動與備份的那一位再看一次，沒有必修：

| 發現 | 處理 |
| --- | --- |
| 備份規格的本文與 `design.md`、README 沒有寫「檔案不見但照片還在」 | 已補 |
| 刪除移開紀錄後沒有同步目錄，沒有測試會發現 | 已補測試 |
| 「移開已完成但紀錄還在」的裝置測試，拿掉判斷仍會通過 | 已改寫：新的帳本先打不開再重試，原因不同就會失敗 |
| 現在時間與語言的掃描漏掉幾種寫法，也沒有檢查隨機值 | 已補 |
| 「The shared modules receive the change」沒有測試標記，也沒有驗證日曆是新的時區 | 已補 |
| App 鎖定時確認移開，會先朗讀一次舊的失敗說明 | 交給 `15`：現在沒有 App 鎖 |
| 移開已完成、紀錄一直刪不掉，之後新的資料庫檔案又不見而照片還在時，會建立空的帳本 | 不處理：三件事要同時發生，而且原本的帳本仍在移開的目錄 |

## 實作後發現的缺陷 (2026-12-27)

換過裝置或 App 的語言之後，開啟不能使用的帳本時，資料庫檔案會改變。Android 的 `SQLiteDatabase` 開啟可寫的連線時，會把目前的語言和 `android_metadata` 記錄的比較，不同就改寫；毀損或較新版本的檔案也一樣。改變的只有記錄語言的 5 個位元組，但規格要求檔案不變。

| 項目 | 決定 | 理由 | 替代做法 | 決定者 |
| --- | --- | --- | --- | --- |
| 怎麼避免改寫 | 讀取版本與開啟前的檢查使用 `NO_LOCALIZED_COLLATORS` 的連線；檢查通過才開啟正式的連線 | 帳本沒有使用依語言排序的 SQL，這種連線不寫入語言 | 正式的連線也關閉語言：`FrameworkSQLiteOpenHelperFactory` 沒有提供開啟旗標，要自己實作 `SupportSQLiteOpenHelper`；只在語言改變時檢查：要讀系統的語言與資料表，條件也難測試 | 主對話代選 |
| 檢查放在哪裡 | Android 的 `DriverFactory.open`，每次開啟既有的檔案都檢查 | 移開、重試與升級都經過這裡，也在升級改寫檔案之前 | 放在 `AndroidLaunchPreparer`：要重複判斷 0 位元組與只有 `-wal` 的情形 | 主對話代選 |
| 啟動時的 `checkIntegrity()` | 保留 | 它是兩個平台共用的介面，也負責分出「沒有檢查完」；多一次檢查在電腦上對 1,000 筆訂單的帳本約 1 毫秒 | 移除：Android 與 iOS 的啟動流程會不同 | 主對話代選 |

- 發現的經過：裝置測試先執行改變語言的類別，再執行帳本毀損的類別時失敗，單獨執行則通過。
- 證據：`AndroidDriverFactoryTest` 新增語言改變的三個測試，修正前毀損與較新版本的兩個失敗，修正後 `:data` 的裝置測試在 Android 12 與 37 全部通過 (各 255 項)，包含交易內外的 `journal_mode` 是 `wal`、`synchronous` 是 `2`、`foreign_keys` 是 `1`。

### 完整差異的審查 (2026-12-27)

和 `15` 一起審查，方式、全部發現與取捨寫在 `15` 的「完整差異的審查」。屬於本 change 的必修有兩項，都已修正：

- **檢查帳本時改動了原本的檔案**：判斷毀損與版本的連線可以寫入，關閉時會把 WAL 併入主檔，違反「帳本不能使用時檔案不變」。改用唯讀連線；第一次建立時中斷而留下 rollback journal 時仍用可寫連線，這時還沒有使用 WAL。
- **`monorepo-layout` 不允許 `apps/website`**：隱私權政策的網頁已經放在這個目錄，規格改成可部署單元包含網站，文件的檢查條件一起改。

## 交給 `15` 的項目 (2026-12-25)

- 寫入失敗的通知只會等返回堆疊上的 sheet 與對話框。有自己 Store 的才放進返回堆疊；由所在畫面的狀態決定的確認框、選擇器與通知留在畫面內顯示，`15` 要讓寫入失敗的通知也等它們關閉。
- `:network` 由 `:bridge` 的 androidMain 依賴並註冊，`:app` 只以 `AndroidPlatformBindings` 交出平台才有的部分，不從共用容器取出物件自己組裝。
- `PreferenceStorage` 的 Android 實作要在建立 `AppSessionStore` 之前載入完成，並測試已啟用 App 鎖的冷啟動一開始就是鎖定。
- 表單沒有接關閉要求時不可以直接關閉；常駐的根 Store 要比各層晚關閉。
- Android 12 的個別 App 語言沒有保存，要在 manifest 加 AppCompat 的 `AppLocalesMetadataHolderService`。
- `AndroidNetworkBindings` 在 `:network` 改由 `:bridge` 組裝之後要換成後端設定，並決定測試怎麼換掉網路能力。
- `replaceLedgerAccess` 只由 `TestInstallation.start` 在建立任何 Store 之前呼叫；測試的固定時間讓 App 與共用模組讀同一個值。
- 依建置類型加入 `src/debug` 或 `src/release` 時，`SourceRulesTest` 要一起掃描；`PlatformBindingsAssembly` 用到全部參數之後移除 `@Suppress`。
- App 鎖定時在失敗畫面確認移開，解鎖之前不要重新朗讀上一次的失敗說明。

## 提前推送分支 (2026-12-28)

- **決定**：使用者同意在正式審查之前，先把 `14` 與 `15` 目前的進度推送到 `kmp/phase-5-android`，作為異地備份；分支名稱不加 backup，之後開 PR 時沿用。
- **內容**：從 `features/kmp-3.0.0` 的 `fe955f07` 切出，不是從 `main`：feature branch 還沒有併回 `main`。第一個提交是 `14` 與 `15` 的程式和 change 文件，第二個提交只有 `13` 較新的紀錄，之後以 feature branch 的版本為準。
- **推送前的檢查** (主對話)：以腳本掃描新增的行，沒有金鑰、token、帳號識別碼、本機路徑與個人電子郵件；`local.properties`、`Config.xcconfig` 與 `GoogleService-Info.plist` 都不在內。推送這個分支不會觸發 CI 或後端部署。
- **替代做法** (主對話提過)：分支名稱用 `kmp/phase-5-android-backup`，PR 另開分支；使用者沒有採用。
- **補上漏掉的測試**：第一次推送時，`ci.yml` 已經有 Android job，但 `apps/backend/scripts/` 的檢查還是舊版，後端測試會失敗。已補上 `scripts_test.go` 與 `workflow_test.go`，後端測試通過。

## 新的工作區 (2026-12-28)

- **決定** (使用者)：之後的 Android 實作在新的工作區進行，直接使用 `kmp/phase-5-android` 分支。原本整合用的工作區已經刪除，內容都在這個分支。
- **文件以這個分支為準**：`14` 與 `15` 的文件在這個分支修改並提交，再同步到主目錄，因為 spectra 指令讀寫的是主目錄。`13` 仍以主目錄為準。
- **架構圖** (使用者)：`.archify/` 的圖等整個遷移完成後一次重畫並納入 Android，`14` 與 `15` 不更新。
- 當時的順序仍是等 `13` 封存並合併進 `main`，同一天稍晚改變，見下一節。

## 在 iOS 送審前合併 (2026-12-28)

| 項目 | 決定 | 理由 | 替代做法 | 決策來源 |
| --- | --- | --- | --- | --- |
| 合併的時點與目標 | `14`、`15` 在 iOS 3.0.0 送審之前合併進 `features/kmp-3.0.0`，iOS 重出 430 | 見 `13` 的 `decisions.md`「Android 在 iOS 送審前併入」 | 等 iOS 送審、`13` 封存後從 `main` 合併 | 使用者 |
| PR 的分法 | 依內容分成兩個：`kmp/phase-5-shared` (共用模組、iOS App、430 的 build 號、兩個 change 的文件)，`kmp/phase-5-android` (Android App、它的 CI、後端腳本的測試與佈局文件) | 430 只等第一個；同一個檔案常同時有 `14` 與 `15` 的改動，依 change 分會有沒測試過的中間狀態 | 依 change 分成兩個 PR；全部合成一個 PR | 主對話代選 |
| 分支的歷史 | 不改寫已推送的提交：第一個 PR 的內容另開分支提交，再併回 `kmp/phase-5-android` | 第二個 PR 的差異自然只剩 Android App，不必強制推送 | 重整 `kmp/phase-5-android` 後強制推送 | 主對話代選 |
| `shared/` 的說明文件 | 整份放在第一個 PR，其中提到 `apps/android` 的段落在第二個 PR 合併後才有對應的目錄 | 只差這一段時間；分兩次改同一份文件容易漏改 | 把提到 `apps/android` 的段落移到第二個 PR | 主對話代選 |

### 進場條件的核對 (1.1)

- `13` 的 PR #66 已合併進 `features/kmp-3.0.0`，429 含它；使用者 2026-12-27 在存放正式資料的手機上回報 429 正常。
- `kmp/phase-5-android` 已併入 feature branch 的 `7cfdd9871` (PR #70 與 #71 合併之後)，`git merge-base` 的結果就是這個提交，併入沒有改變任何檔案。
- `:bridge` 有 Android target；commonMain 的 `sharedModules`、`capabilityModule`、`startSharedKoin`、`makeIsolatedKoin` 與 19 個 `Koin.build<X>Store` 都在。
- 寫回已移除：`shared/` 找不到 `WriteBackPolicy`。
- SQL：2026-12-26 的複查之後，`.sq` 沒有再改變；以關鍵字搜尋，沒有 SQLite 3.33 以後才有的語法。dialect 仍是 `sqlite-3-30-dialect`。
- `spectra validate 14-android-app-foundation`：通過，沒有警告。

### 任務的勾選

由沒有參與實作的 4 位 `opus-xhigh-reviewer` 分組，把 `14` 與 `15` 每個任務的條件逐項對照程式碼、測試與紀錄，主對話再處理缺少的項目。

- **勾選**：1.1 至 4.1 與 4.3。每一項的條件都有證據；和實際做法不同的句子改成現況，沒有降低要求。
- **4.3 的三種情況** (以 `kmp/phase-5-android` 為目標的暫時 PR，已關閉，分支已刪除)：
  - 只改一個 iOS 的 Swift 檔：`android` job 略過 ([PR #74](https://github.com/leoho0722/BuyLedger/pull/74)、[執行結果](https://github.com/leoho0722/BuyLedger/actions/runs/52188536618))。
  - 只改 `apps/android/README.md`：略過 ([PR #75](https://github.com/leoho0722/BuyLedger/pull/75)、[執行結果](https://github.com/leoho0722/BuyLedger/actions/runs/52188542418))。
  - 只有 `apps/android` 的 wrapper 改成 9.8.0：`checkBuildVersions` 失敗，列出兩邊的 Gradle 版本與 SHA-256 ([PR #76](https://github.com/leoho0722/BuyLedger/pull/76)、[執行結果](https://github.com/leoho0722/BuyLedger/actions/runs/52188546886))。
- **還沒勾選**：4.2 要使用者在模擬器登入 Google 帳號後才能完成。4.4 至 4.6 的文件、測試與審查在開 PR 前都已完成，但它們排在 4.2 之後，4.2 的結果可能要改備份的說明，所以等它完成再一起勾選。
- **iOS 單元測試的例外**：全集唯一的失敗是已決定不處理的 issue #19，和 `13` 的做法相同，視為符合「0 失敗」。
- **裝置測試的範圍** (主對話代選)：4.5 與 `15` 的 7.2 不再把全部的裝置測試重跑一次，採用「全部執行過一次，之後每次修改只重跑受影響的類別」的結果，見 `15` 的 `decisions.md`「自動測試與建置」與「完整差異的審查」。理由是使用者已決定 UI 測試在最終驗收也只跑必要的類別；替代做法是在兩個模擬器各重跑全部，時間長，能多發現的問題有限。
