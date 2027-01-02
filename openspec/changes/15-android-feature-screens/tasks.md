KMP 遷移第 15 個 change (Phase 5 最後一段)，和 `14` 一起以 `kmp/phase-5-shared` 與 `kmp/phase-5-android` 兩個 PR 合併進 `features/kmp-3.0.0`。release 在模擬器確認後 archive，Phase 5 結束。合併回 `main`、上傳到 Google Play、正式版的發佈與審核不是 task，archive 不等它們。

**task 數超過 15 的理由**：共用的五個部分與五組畫面由不同的人平行撰寫，各有自己的檔案與驗證；平台能力與後端請求各自等不同的前提 (`03-ios-backend-credentials`、`13`、使用者的設定)，合在一起會讓不必等的部分也卡住；選單內模型的實測會用到付費的 API，沒通過時要由使用者決定；使用者的確認、release 的確認與 archive 各有使用者、模擬器或 PR 的關卡，不能合併。

**先寫與勾選**：第 2 節與第 3 節不需要後端憑證、Firebase 或使用者的設定，可以先在自己的分支撰寫與審查。勾選仍要等 1.1 的條件成立，因為驗證以合併後的程式碼為準。

**分工**：第 2 節的五個 task 與第 3 節的五個 task 各由一位實作者平行撰寫，只改自己那一列的檔案；其餘 task 由主對話實作，合併、建置與測試也都由主對話依序執行。標示「使用者」的 task 只能由使用者操作，主對話提供步驟並核對結果。審查者規則同 `01` tasks 開頭，由沒有參與該次實作的人擔任；Coordinator 與根畫面的 Store、平台綁定、`:network` 的組裝、行事曆的歸屬驗證與草稿保存加派架構審查。UI 部分依 Material 與 LeoKit 的 Compose 元件慣例檢查。

**Key 的處理**：主對話不讀取、不印出 `~/.gradle/gradle.properties` 的值，只核對屬性名稱；debug token 直接複製到剪貼簿；不要求使用者把 Key 或 debug token 貼進對話。

**各組改的檔案**：同一階段內不重疊。路徑省略 `apps/android/app/src/main/kotlin/com/leoho/buyledger/`；每組的測試放在 `src/test` 與 `src/androidTest` 的同名目錄，由同一組寫。

| task | 內容 | 只由這個 task 改的檔案 |
| --- | --- | --- |
| 2.1 | 共用 Store | `shared/data/` 的照片、`shared/capabilities/` 的行事曆、`shared/presentation/` 的 `campaigns/` 與 `orderedit/`、`shared/bridge/`、對應的 `apps/ios/` 程式與測試 |
| 2.2 | 導覽 | `ui/navigation/`、`ui/app/`、`AppDependencies.kt`、`BuyLedgerApplication.kt`、`MainActivity.kt`、`AndroidManifest.xml`、`shared/fixtures/platform/navigation-cases.json` |
| 2.3 | 元件與字串 | `ui/designsystem/` (不含 `chart/` 與 `BLMarkdownText.kt`)、兩份 `strings.xml`、`ui/customers/` 改用共用元件 |
| 2.4 | 測試工具與圖表 | `androidTest` 的 `testing/`、`app/build.gradle.kts` 的種子依賴、`ui/designsystem/chart/`、`ui/components/` 的幣別選擇器 |
| 2.5 | 格式與掃描 | `ui/format/`、`test` 的 `guards/`、`shared/fixtures/platform/formatting-cases.json`、`shared/build-logic/` 的 `ParityFixtures.kt`、iOS 的錄製測試 |
| 3.1 | 甲 | `ui/more/`、`ui/settings/`、`ui/customers/`、`ui/fx/`、`ui/quote/` |
| 3.2 | 乙 | `ui/lookups/`、`ui/aisummary/`、`ui/designsystem/BLMarkdownText.kt` |
| 3.3 | 丙 | `ui/campaigns/`、`platform/calendar/`、`platform/unavailable/UnavailableCalendarReminderScheduler.kt` |
| 3.4 | 丁 | `ui/orders/list/`、`ui/orders/detail/`、`ui/dashboard/`、`ui/insights/` |
| 3.5 | 戊 | `ui/orders/edit/`、`ui/orders/merge/`、`platform/OrderPhotoLoader.kt`、`platform/StagedPhotoWriter.kt` |
| 4.1、4.2 | 平台能力 | `platform/` 的其他檔案、`AppDirectories.kt`、`BuyLedgerApplication.kt` 的預載 |
| 4.3、5.5 | 設定毀損與收集紀錄 | `platform/preferences/UserPreferencesFile.kt`、`platform/telemetry/`、`launch/SettingsResetNotice.kt`、`ui/launch/` 的首次使用頁與說明、`ui/app/RootScreen.kt`、`res/xml/data_extraction_rules.xml`、`app/build.gradle.kts` 檢查 manifest 與上傳 mapping 的工作 |
| 5.1、5.2 | `:network` | `shared/network/`、`shared/settings.gradle.kts`、`shared/bridge/` 的 androidMain、`shared/gradle/libs.versions.toml` |

- 熱點檔 (導覽、共用元件、`strings.xml`、`ui/format/`、`guards/`、`makePlatformBindings`、`AppScreen` 的接線、`shared/`、`apps/ios/`) 都在第 2 節先寫完。第 3 節的組需要改它們時，把差異交給主對話合併，不自己改。
- 第 2 節互相引用時先約定簽名，不互相等待；`ui/customers/` 先由 2.3 換成共用元件，之後才由 3.1 接手。

**每組畫面的固定步驟**：
- 畫面分成 Route (取得 Store、處理輸出) 與 Screen (只吃狀態)，只用 LeoKit 元件、App 設計系統與 tokens；行為、文字、順序、確認框與失敗訊息以 iOS 現況為準。盤點列出的每個欄位、意圖與輸出都有去處。
- 需要 iOS 在 `*ViewState.swift` 算出來的值時，先搬進共用狀態，不在 `:app` 重算。
- 返回鍵、返回手勢與 sheet 的下滑先問 Store；畫面自己開的對話框、sheet 與選單都有登記。
- 金額、日期與百分比用 `ui/format/`；大字級、TalkBack、48 dp 觸控目標，不只靠顏色表達狀態。
- 有寫入的畫面在共用 Store 回報內容已在別處修改或刪除時，顯示和 iOS 相同的說明。
- Compose UI 測試走過主要流程，並通過 iOS UI 測試對照表中這一組的每一列；每個 Screen 有淺色、深色與大字級的預覽。

**提交與 PR**：開 PR 前由未參與實作的子代理以 `/code-review` 審完整 diff，動到架構時另由 `fable-arch-reviewer` 審查 (`kmp-migration-governance`「Every pull request of a phase branch is reviewed independently before it opens」)；審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；合併 PR 依 root `CLAUDE.md` 的條件由主對話進行，凍結期間要先取得使用者同意，併入 `main` 的 PR 由使用者合併 (「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工閘門與盤點

- [x] 1.1 核對前提：`13` 的 PR 已合併進 `features/kmp-3.0.0`，`14` 的程式在同一條分支上完成；`kmp/phase-5-android` 已併入 feature branch 目前的提交；`spectra validate 15-android-feature-screens` 通過，「目標需求找不到」的警告只剩還沒封存的 change (`13`、`14`) 新增的需求；本 change 的 MODIFIED 條文以合併後的版本重新核對一次，沒有漏掉的情境。驗證：紀錄列出 commit、validate 輸出與核對結果。
- [x] 1.2 [after: 1.1] (依賴理由：盤點以合併後的規格與 Store 清單為準) 依 design「搬移順序、分組與畫面層盤點」以合併後的版本核對盤點：每份現行規格判定「共用 Store 已涵蓋／Android 要實作／不適用」；`:bridge` commonMain 的 `Koin.build<Feature>Store` (`14` 記錄的是 19 個) 和 design「Store 與輸出的歸屬」的表相同；iOS 的每個 UI 測試對到一個 Android 測試，或標「不適用」並寫理由。`03-ios-backend-credentials` 與 `13` 帶來的新需求以 `/spectra-ingest` 補進 delta 與對應的 task。驗證：三張表寫進紀錄且沒有空白列；`spectra validate` 與 `spectra analyze` 的結果。
- [x] 1.3 [after: 1.1] (依賴理由：LKAIKit、Ktor 與 Tink 的版本以合併後的版本目錄為準) 依 design「發佈與正式版前的檢查」建立 `optimized` build type 與測試模組 `apps/android/optimized-test/`，寫不需要後端的三個流程 (訂單在結束行程後仍在、草稿恢復、返回堆疊恢復)；匯率與 AI 摘要要連到後端，分別在 5.4 與 6.3 以 `-PoptimizedUsesBackend=true` 建置後手動確認。草稿、返回堆疊、Ktor、Tink 與 LKAIKit 的序列化或反射在 R8 縮減後才會出錯，其他測試都跑 debug，看不出來。驗證：三個流程在模擬器通過；暫時以 `ignoreFrom` 忽略 DataStore 的 consumer rule 時測試失敗 (紀錄)；`:app:checkReleaseModules` 通過。
- [x] 1.4 [after: 1.1] (依賴理由：閘門通過才動用外部服務) **使用者**：完成 design「使用者要做的事」表中「接上 App Check 前」的三列。主對話先提供每一步的畫面位置與指令。主控台的三項設定由主對話查看，使用者同意。驗證：三項都完成；GitHub 上後端部署流程的測試環境執行成功，job 摘要列出的平台是 iOS 與 Android；主對話只核對六個 Gradle 屬性的名稱都存在，不輸出值；在主控台確認 Android App 有自己的 Google Analytics 資料串流，Google 信號與 Crashlytics 的記憶體快照收集都是關閉。
- [x] 1.5 [after: 1.1] (依賴理由：CI 的比對要用合併後的 `android` job) 依 design「截圖工具的選擇條件與試錄」以 Compose Preview Screenshot Testing 試錄一張含正體中文的畫面 (淺色、深色)，本機與 CI 各比一次。兩項條件都符合就採用；任一項不符合時改以 Roborazzi 試錄，把兩份結果交給使用者決定並先以 `/spectra-ingest` 更新 design。驗證：紀錄列出選用的設定方式與版本、本機與 CI 的比對結果；改用其他工具時另列使用者的選擇與日期。

## 2. 共用的部分

2.1 至 2.5 沒有 `[after:]`：做法都已在 design 定案，改的檔案不重疊，互相引用時依約定的簽名。它們的驗證在 2.6 合在一起之後執行。

- [x] 2.1 依 design「行事曆提醒的要求與結果」、「行事曆事件的歸屬驗證」、「訂單編輯草稿的保存」與「暫存照片的刪除」修改共用模組與 iOS，讓 spec「A shared store and its parent communicate through defined channels」(MODIFIED)、「Reminder work for one campaign runs one at a time across the whole app」(MODIFIED) 與「An order edit draft survives the end of the app process」的共用部分成立：
  - `CalendarReminder` 與 `removeReminder` 帶開團識別碼；開團表單與詳情直接要求 `CampaignReminderQueue`，結果依 `windowId` 由開團清單的 Store 顯示。
  - `OrderDraft` 記下編輯中、正在儲存或已經存好 (格式版本 2)：正在儲存的先確認那次寫入有沒有完成，已經存好的直接結束。
  - 暫存照片由 `OrderEditStore` 以不會被取消的 effect 刪除，`StagedPhotosDiscarded` 與三個 `ReminderRequested` 移除，iOS 的 Coordinator 不再轉送。
  - 五個狀態型別的公開建構子 (design「Store 與輸出的歸屬」) 與 `PreferencesCodec` 的公開鍵名。
  - 驗證：Kotlin 測試斷言建立、改期、關閉提醒與刪除開團時傳入的開團識別碼都是該開團；提醒的要求次數、表單在存檔途中關閉、結果送回要求的視窗與留給下一個清單都有測試；design「訂單編輯草稿的保存」表中的每一列都有測試，「寫入成功後還原」只有一筆訂單，「寫入沒有完成就還原」可以再次儲存而且不自動送出；暫存照片的每一種刪除時機都有測試，單純的 `close()` 不刪除；`cd shared && ./gradlew check` 0 失敗；`./gradlew :bridge:updateSwiftInterface` 後，介面摘要的差異只有行事曆、草稿、暫存照片、三個開團 Store 的 `windowId`、五個公開建構子、偏好的鍵名，以及 `14` 的客戶前三名；iOS 單元測試全集除了已決定不處理的 issue #19 之外 0 失敗，UI 測試只跑 `CampaignEditUITests` 與 `CampaignEditDateRowUITests`，0 失敗。
- [x] 2.2 依 design「Coordinator、導覽與啟動階段」、「Store 與輸出的歸屬」與「表單的關閉、確認框與輸入」實作導覽，讓 spec「The Android coordinators own navigation and launch presentation」、「The Android lock screen replaces the content and keeps its state」、「Leaving a form with unsaved input asks first on Android」的共用機制、「A screen holds its shared store across configuration changes」(MODIFIED)、「A write that fails after its screen was closed is reported once」(MODIFIED) 與「The app lock hides ledger content in the recent apps view」成立；規格盤點後，另讓 spec 「The app launches on the overview tab」、「Only one modal layer is presented at a time」、「Persistence bootstrap failure is recorded as a fault-level diagnostic」 (MODIFIED) 的 Android 部分成立：
  - `AppCoordinator` 與五個分頁的 Coordinator、四個根畫面的 Store、四種顯示方式、`OnDismissRequest`、`PresentationTracker`、`OnScreenAppeared`、訂單分頁的徽章。
  - 鎖定畫面、最近使用畫面、寫入失敗通知的等待條件、`AppLocalesMetadataHolderService` 與 `autoStoreLocales`。
  - 所有的 key 一次建立，還沒有 Route 的先接只有標題的空畫面。`navigation-cases.json` 寫明每一條規則。
  - 用到真的訂單與開團畫面的情境由 6.1 驗證，這裡先以測試目的地驗證同一條規則。
  - 驗證：`navigation-cases.json` 的每一列在 JVM 測試通過 (只限 iOS 的除外)，涵蓋 `Destination` 的每一種；JVM 測試涵蓋根畫面的 Store 只建立一次、每一層關閉之後才關閉、切換分頁時先告知離開的分頁；Compose UI 測試涵蓋分頁內返回、行程還原、鎖定時不顯示 sheet 與對話框而且解鎖後內容還在、鎖定期間不出現寫入失敗的通知、通知等登記的對話框關閉、沒有接關閉要求的表單不關閉、關閉動畫期間再按返回只關一層。
- [x] 2.3 依 design「視覺、元件與無障礙守門」、「表單的關閉、確認框與輸入」與「App 語言與偏好設定」實作 App 設計系統的元件、`LedgerPalette.kt`、`BLIcons.kt`、App 圖示與兩份字串，`ui/customers/` 改用共用元件。讓 spec「Android forms keep the input rules of the shared specs」、「Supported App languages」(MODIFIED) 的 Android 部分與「Android strings follow the localization rules」的字串部分成立。規格盤點後，另讓 spec 「Bars are not imitated with opaque backgrounds」、「Keyboard dismissal does not intercept touches globally」、「Animations honor the reduce motion preference」、「System-provided capabilities are not reimplemented」、「Replaced components restore the behaviors their hand-built versions lacked」 (MODIFIED) 的 Android 部分成立。驗證：Compose UI 測試涵蓋輸入欄的焦點、還原、組字、收起鍵盤與旋轉，選擇器的單選、多選、搜尋與長選項換行，sheet 擋下收起，照片檢視的縮放與換頁；JVM 測試確認色盤的文字對比至少 4.5:1；兩份 `strings.xml` 的鍵與參數相同，Lint 沒有缺少的翻譯；`BLIcons.kt` 註明來源與授權；以真的注音輸入法手動輸入一次。
- [x] 2.4 依 design「視覺、元件與無障礙守門」與「搬移順序、分組與畫面層盤點」實作圖表 (長條圖、甜甜圈、折線、熱度圖)、`CurrencyPicker` 與測試工具 (種子、固定的時間與時區、平台能力與寫入失敗的替身、畫面操作與流程)；`:debug-support` 以 `androidTestImplementation` 依賴。讓 spec「Charts expose a native chart description for structured navigation」(MODIFIED) 與「Donut segments carry category identity through the chart framework」(MODIFIED) 的 Android 部分成立。驗證：semantics 斷言每張圖有摘要、每個資料點有名稱與數值、空圖表說明沒有資料、熱度圖沒有資料的格子不在樹上；圖表的座標計算有 JVM 測試；debug 與 release 的執行期相依都沒有 `:debug-support`；每一種替身與種子至少被一個平台的測試使用。
- [x] 2.5 依 design「搬移順序、分組與畫面層盤點」與「視覺、元件與無障礙守門」實作 `ui/format/`、由 Swift 測試錄製 `formatting-cases.json` 並在 `ParityFixtures.kt` 登記為 `androidAppFixtures`，寫 `AndroidVisualTokenScanTest` (含整個檔案的例外) 與字串的掃描。讓 spec「Android formats amounts, percentages and dates as recorded from iOS」、「Android screens take visual values only from LeoKit tokens」與「Android strings follow the localization rules」的掃描部分成立。驗證：JVM 測試以每個案例通過，金額與百分比逐字元相同；故意把一個金額案例標成平台差異、把一個日期案例的 Android 文字改成月日對調、拿掉一個差異的理由，三種情況測試都失敗，還原後通過；同一時刻在兩個時區、裝置用其他曆法的案例通過；字串內的整數在 iOS 有沒有千分位由案例確認，有的話字串改收格式化後的文字；故意寫 `13.dp`、在畫面直接用 Material 3 的 `Button`、在色盤以外寫顏色、留一個沒有用到的例外、在字串寫死百分比、讓兩個變數沒有位置參數，六種情況都失敗並指出位置，還原後通過。
- [x] 2.6 [after: 2.1, 2.2, 2.3, 2.4, 2.5] (依賴理由：五個部分互相引用，合在一起才能編譯與測試) 合併第 2 節的五個部分，把引用對齊，`navigation-cases.json` 登記在 `ParityFixtures.kt` 並註明由人工維護，`:app` 的測試任務把它列為輸入 (只改案例檔時測試也要重跑)。驗證：2.1 至 2.5 列出的驗證全部執行並通過；`cd shared && ./gradlew check`、`cd apps/android && ./gradlew :app:testDebugUnitTest :app:lintDebug` 與已有的 instrumented 測試 0 失敗。

## 3. 五組畫面

五組都接在 2.6 之後 (依賴理由相同：共用元件、導覽、格式化與測試工具要先能編譯)，彼此沒有依賴，可以平行。平台能力還沒做好時，畫面以替身測試；`03-ios-backend-credentials` 與 `13` 帶來的模型、金鑰、匯率來源與兩種失敗訊息留給 6.2。

- [x] 3.1 [after: 2.6] (依賴理由：見本節開頭；`ui/customers/` 由 2.3 先換成共用元件) 甲：更多、設定 (語言、預設幣別、月目標、App 鎖、AI 摘要的開關)、客戶名單 (返回鍵)、匯率、報價。讓 spec「The unlock prompt names the device's biometric method」(MODIFIED) 成立。驗證：依「每組畫面的固定步驟」；設定頁沒有遷移入口，也沒有備份、還原與匯出；指紋、臉部與沒有生物辨識時的文字；匯率與報價讀取失敗時顯示和 iOS 相同的訊息與「尚無可用匯率資料」等空狀態，不顯示假資料、不 hardcode 幣別。
- [x] 3.2 [after: 2.6] (依賴理由：見本節開頭) 乙：主檔畫面 (類別、付款方式與付款方式更正、訂單來源、對帳狀態、費用項目) 與 AI 摘要的 sheet、`BLMarkdownText`。讓 spec「The AI summary on Android behaves as on iOS」的畫面部分成立。規格盤點後，另讓 spec 「Alerts are not used to host forms」 (MODIFIED) 的 Android 部分成立。驗證：依「每組畫面的固定步驟」；新增、改名、刪除主檔與付款方式更正後，引用它的訂單隨共用 Store 的規則更新；四種主檔表單有修改時返回會先問；取消刪除時資料不變，刪除失敗後可以再刪一次；儲存失敗的原因由 TalkBack 朗讀；確認刪除主檔後立刻離開而寫入失敗時，根畫面顯示一次通知；摘要的標題、巢狀清單、粗體與串流到一半的片段都能顯示；行程終止後 sheet 不還原，保存的狀態沒有 prompt 的文字。
- [x] 3.3 [after: 2.6] (依賴理由：見本節開頭；行事曆的介面由 2.1 改好) 丙：開團清單、詳情、新增編輯、結算、收款，以及 `CalendarReminderScheduler` 的 `CalendarContract` 實作 (依 design「行事曆事件的歸屬驗證」)。讓 spec「Campaign reminders are written to the device calendar」與「Calendar access is requested lazily and denial is surfaced」(MODIFIED，iOS 一起改) 成立。開始前先在模擬器確認負的 `Reminders.MINUTES` 有效；無效時改用定時事件，並以 `/spectra-ingest` 更新 design 與 `campaign-calendar-reminder`。驗證：依「每組畫面的固定步驟」；權限拒絕、沒有可寫入的行事曆與寫入失敗顯示不同訊息；沒有權限時關閉提醒或刪除開團，提醒已關閉或開團不在，而且說明事件沒有移除；instrumented 測試把提醒表的識別碼改成另一個事件後刪除開團與改日期，該事件不變，改日期另外建立新事件；同一台裝置改日期後行事曆只有一個本 App 的事件；結團先確認並寫明無法復原；標記欄位的查證結果寫進紀錄；模擬器實測建立、修改、刪除提醒，以系統行事曆的資料與排定的時間確認 (Google 日曆 App 要登入帳號，裡面的顯示與通知沒有驗證，見 `decisions.md`「略過 Android 實機驗證」)。
- [x] 3.4 [after: 2.6] (依賴理由：見本節開頭；詳情的成本圖用 2.4 的甜甜圈) 丁：訂單清單 (篩選、排序、多選與批次更新狀態)、詳情 (金額、費用、狀態；和 iOS 一樣不顯示照片)、總覽、分析。驗證：依「每組畫面的固定步驟」；篩選 sheet 有未套用的條件時不能下滑關閉；多選時按返回先結束多選；更新狀態後清單與詳情的內容相同，批次更新的結果和共用 Store 測試的預期相同，訂單在別處已變更時顯示說明而且別處的修改仍在；沒有商品名稱的訂單在英文介面顯示英文；圖表沒有資料時顯示空狀態，不畫空圖表；切換期間後長條圖回到最新的一筆。
- [x] 3.5 [after: 2.6] (依賴理由：見本節開頭；草稿與暫存照片的規則由 2.1 完成) 戊：訂單的新增編輯 (選項、類別、費用、照片與 Photo Picker、照片檢視、草稿保存、衝突畫面)、合併 (含照片選擇)、`OrderPhotoLoader` 與暫存照片的寫入。依 design「訂單編輯草稿的保存」與「訂單編輯的衝突與失敗」。讓 spec「Photos are normalized before they reach a shared store」、「A missing photo is shown as a placeholder」、「An order edit draft survives the end of the app process」與「The order edit form shows a conflict instead of overwriting」成立。規格盤點後，另讓 spec 「View attached photos full screen」、「Present in-sheet pickers via push navigation」、「Add-new sub-editors avoid a third stacked sheet」、「Present media viewers as full-screen modals」、「Multi-step sheets use Back on subsequent steps」 (MODIFIED)，以及現行規格 option-picker「Add-option flows are preserved across platforms」的 Android 部分成立。驗證：依「每組畫面的固定步驟」；4000×3000 測試圖正規化後最長邊 1600 且為 JPEG，直拍照片方向正確 (截圖)；已有 4 張時只能再選 1 張；以缺照片檔的資料庫開啟編輯表單，顯示兩個佔位圖，改備註後可以儲存且照片紀錄仍是兩張；訂單編輯在行程重建後保留內容與照片，開團編輯不保留；重建前改過同一筆訂單時，儲存後出現衝突畫面而不覆蓋；儲存中保存的草稿還原後，已寫入時表單關閉而且只有一筆訂單，沒有寫入時可以再次儲存；暫存照片不在時移除並提示一次；版本不支援的草稿以原本的訂單開啟表單並提示一次；衝突、已刪除、合併來源已變更、讀取失敗與照片不能讀取的每個選擇都有測試；捨棄表單後暫存照片的檔案不存在；新增選項失敗時留在原地並保留輸入；合併後的結果和共用 Store 測試的預期相同。另外寫好用到訂單畫面的三個情境「Opening an order from the list」、「Going back inside a tab」與「Locking the app while a sheet is open」的測試，接線之後在 6.1 執行。

## 4. 平台能力

- [x] 4.1 [after: 2.6] (依賴理由：`BuyLedgerApplication.kt` 由 2.2 先改完；和第 3 節的檔案不重疊，可以平行) 依 design「平台綁定：換掉 `14` 的暫時實作」與「App 語言與偏好設定」實作 `PreferenceStorage` (啟動前讀一次 DataStore，語言走系統的個別 App 語言)、`AppEnvironmentEvents` 的前景與時間變更、`BiometricAuthenticator` 與 `SystemSettingsOpener`，換掉 `platform/unavailable/` 的對應實作。讓 spec「Android preferences use the documented keys and defaults」與「Language preference persistence」(MODIFIED) 的 Android 部分成立。驗證：`PreferenceStorage` 以 `preferences-cases.json` 通過，語言欄的例外寫明理由；測試「已啟用 App 鎖的冷啟動，第一個狀態就是鎖定」；語言切換後系統設定相同且 DataStore 沒有語言 key，英文裝置第一次開啟時設定頁顯示英文，只改預設幣別時系統的個別 App 語言仍未設定 (instrumented)；API 31 的模擬器切換語言後重開 App 仍是該語言；`biometryKind()` 的三種結果與 `authenticate` 的取消、失敗、成功都有 JVM 測試；旋轉中的驗證請求只回報一次 (instrumented，經 `14` 的 Activity 橋接)；冷啟動時間寫進紀錄。
- [x] 4.2 [after: 4.1] (依賴理由：同樣改 `makePlatformBindings` 與 `AppDirectories`) 依 design「平台綁定：換掉 `14` 的暫時實作」以 Block Store 實作保存自填金鑰的 `SecureCredentialStorage`；後端發放的憑證只放記憶體，不需要保存位置。介面與結果型別以 `13` 的 4.1 為準。讓 spec api-key-handling「A user-supplied AI summary key takes precedence over the issued credential」(MODIFIED) 的 Android 保存部分成立。驗證：自填金鑰的 JVM 測試以假的 Block Store 涵蓋加密可用與不可用、不可用時讀取回報沒有、存失敗回報類別；有 Google Play services 的模擬器上以測試專用的 Block Store key 實際存取、清除與解除安裝再重裝，不碰正式的帳號名稱；儲存後偏好設定檔、資料庫與 App 的其他檔案搜尋不到金鑰值。
- [x] 4.3 [after: 4.1] (依賴理由：說明接在 4.1 的偏好設定檔與 `makePlatformBindings` 之後) 依 design「App 語言與偏好設定」的「設定檔毀損」與「Coordinator、導覽與啟動階段」，在設定檔毀損而恢復成預設值之後，於開啟一般介面之前說明一次；收集紀錄的選擇另外保存，不受影響。讓 spec「Damaged preferences are reset to the defaults and explained」與「The Android coordinators own navigation and launch presentation」的啟動順序成立。驗證：JVM 測試以讀不懂的檔案涵蓋「讀到預設值並留下紀錄」、「紀錄寫不進去時原本的內容還在」、「第二次毀損時再留一次紀錄」與「同一次執行不留兩次」；`SettingsResetNoticeTest` 涵蓋看過之後刪除紀錄、刪不掉時下次再說明；instrumented 測試涵蓋說明在首次使用頁之前、旋轉與返回不略過、看過後重開不再出現、訂單不變、帳本打不開時先顯示帳本的畫面；兩倍字級與 TalkBack 可以讀完並按到按鈕；拿掉留下紀錄的那一行、讓看過之後不刪除紀錄，對應的測試都失敗，還原後通過 (紀錄)。

## 5. 後端請求

- [x] 5.1 [after: 2.6] (依賴理由：都要在 `ParityFixtures.kt` 登記案例表，也都改 `:bridge`) 依 design「Android 經同一個後端取得匯率、模型選單與 AI 摘要的憑證」與「平台綁定：換掉 `14` 的暫時實作」新增 `shared/network/` (`:network`，Android target，依賴 `:capabilities` 與 `:data`) 的 `BackendClient`、`AppCheckTokenSource` 介面、`ExchangeRateProvider` 與 `CurrencyCatalogProvider`，由 `:bridge` 的 androidMain 依賴並註冊。後端的案例表與契約樣本以 `03-ios-backend-credentials` 為準。
  - 回應的解碼忽略不認得的欄位，匯率以 `shared/backend-contract/README.md` 的寫法檢查整段文字，選填的 `source` 放進結果；在 `ParityFixtures.kt` 把 `currency-catalog-cases`、`exchange-rate-cases` 與 `backend-client-cases` 登記到 `fixturesByModule` 的 `:network`，模組套用 `buyledger.parity-fixtures`；`shared/README.md` 的案例表說明與 `shared/CLAUDE.md` 的匯率規則一起改成現況。
  - 讓 spec「Responses of a later backend stay readable」(MODIFIED) 的匯率與幣別清單部分，以及 `03-ios-backend-credentials` 建立的「Every backend request goes through one client that attaches an App Check token」與「Exchange rates and the currency list come from the backend」在 Android 成立。
  - 驗證：以 Ktor `MockEngine` 與假的 token 來源執行 `backend-client-cases.json` 的每一列，「error classification」中後端請求的六列都有測試；`currency-catalog-cases.json`、`exchange-rate-cases.json` 與 `shared/backend-contract/` 的樣本全部通過，含空結果或失敗不清空快取；匯率與幣別清單的樣本和 `future/` 的同一份讀出相同的結果，暫時關掉忽略設定時測試失敗；spec「rate text」的每一列都有測試；主機為空或含不允許的字元時沒有送出請求；以假 token 搜尋網址、錯誤與 log 沒有結果；`cd shared && ./gradlew check` 0 失敗 (`checkModuleLayers` 依 `02` 的分層表允許 `:network` 依賴第 0 至 2 層)；`:bridge` 的 iOS 依賴沒有 `:network`，Swift 介面摘要沒有變動。
- [x] 5.2 [after: 5.1] (依賴理由：同一個模組，且用到 `BackendClient`) 依 design「Android 經同一個後端取得匯率、模型選單與 AI 摘要的憑證」在 `:network` 實作 `BackendAIService`：每次取得憑證都以 Tink 產生新的金鑰對並解開 `sealedKey`，回傳種類的原文、`SecretText` 與 `expiresAfter`；另取得模型選單，交出全部供應商，這個版本不支援的由共用模組以 `AIModelMenu.provider(id)` 略過。讓 spec「An issued provider credential stays in the memory of the app」(MODIFIED) 的「Opening the shared sample」與「Responses of a later backend stay readable」(MODIFIED) 在 Android 成立。驗證：從 `shared/backend-contract/sealed-key.json` 的私鑰導出的公鑰和樣本相同，並解出樣本寫明的明文，換私鑰或換 `info` 都視為回應無法解析；連續兩次請求送出的公鑰不同；三份憑證樣本 (`access_token`、`api_key` 與不認得的種類) 和 `future/` 的同一份讀出相同的結果；以假憑證搜尋錯誤與 log 沒有結果；`cd shared && ./gradlew check` 0 失敗。
- [x] 5.3 [after: 2.6] (依賴理由：`app/build.gradle.kts` 由 2.4 先改完) 依 design「建置設定：後端主機與 Firebase 識別碼」把六個 Gradle 屬性寫進 `BuildConfig`，加上 `requireBackendSettings` 與 `:app:checkPlayBundle`。讓 spec「The backend host is a build setting of each configuration」(MODIFIED) 與「A Google Play build of the Android app contains no provider credential」成立。驗證：沒有任何屬性時 `:app:assembleDebug` 與 `:app:assembleRelease` 成功；`-PrequireBackendSettings=true` 而缺少任一設定、或主機名稱含不允許的字元時失敗並指出名稱，輸出不含值；`:app:checkPlayBundle` 在放入假的 `sk-ant-` 文字時失敗並指出檔案，還原後通過；CI 的 `android` job 不需要任何設定仍通過。
  - spectra-exclude: api-key-handling / Inspecting a bundle for Google Play | 由建置工作 `:app:checkPlayBundle` 檢查，CI 每次都執行
  - spectra-exclude: api-key-handling / A key was added to the app by mistake | 由同一個建置工作檢查；以暫時放入假的金鑰文字確認會失敗，不留在測試裡
  - spectra-exclude: backend-client-access / Packaging without a production host | 由 iOS 的上傳腳本檢查，屬於 `03-ios-backend-credentials` 的範圍，以實際執行腳本確認
  - spectra-exclude: backend-client-access / Building for Google Play without the production host | 由建置工作檢查；以缺少設定執行 `:app:checkPlayBundle` 確認會失敗並指出名稱，不留在測試裡
  - spectra-exclude: backend-client-access / Building the Android app in continuous integration | 由 CI 的 `android` job 每次在沒有設定的情況下建置確認
- [x] 5.4 [after: 1.3, 4.2, 5.2, 5.3] (依賴理由：`optimized` 的 build type 與測試模組由 1.3 先建好；4.2 先改完 `makePlatformBindings`；要用 5.2 的 `BackendAIService`；和 5.3 都改 `app/build.gradle.kts`) 依 design「Android 經同一個後端取得匯率、模型選單與 AI 摘要的憑證」實作 `AppCheckTokenSource` (release 用 Play Integrity，debug 與 `optimized` 用 debug provider) 與共用的 OkHttp engine，和後端主機一起經平台綁定交給 `:bridge`，換掉匯率、幣別清單與憑證的暫時實作。App Check 使用名稱是 `app-check` 的 `FirebaseApp`，和收集紀錄用的分開。讓 spec「The attestation provider follows the build configuration」(MODIFIED) 成立。驗證：JVM 測試以假的 App Check 涵蓋取消、逾時與失敗的分類；release 的執行期相依不含 debug provider；instrumented 測試確認啟動後沒有使用需要後端的功能，也沒有同意收集時，沒有任何 `FirebaseApp`，不同意收集時取得匯率只建立 `app-check`；沒有設定時回報失敗、不送出請求也不當掉；建立 19 個 Store 的 instrumented 測試通過；以 `-PoptimizedUsesBackend=true` 建置的 `optimized` 在模擬器取得一次匯率。
  - spectra-exclude: backend-client-access / A release build on a supported iPhone | App Attest 只能由實機上從 TestFlight 安裝的 build 與正式環境確認，屬於 `03-ios-backend-credentials` 的使用者驗收
  - spectra-exclude: backend-client-access / A debug build in a simulator | 要連到測試環境的後端才觀察得到，由 `03-ios-backend-credentials` 以登記過的 debug token 手動確認
  - spectra-exclude: backend-client-access / A Google Play build on an Android phone | Play Integrity 只接受從 Google Play 安裝的 App，沒有 Android 手機時沒有驗證，見 `decisions.md`「略過 Android 實機驗證」；release 使用哪一個 provider 由 `checkReleaseModules` 檢查
  - spectra-exclude: backend-client-access / A debug build in an Android emulator | 要連到測試環境的後端才觀察得到，由 6.2 以登記過的 debug token 手動確認
- [x] 5.5 [after: 4.3, 5.4] (依賴理由：和 4.3 都改根畫面的啟動順序；和 5.4 都改 `makePlatformBindings` 與 `app/build.gradle.kts`，而且 App Check 要先移到具名的 `FirebaseApp`) 依 design「使用統計、當機與效能紀錄」實作 `TelemetryCollector`、首次使用頁、設定頁的開關、兩頁開啟隱私權政策的連結 (`13` 的「The privacy policy can be opened from the app」)、manifest 的預設關閉、`:app:checkReleasePrivacy` 與 `:app:uploadCrashlyticsMapping`，並把資料安全表單的填法寫進 `apps/android/README.md`。先確認 Performance 的建置外掛能和目前的 AGP、Kotlin 一起建置；不能時拿掉它，把網路請求的時間列為和 iOS 的差異並請使用者決定。讓 spec telemetry-transparency 的三個 Android 需求、「Usage, crash and performance records leave the device only after consent」(MODIFIED)、「The choice about records can be changed in settings」(MODIFIED) 與 android-backup-and-transfer「Cloud backup excludes order photos and device transfer includes them」(MODIFIED) 成立。驗證：
  - JVM 測試涵蓋收集紀錄的選擇的保存：同意寫不進檔案時不生效；撤回寫不進檔案時立刻生效，重新讀取時沒有同意。改成先寫入再刪除、或吞掉同意的失敗時，測試失敗，還原後通過 (紀錄)。
  - JVM 測試以假的 SDK 涵蓋 design 表中的每一格、刪除舊報告逾時、等待途中改成不同意、SDK 失敗時不影響啟動；debug、`optimized` 與沒有設定的建置使用不收集的實作。
  - instrumented 測試涵蓋首次使用頁不能略過、選擇後重開不再出現、設定頁的開關和選擇相同、旋轉時不遺失；沒有同意時沒有預設的 `FirebaseApp`。
  - 以假的識別碼建置 release：APK 內有 App ID 與 mapping 編號兩個字串資源；沒有設定時沒有 App ID，仍有 mapping 編號 (Crashlytics 啟動時一定要讀到)，而且建置成功；`:app:uploadCrashlyticsMapping` 在缺少 App ID 時失敗並指出名稱。
  - 暫時拿掉移除廣告識別碼權限的一行、不移除 `FirebaseInitProvider`，或把任何一種收集改成預設開啟時，`:app:checkReleasePrivacy` 失敗並指出名稱，還原後通過 (紀錄)；CI 的 `android` job 執行它。
  - 備份規則的測試確認雲端備份排除當機紀錄、SDK 的三個資料庫與記憶體快照。
  - spectra-exclude: telemetry-transparency / The app runs out of memory while it collects records | 測試會讓自己的行程因記憶體不足而結束，不能留在測試裡；以暫時的裝置測試在 Android 17 模擬器確認取消登記之後沒有留下快照，沒有取消時有。啟動之後立刻取消的順序由 `DeviceTelemetryCollectorTest` 驗證
  - spectra-exclude: telemetry-transparency / A library adds the advertising identifier permission | 由建置工作 `:app:checkReleasePrivacy` 檢查，CI 與出 Play build 都會執行；以暫時拿掉移除權限的一行確認會失敗，不留在測試裡
  - spectra-exclude: telemetry-transparency / A change adds a telemetry library | 文件要和程式碼一起更新的規定，由審查與「文件同步」的檢查確認

## 6. 整合

- [x] 6.1 [after: 3.1, 3.2, 3.3, 3.4, 3.5, 4.3] (依賴理由：每個 Route 都寫好才能全部接上；App 鎖與語言的流程要用真的偏好與驗證，啟動順序由 4.3 定案) 把五組的 Route 接進 `AppScreen`，刪除空的占位畫面，寫跨畫面的流程測試 (切換分頁、App 鎖、寬螢幕的內容寬度)，並完成 iOS UI 測試對照表的其餘列。讓 spec「The Android coordinators own navigation and launch presentation」、「The Android lock screen replaces the content and keeps its state」與「A screen holds its shared store across configuration changes」(MODIFIED) 用到真的畫面的情境成立。驗證：搜尋不到占位畫面；從清單、客戶名單、總覽與分析進入訂單的每一條路徑都有測試，訂單分頁還沒開過時也成立；收單日是昨天的開團在啟動後停在總覽時就已停止收單；開團詳情在行程終止後還原到同一個開團；訂單表單在鎖定時不顯示，解鎖後輸入還在；每個表單有修改時返回都會先問；對照表沒有空白列；最近使用畫面在 API 31 與最新版的模擬器以截圖確認；接好的畫面以 UI automation 的截圖看過，結果寫進紀錄。
  - spectra-exclude: android-app / A platform capability is not supplied | 編譯期的保證：四組平台綁定的欄位都沒有預設值，少交一個能力時 `:app` 不能編譯；以暫時拿掉一個參數的方式確認，不留在測試裡
  - spectra-exclude: ci-guardrails / An unintended visual change | 由 CI 的 `:app:validateDebugScreenshotTest` 比對；以暫時改一個顏色的方式確認只有用到它的三張不符，不留在測試裡
  - spectra-exclude: ci-guardrails / A reference recorded on a developer machine | 跨機器的比對只在 CI 觀察得到，由 `android` job 每次執行同一個比對
  - spectra-exclude: ci-guardrails / Different Gradle wrapper versions | 由建置工作 `checkBuildVersions` 檢查並在 CI 執行；以暫時改版本的方式確認會失敗，不留在測試裡
  - spectra-exclude: ci-guardrails / A debug-only module reaches the release build | 由建置工作 `checkReleaseModules` 檢查，release 建置一定會先執行它；以暫時加入依賴的方式確認會失敗，不留在測試裡
  - spectra-exclude: motion-preference-adaptation / Press feedback animation is suppressed | iOS 按壓樣式在畫面上的動畫，單元測試觀察不到；宣告處有沒有判斷偏好由守門掃描檢查
  - spectra-exclude: motion-preference-adaptation / Animation is unchanged when the preference is off | 和上一項相同；縮放動畫在偏好關閉時維持原樣由 `BLPhotoViewerTests` 驗證
  - spectra-exclude: persistence-failure-recovery / Failure is readable in a release build | iOS 系統紀錄的隱私標示只在 release 遮蔽內容，測試行程觀察不到；每一處都標為公開由審查確認
  - spectra-exclude: persistence-failure-recovery / Diagnostics are not uploaded before crash reporting is configured | 單元測試與 UI 測試模式不設定 Firebase，走不到這段先後順序；唯一的上傳呼叫排在設定之後，由審查確認
  - spectra-exclude: persistence-failure-recovery / Diagnostic upload is injectable | 編譯期的保證：上傳能力是 `AppPlatform` 的必填欄位，測試一律交出不上傳的實作
  - spectra-exclude: material-and-bar-treatment / Order detail content extends beneath its title region | 系統導覽列與捲動內容的行為，App 沒有自己畫標題區域
  - spectra-exclude: system-component-preference / Hand-built search field is replaced by the system presentation | 程式碼結構的規定，由 `InputFieldConventionScanTests` 限定系統搜尋與文字輸入欄能出現的檔案
  - spectra-exclude: system-component-preference / Decorative shapes remain permitted | 准許的寫法，沒有可以斷言的行為
  - spectra-exclude: system-component-preference / Search presentation restores its full behavior set | 取消、搜尋鍵與聽寫由系統的搜尋元件提供；只有共用的搜尋入口能使用它，由 `InputFieldConventionScanTests` 檢查
  - spectra-exclude: system-component-preference / Settings rows restore press feedback | 按壓的高亮由系統的表單列提供，UI 測試觀察不到
- [x] 6.2 [after: 1.4, 5.4, 6.1] (依賴理由：連測試環境要有 1.4 的設定與 5.4 的 App 驗證；設定頁與匯率頁由 6.1 接好) 加上 `03-ios-backend-credentials` 與 `13` 帶來的畫面：設定頁的模型選單、從未取得選單時的重試與自填金鑰，匯率頁的來源與更新時間，後端連不上與 App 驗證失敗的訊息，AI 摘要的失敗訊息。讓 api-key-handling 的「A typed key after the app process ended on Android」成立。驗證：Compose UI 測試涵蓋模型選單、重試、輸入中的金鑰在行程重建後不存在、儲存失敗時保留輸入、匯率頁有 `source` 時顯示來源與更新時間而沒有時只顯示更新時間、兩種失敗的訊息；debug build 在設定頁從測試環境取得模型選單，飛航模式下仍列出上次的選單，並實測匯率頁與報價頁的計算，截圖寫進紀錄。
- [ ] 6.3 [after: 6.2] (依賴理由：要用發放的憑證與自填的金鑰；AI 摘要最後接，不擋其他畫面) 依 design「平台綁定：換掉 `14` 的暫時實作」以 LKAIKit 的 Android 版實作 `LKAISummaryGenerator` 並接上「訂單」分頁的 AI 摘要：先查 LKAIKit 的 `kotlin/CHANGELOG.md` 選定版本 (支援 access token 的版本，和 `04-ai-access-tokens` 選定的相同)，確認能以指向空目錄的 `GRADLE_USER_HOME` 從 Maven Central 解析，再讓 `:network` 的 Ktor 與 5.4 加入的 OkHttp engine 和它使用相同的版本；刪除空的 `platform/unavailable/` 與它的測試。讓 spec「The AI summary on Android behaves as on iOS」與「Both platforms start the shared modules from one module list」(MODIFIED) 成立。驗證：
  - `LKAISummaryGenerator` 的 JVM 測試以 Ktor `MockEngine` 涵蓋串流、每一種 `LKAIException` 的對應與取消，並以 `ai-summary-failure-cases.json` 的每一列比對文字片段與失敗類別，其中 `InvalidApiKey` 與 `PermissionDenied` 回報不同的失敗，只有前者讓共用程式碼換新發放的憑證；`access_token` 只出現在 `Authorization` 標頭，`api_key` 只出現在 `x-api-key` 標頭。
  - 正式的 engine 讀取逾時是 60 秒、沒有開啟轉址；帶 `developerMessage` 的 `InvalidRequest`、帶 `detail` 的 `Refused`、帶 `reason` 的 `InvalidResponse` 與帶 `cause` 的 `Transport`，寫進 log 的內容只有 `message`，回傳的失敗也不含這些文字。
  - 模擬器連測試環境，以發放的憑證產生一次摘要，儲存自填金鑰後再產生一次 (期間沒有向後端取憑證)，清除後回到發放的憑證 (截圖寫進紀錄)；重開 App 後的第一次摘要重新向後端取得憑證，App 資料目錄的所有檔案搜尋不到它；並在 `optimized` 產生一次。
  - `platform/unavailable/` 不存在；`:app` 少交一個能力時編譯失敗，還原後通過 (紀錄)。
  - spectra-exclude: android-app / No temporary binding remains | 原始碼目錄的狀態，以搜尋 `platform/unavailable` 確認不存在
  - spectra-exclude: api-key-handling / Searching an Android device for the credential | 要真的取得憑證並讀取裝置上的檔案；在模擬器連測試環境產生總結後搜尋 App 的資料目錄，結果寫進紀錄
- [x] 6.4 [after: 6.3] (依賴理由：要用 6.3 的 `LKAISummaryGenerator`) 依 design「選單內的每個模型先以 Android 的請求實測」實測選單內的每個模型，讓 `01-backend-service` 建立的「The backend provides the menu of selectable AI models」對新平台的要求成立。開始前先告訴使用者費用的上限。驗證：每一次的第一段文字與完成的秒數、字數，以及有沒有失敗寫進紀錄；一個模型六次都在 30 秒內完成而且沒有失敗才算通過；有模型沒通過時，把 design 列出的三種做法交給使用者決定，以 `/spectra-ingest` 更新後才進 7.1；`git status --short` 沒有探針測試。
- [x] 6.5 [after: 5.5, 6.1] (依賴理由：檢查全部接好的畫面，含 4.3 與 5.5 的兩個啟動畫面；不依賴 LKAIKit) 依 design「視覺、元件與無障礙守門」檢查全部畫面的 TalkBack 說明 (含圖表)、48 dp 觸控目標與 200% 字級；6.2 與 6.3 新增的畫面在各自的 task 補同樣的檢查。讓 spec「Android screens support TalkBack and large text」成立。驗證：semantics 斷言的 Compose UI 測試；在模擬器開啟 TalkBack 走過總覽、訂單清單、訂單詳情、訂單表單與分析，確認圖表能先唸摘要再逐點唸；另外在沒有設定螢幕鎖的裝置開啟 App 鎖定，確認鎖定畫面的失敗原因會唸出來 (紀錄)。
- [x] 6.6 [after: 1.5, 5.5, 6.2] (依賴理由：要用 1.5 選定的工具；5.5 與 6.2 之後畫面不再大改) 每個畫面錄製截圖參考圖 (淺色、深色) 並逐張審查，截圖比對接進 CI 的 `android` job。讓 spec「Android screen references are compared in continuous integration」與「Android checks run when the Android app or the shared modules change」(MODIFIED，只改 iOS 的字串目錄時也執行) 成立。驗證：本機與 CI 的比對都通過；故意改一個 token 時本機的比對失敗，參考圖不同時 CI 的比對失敗 (紀錄)。

## 7. 文件、驗收與合併

- [x] 7.1 [after: 6.4, 6.5, 6.6] (依賴理由：文件要描述最終的畫面、綁定與可用的模型) 更新 `apps/android/README.md` (專案結構、畫面與平台綁定、後端主機與 Firebase 的 Gradle 屬性、`requireBackendSettings` 與 `:app:checkPlayBundle`、收集紀錄的範圍與確認步驟、上傳 mapping、資料安全表單的填法、debug token 的登記、發放與自填金鑰的保存方式、截圖測試的更新方式、格式化與導覽案例表)、`apps/android/CLAUDE.md` (App Check 的初始化時機、收集紀錄的兩個 `FirebaseApp` 與預設關閉、設定檔毀損的處理、根畫面的 Store、先問再關與登記、偏好的第一次讀取、草稿保存與衝突、照片載入與佔位圖、截圖工具、行事曆歸屬的硬規則)、`apps/backend/README.md` (兩個環境接受的平台加上 Android)、`shared/README.md` 與 `shared/CLAUDE.md` (`:network`、`BackendClient` 是後端請求的唯一出口、`formatting-cases.json`、`navigation-cases.json` 由人工維護、`:debug-support` 也由 Android 的 instrumented 測試依賴、改後端請求的規則時兩個平台一起改 `backend-client-cases.json`)、`.claude/rules/ios-integrations.md` (提醒由表單的共用 Store 直接要求)、root `README.md` (專案結構、遷移進度)。`.archify/` 的架構圖不屬於這個任務：兩個平台都合併進 `features/kmp-3.0.0` 之後，使用者決定重畫並納入 Android，隨合併回 `main` 的 PR #78 更新 (見 `decisions.md`「重畫架構圖」)。依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：主對話內容審查；文件沒有主機名稱、Firebase 識別碼、Key 或 debug token。
- [x] 7.2 [after: 7.1] (依賴理由：回歸跑在全部改動之後) 主對話依序跑 `cd shared && ./gradlew check`、`cd apps/android && ./gradlew :app:testDebugUnitTest :app:lintDebug :app:assembleRelease` 與截圖比對、instrumented 與 Compose UI 測試 (模擬器)、`apps/android/optimized-test/` 的全部流程、iOS 單元測試與 snapshot，以及受影響的 iOS UI 測試類別 (`CampaignEditUITests`、`CampaignEditDateRowUITests`，加上畫面組新增的共用修改影響到的類別)。裝置測試全部執行過一次之後，每次修改只重跑受影響的類別 (`14` 的 `decisions.md`「任務的勾選」)。驗證：除了已決定不處理的 issue #19 之外 0 失敗，而且執行數大於 0；紀錄列出執行的 UI 測試類別與選擇的理由。
- [x] 7.3 [after: 7.2] (依賴理由：審查最終 diff) 審查本 change 的整體 diff (分工見本檔開頭，含架構審查)，另跑 `/spectra-audit` 檢查憑證、加密與 log。驗證：審查結果與取捨寫進紀錄。
- [x] 7.4 [after: 7.3] (依賴理由：審查之後才有完整的清單) **使用者**：確認 `decisions.md`「和 iOS 不同的地方」中 2026-12-27 之後新增的項目 (之前的已經確認)。主對話先列出每一項。驗證：使用者的答覆寫進紀錄。
- [x] 7.8 [after: 7.4] (依賴理由：依使用者的答覆修改) 依 `decisions.md`「7.4 要給使用者確認的差異」修改兩個平台：帳本不能使用時的文案，iOS 分辨檢查做不完與帳本有問題，以及訂購提醒建立、更新、移除的成功提示；先以 `/spectra-ingest` 更新規格與 design。驗證：共用 Store、iOS 與 Android 的測試涵蓋三種成功提示、沒有改到提醒時不提示、失敗時仍是要按掉的視窗，以及檢查做不完時不寫成帳本有問題；中英文的文字由跨平台文字測試比對；受影響的截圖重新審查。
- [ ] 7.9 [after: 7.4] (依賴理由：依使用者的答覆修改) 依同一節修改 Android：由 `FirebaseInitProvider` 自動啟動 Firebase、同意當下開始收集執行速度，同時有指紋與臉部硬體時改用系統提供的文字；先以 `/spectra-ingest` 更新規格與 design，`:app:checkReleasePrivacy`、`apps/android/CLAUDE.md`、`README.md` 與隱私權政策的文字一起改。驗證：在模擬器以 release 確認同意前沒有送出任何紀錄、同意前的網路請求在同意後也沒有送出、同意後的啟動有記錄 App 啟動時間；沒有設定 Firebase 的建置照常啟動；部署隱私權政策前先取得使用者同意。
- [ ] 7.5 [after: 7.8, 7.9] (依賴理由：確認的是最終程式，要含 7.4 可能要求的修改) 依 design「發佈與正式版前的檢查」：7.1 至 7.4 帶來的修正經自己的 PR 合併，這一步不 archive；從審查過的提交建出 release，還沒有上傳金鑰時以 debug 金鑰簽署，只用於模擬器。上傳到 Google Play，以及上傳前在 Play Console、Firebase 與 GitHub 的設定不是 task (見 `decisions.md`「上傳到 Google Play 不作為 task」)。驗證：`:app:checkPlayBundle -PrequireBackendSettings=true` 通過；在模擬器以同一個提交的 release 確認可以啟動、沒有同意時沒有收集與上傳，並走完一輪代購流程 (開團、接單、對帳)；需要 Android 手機的項目略過，清單與影響在 `decisions.md`「略過 Android 實機驗證」。不通過時修正後重做本 task。
- 7.6 (發佈正式版) 已移除：發佈由使用者操作、結果由商店審核決定，不作為 task。理由見 `decisions.md`「正式版的發佈不作為 task」。
- [ ] 7.7 [after: 7.4, 7.5] (依賴理由：依固定收尾順序，archive 在最後；不等合併回 `main`、上傳與正式版的發佈) 7.4 與 7.5 完成，而且 `14` 的封存 PR 已合併進基準分支之後，在 `features/kmp-3.0.0` 切出的短命分支 archive 本 change 並開 PR；feature branch 已經合併回 `main` 時改以 `main` 為基準。同一個 PR 更新 root `README.md` 的遷移進度。驗證：封存的產出以 `spectra validate --all` 檢查沒有新的警告；PR 的審查與 CI 通過；`git branch -r` 沒有 `kmp/` 開頭的分支。
