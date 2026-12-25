## Summary

Phase 4 第二段：建立 `:capabilities` 模組與第一批平台能力介面，再依 `09` 定下的寫法把六個葉節點畫面 (「更多」下的「匯率」與「報價」、「總覽」與「分析」分頁、AI 摘要、「更多」下的「設定」) 逐一換成 Kotlin Store，再改用 LeoKit。會決定保存值的規則搬進共用程式碼，留在 Swift 的規則逐條列出並錄成案例表；這些畫面改用 Kotlin 公式後，對應的 Swift 公式刪除。

## Motivation

`09` 用客戶清單驗證了 Store、宿主與共存機制。葉節點畫面只被父層呈現、不呈現其他 feature 的子畫面，是接下來風險最低的一批；它們也帶出 Phase 4 需要的平台能力：

- 匯率與幣別清單需要網路：iOS 沿用既有 Swift Service，Android 在 `15` 以 Ktor 實作。
- AI 摘要以串流回傳文字：iOS 經 LKAIKit，Android 在 `15` 提供 (使用者已決定 Android 第一版提供 AI 摘要)。
- 設定存在平台端 (iOS 的 UserDefaults)，計畫決定不搬進共用資料庫。
- App 鎖需要生物辨識；總覽與分析需要曆法、回到前景與重大時間變更的訊號。

架構審查 (2026-12-22) 指出原設計的介面放在 `:presentation` (`:network` 只能反向依賴表現層)、設定的變更串流要 Swift 回傳 Kotlin `Flow`、規則留在 Swift Service 讓 Android 重寫，也漏了時間訊號、Root 流程的改接與第二個試點。這一批把平台能力的位置與形狀定下，`11`、`12`、`13` 與 Android 都沿用。

資料安全條件：六個畫面中只有「設定」會寫入 (UserDefaults 的偏好設定)，key 與值的格式不變，寫入規則以 Swift 錄製的案例表鎖定；帳本資料的讀寫路徑不變 (共用資料庫為主，寫入經 `09` 的 Kotlin 提交佇列，寫回 SwiftData 由 Swift 的寫入協調者執行)。回退方式：裝回前一個 3.0.0 build 或 2.8.0；偏好設定的 key 與格式未變，舊版照常讀取。

## Proposed Solution

- `:capabilities` (只依賴 `:core-model`)：`ExchangeRateProvider`、`CurrencyCatalogProvider`、`AiSummaryGenerator`、`BuiltInCredentialReader`、`PreferenceStorage`、`BiometricAuthenticator`、`LedgerCalendarSource`、`AppEnvironmentEvents`；要等待的成員是 `suspend`，串流與平台推送的事件經 Kotlin 提供的推送物件，失敗一律是值。共用規則：`PreferencesCodec` 與 `PreferencesRepository`、AI 供應商目錄、`AiCredentialResolver`、`SecretText`。
- Swift 實作：通用的放 `Core/Platform/`，帶 Feature 型別的放各 Service 旁，`App/` 依能力分組加進 `09` 的 `IosPlatformBindings` (寫回不在其中，仍由 `attachWriteBack(_:)` 接上)。
- 啟動順序：UI 測試的重設移到 `initKoin` 之前，因為偏好設定在共用容器啟動時就讀取。
- 查詢來源：`09` 的 `LedgerQueries` 加主檔目錄與開團兩個屬性，連同 Debug 的故障入口，供報價、總覽與分析使用。
- 焦點：在 `09` 的宿主加入聚焦欄位與由狀態推導焦點的函式，報價是第一個使用的畫面。
- 案例表：偏好設定、幣別清單、匯率三份 (`shared/fixtures/platform/`)，由 Swift 錄製；偏好設定兩邊都驗，另兩份留給 `15`。
- 四組搬移 (Store 改接合成一批，套 LeoKit 每組一個提交)：
  1. 匯率與報價 (第二個試點：輸入綁定與父子組合)。
  2. 總覽與分析 (環境訊號、每次計算讀曆法)。
  3. AI 摘要 (帶參數的工廠，30 秒上限與截斷在 Store)。
  4. 設定 (偏好變更經輸出回到 Root；資料遷移狀態頁維持 Swift)。
- 刪除已被 Kotlin 取代的 Swift 公式 (`Features/Dashboard/Domain/`、`Features/Insights/Domain/`、報價的計算屬性) 與它們的 Swift 對照測試；fixture 保留給 Kotlin。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **在 Kotlin 直接以 Ktor 抓匯率 (iOS 也用)**：iOS 既有的 `ExchangeRateService` 已處理金鑰放標頭、錯誤分類與快取 (`network-error-handling`、`api-key-handling`)，Phase 4 改寫會在畫面遷移中混入網路行為變更；iOS 沿用既有 Service，規則錄成案例表給 `15`，之後若要統一另開 change。
- **平台介面放在 `:presentation`**：`:network` 要實作匯率就得依賴整個表現層 (原設計，架構審查後改)。
- **偏好設定以快照 `Flow` 加 suspend 寫入**：設定頁的輸入綁定與 App 鎖的初值需要同步讀到目前值；改成啟動時預載後同步讀，兩個平台都成立。
- **資料遷移狀態頁搬成 Kotlin Store**：過渡程式碼只屬 iOS，放進 `:presentation` 會讓 Android 帶進 `:migration`。

## Impact

- Affected specs: `shared-presentation-store`、`financial-formula-parity`、`analytics-trend-comparison`、`app-settings`、`migration-diagnostics`、`ui-test-launch-harness`、`dynamic-type-adaptation`、`kmp-migration-governance`、`shared-ledger-database`
- Affected code:
  - New: `shared/capabilities/` (模組與測試)、`shared/fixtures/platform/`、各 feature 的 Kotlin Store 與測試 (`shared/presentation/src/commonMain/kotlin/.../fx/` 等)、`apps/ios/BuyLedger/Core/Platform/` 的平台實作、各 feature 的 `ViewState` 與 `…StoreFactory`
  - Modified: `shared/presentation/`、`shared/data/` (主檔目錄與開團的查詢來源)、`shared/bridge/`、`shared/build.gradle.kts`、`apps/ios/BuyLedger/Shared/SharedStore/` (焦點)、`apps/ios/BuyLedger/App/Testing/` (故障注入與啟動順序)、`apps/ios/BuyLedger/Features/FX/`、`Features/Quote/`、`Features/AISummary/`、`Features/Settings/`、`Features/Dashboard/`、`Features/Insights/`、`Features/App/Data/`、`Features/App/Presentation/Root/RootFeature.swift` 與 `RootNavigationOperations.swift`、`Features/More/Presentation/Root/MoreFeature.swift`、`Features/Orders/Presentation/Root/OrdersFeature.swift` 與 `OrdersPresentation/` (AI 摘要宿主)、`apps/ios/BuyLedger/App/` (組裝根)、`apps/ios/BuyLedgerTests/` (對應測試、案例表測試與 snapshot 參考圖)、`apps/ios/BuyLedgerTests/Parity/` (移除已無 Swift 實作的主題)、`shared/fixtures/parity/README.md`、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`shared/CLAUDE.md`
  - Removed: 六個畫面的 TCA reducer 與其 TCA 測試 (`FxFeature`、`QuoteFeature`、`QuoteRateFeature`、`DashboardFeature`、`InsightsFeature`、`AISummaryFeature`、`SettingsFeature`)、`apps/ios/BuyLedger/Features/Dashboard/Domain/`、`apps/ios/BuyLedger/Features/Insights/Domain/`
