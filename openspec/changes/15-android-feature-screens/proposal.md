## Why

KMP 遷移的 Phase 5 第二段：在 `14` 的基礎上，把 iOS 已經搬到共用 Store 的所有畫面 (`09` 至 `12`) 以 Compose 與 LeoKit 實作成 Android 版本，並把 `14` 回報不可用的暫時綁定逐一換成真的。商業邏輯、公式與資料規則都在共用模組與共用案例表，Android 只寫畫面、導覽與平台能力。發放憑證與模型選單的共用規則在 `03-ios-backend-credentials` 建立，自填金鑰在 `13` 加上；本 change 和 `14` 一起開發，在 iOS 3.0.0 送審之前以同兩個 PR 合併進 `features/kmp-3.0.0` (使用者決定，2026-12-28)。

資料安全條件：Android 從空資料開始；使用統計、當機與效能紀錄在使用者同意之後才收集 (使用者決定 (2026-12-27))；本 change 對共用模組的改動限於行事曆提醒 (請求帶開團識別碼，由開團的 Store 直接要求)、訂單草稿 (儲存進行中保存的草稿還原後不重複新增)、暫存照片 (由訂單表單的 Store 刪除)，以及供 Android 使用的介面，不改資料格式與寫入的規則，以 iOS 單元測試、snapshot 與受影響的 UI 測試類別確認；行事曆事件在移除前先驗證歸屬，不會刪到還原後不相干的事件；訂單在別處被改過時顯示衝突畫面，不覆蓋。新增的 `:network` 只有 Android 使用。回退方式：還沒有上傳任何 build，不需要停用；共用模組的改動以 revert 該 PR 回退。

## What Changes

- 開工閘門：截圖工具先採用 Compose Preview Screenshot Testing (使用者決定 (2026-12-22))，以「本機與 CI 結果相同、能繪製正體中文」試錄確認；逐份盤點由 iOS 畫面層承擔的需求，Android 要實作的以 `/spectra-ingest` 補進 delta。
- 導覽：沿用 `12` 的 Coordinator 名稱與職責，以及 `14` 的 Navigation 3 與 `StoreViewModel`；總覽、訂單、開團與分析的 Store 在資料可以使用時就建立並常駐，和 iOS 相同；啟動階段依 `14` 的 `AppSessionStore` (Android 沒有舊資料，不出現匯入與資料遷移入口)；App 鎖以鎖定畫面取代主內容，sheet 與對話框也不顯示，解鎖後輸入還在；開啟時最近使用畫面不顯示帳本內容；畫面關閉後寫入失敗時，由根畫面通知一次。導覽的規則寫成人工維護的案例表 `navigation-cases.json`。
- 表單：返回鍵、返回手勢與 sheet 的下滑先問共用 Store，有未儲存的內容時確認後才關閉；鍵盤、焦點與數字欄的行為依既有規格。
- 平台綁定：偏好設定 (DataStore 在啟動前讀好，冷啟動時第一個畫面就是鎖定；規則與案例表共用；設定檔毀損時恢復成預設值並說明一次；語言以系統的個別 App 語言為唯一來源，第一次開啟跟隨系統)、前景與時間變更事件、生物辨識、開啟系統設定、照片 (Photo Picker，依共用的正規化數值，以路徑交給 Store)、行事曆提醒 (`CalendarContract`，移除前驗證事件歸屬)、匯率、幣別清單與後端的 AI 服務 (新的共用模組 `:network`，由 `:bridge` 的 Android 部分組裝；重試、錯誤分類與解碼以 iOS 使用的同一份案例表與後端的契約樣本驗證，並讀得懂日後多出來的欄位)。
- 金鑰由 BuyLedger 後端提供 (使用者決定 (2026-12-24))：Android App 不含任何供應商的金鑰，以 Firebase App Check (Play Integrity) 向同一個後端取得匯率、模型選單與 AI 摘要的憑證；發放的憑證最多 1 小時失效，只放記憶體 (使用者決定 (2026-12-26))。後端主機與 Firebase 識別碼以 Gradle 屬性提供，出 Play build 時缺少就讓建置失敗。
- 使用統計、當機與效能紀錄 (使用者決定 (2026-12-27))：和 iOS 收集相同的種類，以 Firebase Analytics、Crashlytics 與 Performance 收集。沿用 `13` 的首次使用頁取得同意，設定頁可以更改；同意之前不啟動這些 SDK，也不使用廣告識別碼。測試、debug 與沒有設定 Firebase 的建置都不收集。
- 自填的 AI 摘要金鑰存在 Google 的 Block Store (使用者選定)，以供應商的 `id` 為鍵，雲端備份只在有端對端加密時開啟；輸入中的金鑰不進保存的畫面狀態。
- 訂單編輯草稿：行程被系統終止後還原 (使用者決定)，其他表單不保存。草稿由共用 Store 提供，帶著編輯前的基底與照片雜湊，還原後訂單在別處被改過時仍會發現衝突。
- 提醒與暫存照片改由共用 Store 處理：開團表單在存檔的同一個寫入內要求提醒，結果由要求的那個視窗顯示；不會存檔的照片由訂單表單的 Store 刪除。iOS 的 Coordinator 不再轉送；iOS 看得出來的改變只有兩項：沒有行事曆權限時關閉提醒或刪除開團會告知事件還在，以及近 8 週沒有訂單時熱度圖的朗讀。
- 訂單編輯的衝突：訂單在別處被改過、被刪除，或合併的來源變動時，顯示和 iOS 相同的畫面，由使用者決定如何繼續。
- 畫面 (依 iOS 的搬移順序分組)：導覽與設定、主檔 (含付款方式更正)、開團 (含提醒)、訂單 (清單、詳情、編輯與照片、合併、批次)、統計與工具 (儀表板、分析、匯率、報價)；格式化以 Swift 錄製的案例表驗證；圖表寫在 App 設計系統，LeoKit 沒有的顏色與圖表尺寸各集中在一個檔案。
- AI 摘要：使用者決定 Android 也提供 (2026-12-22)，以 LKAIKit 的 Android 版實作 `AISummaryGenerator`，獨立成最後一組，不擋其他畫面；後端選單內的每個模型先以 Android 的請求實測，通過後才出 build。
- 備份：3.0.0 沒有備份、還原與匯出的畫面，App 內也不提系統的自動備份 (使用者決定 (2026-12-27))；系統的自動備份與換機轉移照 `14` 的規則保留。還原後照片不在時以佔位圖顯示。
- 守門：Android 畫面只用 LeoKit tokens，Material 3 元件只在 App 設計系統內使用 (掃描測試)；兩份字串檔檢查位置參數、複數與百分比的寫法；截圖參考圖在 CI 比對；TalkBack 與大字級。
- 開工檢查：各項問題 (縮減過的 release 變體的行為測試、儲存進行中的草稿、導覽案例表、iOS UI 測試的逐條對照、暫存照片與提醒的歸屬) 的做法寫在 `design.md`，代替使用者做的決定與和 iOS 不同的地方寫在 `decisions.md`。
- release 在模擬器確認 (需要 Android 手機的項目略過) 後 archive，不等 feature branch 合併回 `main`；上傳到 Google Play 與正式版的發佈不屬於本 change；上架順序由使用者決定 (2026-12-22)：iOS 先上架 3.0.0，Android 之後以 3.0.0 作為第一個正式版上架 Google Play。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `android-app`: Coordinator 與啟動階段、根畫面的 Store、鎖定畫面、表單的關閉與輸入、字串、所有平台綁定、設定檔毀損的說明、照片、行事曆的歸屬驗證、語言、訂單編輯草稿與衝突畫面、App 鎖的最近使用畫面、格式化、AI 摘要、無障礙
- `android-backup-and-transfer`: 雲端備份另外排除當機紀錄與記憶體快照
- `app-lock`: 解鎖提示的名稱依平台，Android 不出現 Face ID 與 Touch ID
- `app-localization`: Android 的語言以系統的個別 App 語言為唯一來源，第一次開啟跟隨系統
- `chart-accessibility`: 圖表的摘要與逐點朗讀改成平台中立的寫法
- `shared-presentation-store`: 提醒這類 App 層級的工作由 Store 直接要求，結果由佇列送回 Store
- `campaign-calendar-reminder`: 提醒在表單存檔的同一個寫入內要求，結果由要求的視窗顯示一次；建立、更新與移除成功時以短暫的訊息告知
- `primary-store-switch`: iOS 啟動時帳本的完整性檢查做不完時不當成毀損，不自動移開，說明和打不開相同
- `leokit-adoption`: Android 畫面只用 LeoKit tokens，Material 3 元件只在 App 設計系統內；整個檔案的例外只有色盤與圖表尺寸
- `ci-guardrails`: Android 畫面的截圖參考圖在 CI 比對
- `api-key-handling`: 自填與發放的 AI 摘要金鑰在 Android 的保存方式；Play build 不含供應商的金鑰
- `backend-client-access`: Android 以 Play Integrity 驗證、以 Gradle 屬性設定後端主機；兩個平台都以契約樣本與它的未來版測試
- `interface-consistency`: Android 在系統結束行程後返回時還原分頁與返回堆疊，其他啟動和 iOS 一樣回到總覽
- `order-photo-attachments`: 照片檢視在 iOS 推入表單的導覽堆疊，在 Android 蓋住整個視窗；保留的照片已沒有訂單引用、檔案也不在時才擋住儲存
- `sheet-nested-presentation`: 表單內的選擇器、新增項目、照片檢視與多步驟表單在 Android 的呈現方式
- `navigation-path-integrity`: Android 表單上方可以開啟對話框或選擇器，同一層仍只有一個
- `system-component-preference`: Android 以 LeoKit 與 Compose 的元件為優先，缺少的元件放在 App 設計系統
- `standard-navigation-affordance`: Android 新增選項的名稱欄可以放在對話框
- `telemetry-transparency`: Android 在同意之後才收集使用統計、當機與效能紀錄，不使用廣告識別碼，資料安全表單和實際收集的內容一致
- `persistence-failure-recovery`: Android 帳本打不開時在系統 log 記下原因與例外的型別，不記例外的訊息
- `material-and-bar-treatment`: Android 的標題列與分頁列使用主題的底色，不仿造材質
- `keyboard-dismissal-paths`: Android 開啟選擇器與日期時由那個操作清除焦點
- `motion-preference-adaptation`: Android 依系統的動畫長度倍率，移除動畫時直接到達最後的樣子

## Impact

- Affected specs: `android-app`、`android-backup-and-transfer`、`app-lock`、`app-localization`、`chart-accessibility`、`shared-presentation-store`、`campaign-calendar-reminder`、`primary-store-switch`、`leokit-adoption`、`ci-guardrails`、`api-key-handling`、`backend-client-access`、`interface-consistency`、`order-photo-attachments`、`sheet-nested-presentation`、`navigation-path-integrity`、`system-component-preference`、`standard-navigation-affordance`、`telemetry-transparency`、`persistence-failure-recovery`、`material-and-bar-treatment`、`keyboard-dismissal-paths`、`motion-preference-adaptation`
- Affected code:
  - New: `shared/network/` (`:network` 模組，Android target)、`shared/fixtures/platform/formatting-cases.json`、`shared/fixtures/platform/navigation-cases.json`、`apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/` 下各 feature 的 Compose 畫面、`ui/navigation/` 的 Coordinator、`ui/format/`、`ui/designsystem/` (含圖表、色盤與圖示)、`platform/` 下各平台綁定與照片載入 (Block Store 的憑證儲存、App Check 的 token 來源、LKAIKit 的 `AISummaryGenerator`、`platform/telemetry/` 的收集開關)、`ui/launch/` 的首次使用頁與設定恢復預設的說明、對應的 JVM、instrumented、Compose UI 測試與截圖參考圖
  - Modified: `shared/capabilities/`、`shared/data/` 與 `shared/presentation/` (行事曆提醒、草稿、暫存照片、供預覽與測試使用的建構子)、`shared/bridge/` (Android 的入口與 `:network` 的組裝、`api/BuyLedgerShared.swift-api.txt`)、`apps/ios/` (`SharedCalendarReminderScheduler` 的簽章、開團與訂單的 Coordinator 不再轉送提醒與暫存照片、格式化案例表的錄製測試、啟動判斷與帳本不能使用的畫面、開團的成功提示與設計系統的 `blToast`)、`shared/settings.gradle.kts` (加入 `:network`)、`shared/build-logic/` (登記案例表)、`shared/gradle/libs.versions.toml` (Ktor 與 Tink 的釘選版本)、`apps/android/app/build.gradle.kts` (建置設定、Play build 與 manifest 的檢查、上傳 mapping)、`AndroidManifest.xml` (網路與行事曆權限、生物辨識、移除廣告識別碼的權限並預設不收集)、`res/xml/` 的備份規則、`res/` (字串)、`apps/android/gradle/app.versions.toml` (LKAIKit Android、Block Store、Biometric、Firebase BoM 與 Performance 外掛的釘選版本)；刪除 `platform/unavailable/`；`.github/workflows/ci.yml` (截圖比對)、`apps/android/README.md`、`apps/android/CLAUDE.md`、`apps/backend/README.md`、`shared/README.md`、`shared/CLAUDE.md`、`.claude/rules/ios-integrations.md`、`.claude/rules/ios-data-migration.md`、`.claude/rules/ios-navigation.md`、`README.md`
  - 外部 (使用者操作)：Firebase 的 Android App 與模擬器的 debug token 登記、Google Analytics 的資料串流、GitHub 測試環境的 `FIREBASE_ANDROID_APP_ID`
