KMP 遷移第 12 個 change (Phase 4 最後一段)，在 `kmp/phase-4-shared-presentation-12` 實作，自 `11` 的 PR 分支頂端切出。合併後 Phase 4 結束，刪除 `09` 至 `12` 的 phase branch，出 3.0.0 的第一個 build，`09` 至 `12` 都在這個 build 確認 (`09` 的 G8)。

**分工**：實作者為主對話；審查者規則同 `01` tasks 開頭，Coordinator 與 TCA 移除加派架構審查；UI 部分依 `ios-hig-ui-ux` skill 檢查。每個提交各自一道審查閘門。

**提交與 PR**：審查與受影響的測試通過後，提交、推送與開 PR 直接進行，不再詢問；CI 與審查都通過後，合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，合併進 `main` 的由使用者決定 (`kmp-migration-governance`「Decisions made on the user's behalf are recorded for later review」)。審查的對象是已提交到分支的版本：審查前先提交 (不推送)，紀錄寫下審查的提交；審查之後的修正與文件改動，由審查者再複查一次差異。代選的決定寫進本目錄的 `decisions.md`。

**task 數超過 15 的理由**：共 23 個。葉節點先行的三組各兩個提交、樞紐一組五個提交 (換 Store、移除 TCA、套 LeoKit、平台實作改 init 注入、其餘改 init 注入並移除 swift-dependencies)，加上 Coordinator 規則的核對、規格盤點、開工前先處理的審查項目、UI 測試種子、文件、驗收、整體審查、回退演練、規格同步與收尾；Phase 4 的最後一段不宜拆成兩個 build。

**平行組**：task 依序勾選與提交，撰寫可以平行。共用的父層檔案 (`OrdersFeature.swift`、`RootFeature.swift`、`MoreFeature.swift`)、`Shared/SharedStore/`、字串目錄、介面清單與守門清單只由主對話改，Swift 端依序改接，第 4 組依賴前三組的宿主。Kotlin 的部分不依賴 Swift 端，可以先寫並各自測試，檔案不重疊：

- 資料與規則：`shared/data/` 的照片清單比對、`shared/domain/` 的訂單規則。
- 合併與編輯：`:presentation` 的 `ordermerge`、`orderedit` 子套件。
- 詳情與清單：`:presentation` 的 `orderdetail`、`orderlist` 子套件。
- 啟動、App 鎖與資料庫失敗：`:presentation` 的 `session` 子套件與 `:capabilities` 的 `AppLaunchPreparer`。

各 task 改的檔案：

- 2.1：`shared/bridge/` 的 Debug 種子入口、共用的種子設定、`apps/ios/BuyLedger/App/Testing/`。
- 3.x 至 5.x：各組的 `shared/presentation/` Store、`apps/ios/BuyLedger/Features/Orders/`、snapshot 參考圖、`VisualTokenScanTests` 的允許清單 (6.3 刪除整份清單)；4.1 另改 `shared/capabilities/` (`PhotoNormalizationSpec`)、`shared/data/` 的 `OrderRepository` (照片清單的比對) 與 `Features/Orders/Data/` 的 `PhotoService.swift` 和照片載入器。
- 6.x：`shared/data/` (刪除 `LedgerChangeFeed` 與只給 adapter 用的入口)、`apps/ios/BuyLedger/App/`、`Features/App/`、`Features/More/`、`Features/Orders/`、`Features/Campaigns/`、`Features/Lookups/`、`Core/`、`Shared/`、`project.xcproj`、`apps/ios/BuyLedgerTests/` 的 `Guards/` 與 `Support/`、`shared/capabilities/`、`shared/presentation/`、`shared/bridge/`。
- 7.1：`.claude/rules/`、`apps/ios/CLAUDE.md`、`apps/ios/README.md`、root `README.md`、`shared/CLAUDE.md`。

**每組的固定步驟**：同 `10` tasks 開頭；每組換 Store 後，以該組的寫入操作確認共用資料庫與 SwiftData 的 checksum 相同。

## 1. 開工閘門與盤點

- [x] 1.1 依 design「收尾順序與 Phase 4 結束」核對開工條件：`11` 的 PR 已開，CI 與獨立審查都通過；本分支自它的分支頂端切出。`09` 至 `11` 的合併、封存與實機確認都不擋開工，在 7.5 合併前核對。`09` 至 `11` 的 PR 之後又有修正時，併入本分支並重跑受影響的測試。`09` 至 `11` 還沒封存時，`spectra validate 12-migrate-orders-and-app-coordinator` 會警告 REMOVED 或 MODIFIED 找不到目標需求；這時逐一確認標題存在於它們的 delta。驗證：紀錄列出 `11` 的 PR、切出的提交，以及每個 REMOVED 與 MODIFIED 標題所在的規格。
- [x] 1.2 [after: 1.1] (閘門通過才開始) 依 design「Presentation 沿用 ios-dev-kit 的 Coordinator，ViewModel 換成 Kotlin Store」逐條核對當時版本的 kit 規則與樣板：差異表的每一列仍成立，沒有漏列的差異；kit 有改動而影響設計時先 `/spectra-ingest`，新增的差異請使用者確認。架構與注入方式都已由使用者決定，不再詢問。驗證：紀錄列出 kit 版本與逐列的核對結果。
- [x] 1.3 [after: 1.2] (規則改寫的方向依 1.2 的核對結果) 依 design「規格盤點以需求標題逐份檢查」列出所有描述 Swift 端實作方式的需求並逐條判斷，改寫與移除以 `/spectra-ingest` 補進本 change 的 delta spec；列出 `.claude/rules/` 與 `apps/ios/CLAUDE.md` 中 TCA 規則的刪改候選給使用者勾選；依「葉節點先行，樞紐一次換」的「Store 的粒度」確認「更多」根畫面不需要 Store，寫進對照表。驗證：清單、判斷與對照表寫進紀錄；`spectra validate` 通過；使用者勾選結果寫進紀錄。
  - spectra-exclude: app-layer-boundaries / A component receiving domain-shaped data takes primitives | 元件的介面由編譯期決定，送出的是名稱與各個分類的基本型別，執行時觀察不到
  - spectra-exclude: app-layer-boundaries / The scan detects an introduced violation | 改動守門測試時的突變檢查：放入違規寫法確認失敗後還原，不留在測試裡
  - spectra-exclude: campaign-write-ordering / No unread failure carrier remains | 狀態型別內容的規定，由審查確認；每種失敗都有說明文字由「Silent failure is not possible」的測試驗證
  - spectra-exclude: keyboard-dismissal-paths / Closure-based component holds focus locally | 焦點狀態宣告在哪裡的程式碼結構規定，由審查確認
  - spectra-exclude: lookup-management / A new kind does not compile until its differences are supplied | 編譯期的保證：`:data` 與 `:domain` 以列出每個種類的 `when` 對映，少一種就無法編譯，測試執行時觀察不到
  - spectra-exclude: lookup-management / Cascade contains no per-kind branching at the call site | 程式碼結構的規定，由審查確認；各種類改名的結果由「Renaming reaches every consumer once the write succeeds」的測試驗證
  - spectra-exclude: motion-preference-adaptation / Press feedback animation is suppressed | 按壓樣式在畫面上的動畫，單元測試觀察不到；宣告處有沒有判斷偏好由守門掃描檢查
  - spectra-exclude: motion-preference-adaptation / Animation is unchanged when the preference is off | 和上一項相同；縮放動畫在偏好關閉時維持原樣由 `BLPhotoViewerTests` 驗證
  - spectra-exclude: motion-preference-adaptation / An unguarded animation fails the scan | 改動守門測試時的突變檢查：放入違規寫法確認失敗後還原，不留在測試裡
  - spectra-exclude: navigation-path-integrity / Sidebar highlights exactly one row | 側邊欄由系統依 `TabView` 的單一選取值標示，App 沒有自己的標示程式；切換後訂單分頁處於選取狀態由 `RootNavigationContinuityUITests` 驗證
  - spectra-exclude: sheet-dismissal-safeguard / A newly added draft field is covered without any further step | 比較整份草稿的結構規定，由審查確認；修改既有欄位會視為已修改由「Dirty state is derived from the state of the store」的測試驗證
  - spectra-exclude: ui-test-element-identity / Positional lookups are rejected | 撰寫 UI 測試的規則，由審查確認
  - spectra-exclude: ui-test-element-identity / A navigation bar title is read through a shared helper | 撰寫 UI 測試的規則，由審查確認
  - spectra-exclude: ui-test-element-identity / A system container check stays in the test | 撰寫 UI 測試的規則，由審查確認
- [x] 1.4 [after: 1.3] (與 1.3 都改本 change 的 design 與 delta spec，依序) 核對已定案的審查項目和 `09` 至 `11` 的 PR 內容一致，不一致時以 `/spectra-ingest` 修改後才進 2.1。結論在 design：「編輯表單的四種開啟方式」、「還在 Swift 的訂單規則」與「每個視窗一個 AppCoordinator，每個分頁一個 Coordinator」的行程層級 AppSession；兩個視窗同時改同一筆訂單依「訂單衝突畫面」。採用的理由與替代做法在 `decisions.md`。驗證：design 點名的 `09` 至 `11` 型別與寫法都存在於本分支；`spectra validate` 通過。

## 2. UI 測試種子

- [x] 2.1 [after: 1.4] (審查項目先定案) 依 design「UI 測試的種子直接寫進共用資料庫」新增只給 Debug 使用的種子模組 (依 `shared/CLAUDE.md` 同時改模組清單、分層表與 `kmp-shared-module` 規格的模組表) 與 `:bridge` 的 Debug 種子入口，把各 profile 的種子設定與 `iosDebugMain` 的故障替身移到這個模組，`iosDebugMain` 只留入口，harness 預設啟動直接寫共用資料庫，標記為已切換並把今天的比對記為已完成；`-BLUITestMigration switched` 寫 SwiftData 種子並經匯入與切換，`notSwitched` 不變。需要匯入、切換或比對的測試改帶 `switched`。讓 spec「UI test seeds are written to the shared database」與修改後的「UI test launches isolate migration files and use the primary store of the build」成立。一併完成 1.3 盤點補進的 spec「Load failure injection」、「UI test mode activation」。驗證：每個 profile 直接寫入的結果和原本 SwiftData 種子經匯入的結果，內容 checksum 相同 (單元測試，一個 profile 一個案例)，所以 UI 測試每個 profile 只跑一個類別 (類別名稱列在紀錄)，0 失敗；預設啟動不經 SwiftData 匯入也不比對 (harness 的計數)；`DataMigrationStatusUITests` 仍走匯入；預設啟動存一筆訂單後，狀態頁的寫入次數加 1。

## 3. 第 1 組：合併

- [x] 3.1 [after: 2.1] (UI 測試已改用新的種子) 依 design「葉節點先行，樞紐一次換」與「編輯表單的四種開啟方式」的第 1 組換 Store：`OrderMergeStore` 與 `OrdersPresentationFeature` 的 destination 宿主，合併計算改用 `:domain`，照片由宿主讀成位元組交給現在的表單。驗證：依「每組的固定步驟」；合併計算的結果和對照 fixture 相同，表單預填的內容與照片正確 (這一組的存檔仍由 TCA 執行，寫入 Kotlin 之後兩邊 checksum 相同的驗收在 4.1)。
- [x] 3.2 [after: 3.1] (同一組畫面，接上共用 Store 之後才套) 第 1 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測合併 (截圖紀錄)。

## 4. 第 2 組：編輯、選項與照片

- [x] 4.1 [after: 3.2] (前一組通過才開始，同改 `OrdersPresentation`) 第 2 組換 Store：先把 `OrderEditFeatureTests` 等 TCA 測試逐條列成對照表；`OrderEditStore` (併入選項、照片與存檔，自己經 repository 存檔與新增選項)，以 `OrderEditSeed` 的四種情況開啟；依 design「照片以路徑進出，時間訊號沿用 `10`」新增 `PhotoNormalizationSpec`，`PhotoService` 正規化後寫暫存檔並以路徑送入，照片載入器核對雜湊並在不符時要求補回；依 design「訂單衝突畫面」讓表單在寫入成功後才關閉、處理三種衝突，`saveOrderPersistingPhotos` 加照片清單的比對。讓 spec「An order write based on outdated content is not stored and is explained」與「A whole-order save is checked against the content it was based on」的修改成立。一併完成 1.3 盤點補進的 spec「Guard edit sheets against silent data loss on dismissal」、「A form brings the reason of a failed save into view」、「The order editor receives its option lists when it is created」、「An option added from the order editor is stored before it appears」、「Attach photos to an order via the native photo picker」、「Saving an order waits for its photos and explains a missing photo」、「Concurrent writes to the same entity are serialized through one database」、「Long forms manage focus order」、「Numeric entry keeps its parsing and write-back behavior」、「Payment method classification lookup tolerates duplicate names」。驗證：design Implementation Contract「衝突」中 `OrderEditStoreSaveTest` 與 `OrderRepository` 的每個案例；照片檔不在與雜湊不符各有一個測試；依「每組的固定步驟」；Kotlin Store 測試全部對上才刪 TCA 測試；新增含照片訂單、編輯不改照片、合併兩筆訂單後兩邊 checksum 相同；`Restored` 的草稿序列化後還原，欄位、基底與照片參照都相同，暫存照片不在時只少那幾張並告知張數，格式讀不懂時回傳失敗；照片重新開啟編輯後一致；`OrderEditStoreOpenTest` 斷言狀態只含照片參照。
- [x] 4.2 [after: 4.1] (同一組畫面，接上共用 Store 之後才套) 第 2 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測新增、編輯、加照片、刪照片 (截圖紀錄)。

## 5. 第 3 組：詳情

- [x] 5.1 [after: 4.2] (前一組通過才開始) 第 3 組換 Store：`OrderDetailStore` 與 `OrdersDetailNavigationFeature` 的 path 宿主。驗證：依「每組的固定步驟」。
- [x] 5.2 [after: 5.1] (同一組畫面，接上共用 Store 之後才套) 第 3 組套 LeoKit。驗證：依「每組的固定步驟」；UI automation 實測詳情的金額、費用與狀態變更 (截圖紀錄)。

## 6. 第 4 組：樞紐與 Coordinator

- [x] 6.1 [after: 5.2] (前三組的宿主都已完成) 依 design「葉節點先行，樞紐一次換」與「每個視窗一個 AppCoordinator，每個分頁一個 Coordinator」換 Store：`OrderListStore`、Kotlin `AppSessionStore` (啟動、App 鎖與資料庫失敗)，`Destination` 加訂單與「更多」的 case；`:capabilities` 的 `AppLaunchPreparer` 與 Swift 實作 (`Core/Migration/`)，以 `makeAppSessionStore(preparer:)` 的參數傳入；行程層級的 `AppSession`、Swift `AppCoordinator` 與各分頁的 Coordinator (寫法依 design「Presentation 沿用 ios-dev-kit 的 Coordinator，ViewModel 換成 Kotlin Store」，依賴一律以 init 參數接收，不用 `@Dependency`) 取代 `RootFeature`、`MoreFeature`、三個呈現與導覽 Feature 與 `CampaignFeature`；`MigrationStatusFeature` 改成薄的 SwiftUI 加 `@Observable` 模型；刪除 `LookupCatalogFeature` 與 Root 的開團投影；收款狀態改由 `CampaignDetailStore` 直接寫入；Coordinator 接手移除元素時的關閉順序與關閉後失敗的通知；清單照「列物件只在資料變更時建立」的寫法；被刪的 TCA 測試逐一對到 `AppCoordinatorTests` 或 Kotlin Store 測試。讓 spec「The platform coordinators own navigation and launch presentation」、「A shared store and its parent communicate through defined channels」與「A behaviour moved to a coordinator keeps an equivalent test」成立。一併完成 1.3 盤點補進的 spec「Search in the unified filter sheet filters only the category options」、「A resident tab does not recalculate while it is off screen」、「A shared store covers one screen」、「User preferences keep their keys and formats」、「Order write paths update presented state only after persistence resolves」、「Deletion updates state only after persistence succeeds」、「Selection has a single source of truth」、「Settings are available from the first frame」、「A single production container is resolved once per process」、「AI summary provider is a configured value with a single extension point」、「Overview and insights figures follow a recorded current date」、「Insights analysis range is owned by feature state and persists」、「Campaign detail unpaid-only view filter persists across navigation」、「Campaign list groups campaigns by open date with selectable granularity」、「Campaign write failures are visible to the user」、「Reminder work for one campaign runs one at a time across the whole app」、「A store-bound view only receives its own feature's store」。驗證：`AppCoordinatorTests`、`AppSessionLaunchTest`、`AppSessionLockTest`、`AppSessionResolutionTest` 與 `AppSessionLateFailureTest`、`MigrationLaunchPreparerTests` 0 失敗；對照表寫進紀錄；受影響的 UI 測試類別 0 失敗 (識別碼不變；導覽換掉後五個分頁都受影響，類別名稱列在紀錄)；snapshot 不更新參考圖即通過；開團詳情切換收款狀態後兩邊 checksum 相同；`SharedStoreHostPerformanceTests` 以訂單清單在 iPhone 17 模擬器符合 `09` 的門檻，實機 iPhone 12 的量測在 7.5 合併前完成。
  - spectra-exclude: app-layer-boundaries / Feature split navigation does not receive the root store | 導覽 view 只讀自己分頁 Coordinator 的部分是程式碼結構，由審查確認；前往其他分頁由「A delegated intent reuses one navigation operation」的測試驗證
  - spectra-exclude: campaign-analytics-surfaces / The range lives with the surface that owns it | 狀態放在哪個型別的程式碼結構規定，由審查確認
  - spectra-exclude: shared-presentation-store / Loading belongs to the screen | Store 切分的程式碼結構規定，由審查確認
  - spectra-exclude: text-input-ergonomics / Focus follows visual order | 焦點順序由系統依欄位在畫面上的位置決定，App 沒有自訂順序的程式；7.2 在模擬器以 Tab 鍵實測訂單編輯與報價
  - spectra-exclude: test-guard-effectiveness / Deleting the root navigation tests | 刪除測試的流程，由審查核對本 task 的對照表
- [x] 6.2 [after: 6.1] (導覽換成 Coordinator 之後才沒有 TCA 的呼叫者) 依 design「移除 TCA 的範圍」的移除範圍刪除 TCA 與共存機制 (變更通知、三個 `refreshRequested(sequence:)` 與 `LedgerRefreshGate`、`sharedStores` 比對、`Shared/SharedStore/TCA/`、工廠的 `DependencyKey` 註冊、收 `dateTolerance` 的 `internal` 寫入函式)，以 App 自有的 modifier 取代 `.bind(_:to:)` 並加入一次性的自動聚焦，刪除 `SharedOrderAdapter`、`SharedCampaignAdapter`、`SharedLookupAdapter`、`:bridge` 中只給它們用的入口與無引用的 `Core/Domain` 型別 (`SettingsService` 與 Swift 的 `AISummaryProvider` 留下，見 `decisions.md` D47)；swift-dependencies 留到 6.5 移除，仍用 `@Dependency` 的檔案暫時直接 `import Dependencies`。讓 spec「The iOS app does not depend on TCA」與「Shared stores reach storage and platform capabilities only through repositories and bindings」成立。一併完成 1.3 盤點補進的 spec「Every change of the ledger content advances one change sequence」、「Readers of a query share one source that reads again after changes」、「Campaigns and lookup items are written on top of the content the caller saw」、「Accessibility identifier is the sole locator for UI tests」、「The design system does not reference domain types or the application architecture framework」、「The design system does not reference domain types or shared presentation code」、「Focus state placement follows the existing project convention」、「Refactoring preserves existing behavior」、「Adding a lookup kind is a compile-time obligation」、「Lookup data has a single source shared by every consumer」、「Only the bridge module is visible to Swift」、「Shared Kotlin code is a standalone Gradle build under shared」、「A behaviour moved to a shared store keeps an equivalent test」。驗證：`grep -rn "ComposableArchitecture" apps/ios --include='*.swift' --exclude-dir=Guards` (守門測試的規則與案例會寫到這個名稱，不算)、`grep -rnE "Shared(Order|Campaign|Lookup)Adapter|LedgerChangeClient|LedgerRefreshGate|refreshRequested" apps/ios/BuyLedger` 與 `grep -rn --include='*.kt' "dateTolerance" shared` 都沒有結果；`project.xcproj` 不含 `swift-composable-architecture`；建置、全部單元測試與使用過 `.bind(_:to:)` 的畫面的 UI 測試類別通過；原始碼掃描確認 `:presentation` 的 `commonMain` 不引用 SQLDelight 查詢型別與平台 API。
  - spectra-exclude: test-guard-effectiveness / Removing the customers feature tests | 刪除測試的流程，由審查核對對照表
  - spectra-exclude: test-guard-effectiveness / Removing a test that opens a picker and dismisses the keyboard | 刪除測試的流程，由審查核對對照表
  - spectra-exclude: test-guard-effectiveness / Removing the tests of the mirrored services | 刪除測試的流程，由審查核對對照表
- [x] 6.3 [after: 6.2] (移除 TCA 後畫面檔才定案) 第 4 組套 LeoKit，並依 design「視覺數值掃描收尾」刪除允許清單與它的型別；套用後重跑按鍵量測，通過後刪除合成 Store、它的啟動參數、畫面與 UI 測試，注音的 UI 測試改用訂單編輯的備註與訂單清單的搜尋。讓 spec「Screens take visual values only from tokens」的修改成立。一併完成 1.3 盤點補進的 spec「Row starts with the customer and shows the order date where rows are not grouped by day」、「Row shows item details below the customer」、「Row shows the product categories as one tag」、「Row first line shows customer and order date」、「Row second line shows item details」、「Row third line shows product category as a tag」、「Animations honor the reduce motion preference」。驗證：依「每組的固定步驟」；故意寫 `.padding(13)` 時 `VisualTokenScanTests` 失敗並指出檔案與行，還原後通過；UI automation 在 iPhone 17 與 iPad Air 11 (M4) 模擬器實測五個分頁、App 鎖、資料庫失敗畫面、跨日後日期標題、從總覽新增訂單、兩個視窗編輯同一筆訂單並各換一次照片時的衝突畫面 (截圖紀錄)；`grep -rn "SyntheticOrderList" shared apps/ios` 沒有結果。
- [x] 6.4 [after: 6.3] (同改 `App/` 與 `Features/`，且 reducer 都已移除) 依 design「Swift 端改以 init 注入，移除 swift-dependencies」在 `App/` 建立組裝根，production 與 UI 測試共用同一個入口；平台能力的實作、`TelemetryService`、`HTTPClient`、設定與偏好的 Store 改以 init 接收依賴，並移除各自的 `DependencyKey` 註冊；測試支援提供「未指定的操作被呼叫時測試失敗」的替身寫法。一併完成 1.3 盤點補進的 spec「A feature-owned service is used only by its feature」、「Features reach storage and the network only through services」、「Localized text references use resources and a single resolution entry」、「Kotlin objects cross Swift concurrency domains only through declared wrappers」、「Swift-facing streams are declared as Flow with a current-value accessor」、「A service a test does not override fails the test that calls it」、「The unit test host does not run the app launch flow」。驗證：這些型別的測試改以 init 傳入替身且 0 失敗；故意呼叫一個未指定的操作時測試失敗；建置通過；UI 測試的 App 鎖、匯率失敗與行事曆提醒案例 0 失敗。
  - spectra-exclude: kmp-shared-module / Building the shared code from a clean clone | 建置本身就是驗證，CI 每次都在乾淨的環境執行
  - spectra-exclude: kmp-shared-module / Looking for Gradle files at the repository root | 檔案位置，由審查確認
  - spectra-exclude: kmp-shared-module / A domain type is used by a hidden module only | 建置設定的宣告，`checkSwiftInterface` 比對提交的介面摘要就會擋下
  - spectra-exclude: kmp-shared-module / The bridge API mentions an interface of another module | 建置設定的宣告；`SharedBridge/` 的測試已從 Swift 使用 `:capabilities` 與 `:presentation` 的型別，摘要不符時 `checkSwiftInterface` 失敗
  - spectra-exclude: kmp-shared-module / A declaration that the bridge API does not mention | `checkSwiftInterface` 比對提交的摘要就會擋下
  - spectra-exclude: kmp-shared-module / Running the interface check outside Xcode | 檢查本身就在終端機與 CI 執行
  - spectra-exclude: kmp-shared-module / Upgrading Kotlin changes the generated interface | `checkSwiftInterface` 比對提交的摘要就會擋下
  - spectra-exclude: ui-test-launch-harness / Release build excludes the harness | 編譯期的保證：harness 的檔案都在 `#if DEBUG` 內，測試以 Debug 設定執行，觀察不到 Release 的產物
- [x] 6.5 [after: 6.4] (組裝根建立之後才接得上資料庫與 Service) 依同一節把 `BuyLedgerDatabase`、`swiftData(database:)` 組成的 Service、`PersistenceRecoveryService` 與 `Core/Migration/` 改以 init 接收依賴；App 進入點已經建立的 `LaunchPersistence` 改以參數往下傳，不再經 `prepareDependencies`，harness 也相同；寫入協調者與掛勾的組裝順序不變；刪除 `DependenciesTrait` 與 `TestEnvironment.fixDateEnvironment`；改寫 `DependencyConventionScanTests`；從 `project.xcproj` 移除 swift-dependencies。讓 spec「Swift code receives its dependencies through initializers」成立。驗證：design Implementation Contract「注入」一項全部成立；全部單元測試 0 失敗；UI 測試的資料庫失敗與復原、`-BLUITestMigration` 案例 0 失敗；一次訂單寫入後兩邊 checksum 相同。

## 7. 文件、驗收與收尾

- [x] 7.1 [after: 6.5] (文件寫最終狀態) 依 1.3 使用者勾選的結果改寫或刪除 `.claude/rules/` 與 `apps/ios/CLAUDE.md` 的 TCA 規則，寫明 `ios-dev-kit` 只用於程式風格與 Swift 語法 (使用者決定 (2026-12-26)，不列差異)，把 `@Dependency`、`withDependencies` 與固定時間 trait 的規則改寫成 init 注入，核對「過渡例外」各項並刪除已完成的，更新 `apps/ios/README.md` (架構、專案結構、測試方式)、root `README.md` (遷移進度)、`shared/CLAUDE.md` (啟動準備與 `LegacyDataState`，核對 `09` 寫的目的地詞彙)。依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：主對話內容審查；`grep -rn "TestStore\|ComposableArchitecture" .claude/rules apps/ios/CLAUDE.md` 只剩使用者決定保留的條目。
- [x] 7.2 [after: 7.1] (驗收在文件完成後的最終狀態上跑) 主對話跑全部 iOS 單元測試、snapshot、受影響的 UI 測試類別 (訂單、Root 與更多的導覽、App 鎖、資料庫失敗與復原、資料遷移狀態頁，類別名稱列在紀錄；上次 0 失敗之後沒有再改到的不重跑)、以 Tab 鍵切換訂單編輯與報價的欄位、`cd shared && ./gradlew check`，以及 iOS 的 Release 建置 (測試都以 Debug 執行，`#if DEBUG` 以外引用到除錯程式碼時只有 Release 會失敗)。驗證：全部 0 失敗且執行數大於 0。
- [ ] 7.3 [after: 7.2] (審查最終的整體 diff) 審查本 change 的整體 diff (分工見本檔開頭，含架構審查)。驗證：審查結果與取捨寫進紀錄。
- [x] 7.4 [after: 7.3] (候選 build 的內容已定，出 build 前先確認回退可用) 在 iPhone 17 模擬器以凍結的 2.7.0 演練回退：以 2.7.0 最新的 build tag (`ios-v2.7.0-b<build>`，425 以後；424 沒有重新推斷主要來源的修正，不可使用) 建出的 build 建立資料 → 覆蓋安裝候選 build，經 Kotlin 的訂單畫面寫入新增、修改 (含照片)、合併、刪除各至少一筆，並在一次寫入後立刻強制結束 → 覆蓋安裝回 2.7.0，確認落地後訂單、開團、主檔與照片和候選 build 最後的內容相同 → 再覆蓋安裝候選 build，確認重新切換。在 scratchpad 的 worktree 建 2.7.0；只用模擬器，不裝到實機。驗證：四個步驟的筆數、控制總額與照片雜湊寫進紀錄；任何一步失敗時先修本 change，不出 build。
- [ ] 7.5 [after: 7.4, 7.6, 7.7] (依固定收尾順序) 依 design「收尾順序與 Phase 4 結束」，分成合併前與合併後兩段。
  - `09` 合併之前：開 PR (描述寫明要先合併 `11` 的 PR)；實機的按鍵量測通過 (安裝前先取得使用者同意)；在 App Store Connect 查 2.7.0 與 2.8.0 的 TestFlight 到期日，早於預定出 build 日加 14 天的，依 `kmp-migration-governance`「Every rollback target build stays installable」先重新上傳；執行 `git fetch --tags`，把三個 target 的版號改為 3.0.0、build 號改為所有 build tag 中最大的加 1；依序併入 feature branch 與 `09` 至 `11` 的分支，CI 通過。這時本 change 的 PR 只差「前一個 PR 已合併」。
  - `09` 至 `11` 合併之後：確認併入 feature branch 不改變檔案樹，由主對話合併 → 使用者做 Finder 本機備份，主對話依 `kmp-migration-governance`「A device backup precedes every build that changes the data flow」與 `apps/ios/README.md`「3. 確認備份可用」取出兩個資料庫、照片目錄與狀態檔，確認兩個資料庫打得開、`primaryStore` 是 `shared`，記下訂單筆數；使用者安裝前先截圖總覽與資料遷移狀態頁 → 從 feature branch 出 build，使用者確認後上傳並標 tag → 使用者一次確認下列項目 → `09` 至 `12` 依序在短命分支 archive 並開 PR，由主對話合併，刪除 `09` 至 `12` 的 phase branch。
  - 使用者確認的項目：
    - 安裝後先看內容：訂單與開團的筆數、總覽的金額和安裝前的截圖相同。
    - 五個分頁都正常；一輪完整代購 (開團、接單、對帳)，含新增與更換照片、改狀態、合併訂單與刪除訂單；改過的訂單重新開啟後，金額與照片和輸入的相同。
    - `09` 的 11.14 (客戶頁與跳到訂單搜尋)；`10` 的 3.2 (報價各金額欄的輸入手感) 與六個畫面；`11` 的主檔與開團，含行事曆提醒。
    - 訂單、開團與主檔各至少改過一筆；狀態頁的寫入次數隨之增加，最後一次修改之後的比對相同，而且每一次比對都沒有不符。
    - App 鎖：驗證途中切到別的 App 再回來並取消，仍然可以重新驗證 (D29)。
    - VoiceOver (可略過，略過時寫進紀錄)：開團的存檔連續失敗兩次時有沒有再唸一次原因 (`11`)。
  - 驗證：紀錄寫明每項合併條件的結果、兩個回退目標的到期日、備份日期、兩個資料庫的訂單筆數與狀態檔的主要來源；上傳腳本以 0 結束，遠端看得到 tag，TestFlight 顯示可以安裝；PR 的 CI 通過；上列項目逐項有使用者的回報；封存前 `spectra validate` 不再警告找不到目標需求；`git branch -r` 不再有 `kmp/phase-4-` 開頭的分支。
- [x] 7.6 [after: 7.3] (2.8.0 是切換後唯一的回退目標，出 build 前先確認可以裝回；和 7.4 用同一台模擬器，依序執行) 在 iPhone 17 模擬器演練：以 2.8.0 的 build tag (`ios-v2.8.0-b<build>`) 建出的 build 建立資料 → 覆蓋安裝候選 build，經 Kotlin 的畫面寫入新增、修改 (含照片)、合併、刪除、開團與主檔各至少一筆 → 覆蓋安裝回 2.8.0，確認內容相同並再新增一筆 → 再覆蓋安裝候選 build，確認內容相同而且狀態頁沒有不符。只用模擬器。驗證：每一步的筆數、控制總額與照片雜湊寫進紀錄；任何一步失敗時先修本 change，不合併，也不出 build。合併前 2.8.0 又出了新的 build 時，以新的 tag 重做一次。
- [ ] 7.7 [after: 7.3] (審查指出 1.3 的盤點沒有逐條清單，補做後才知道哪些條文過時) 依 design「規格盤點以需求標題逐份檢查」逐條判斷描述 Swift 端實作方式的需求，寫成 `spec-inventory.md`；過時的條文在本 change 的 delta 改寫或移除，`13` 至 `15` 的 delta 有同一條時一起改；每個情境對到驗證它的測試並加上標記，沒有測試的補上，不屬於測試範圍的列在下面。驗證：暫存目錄依序封存 `09` 至 `12` 都成功；`spectra validate 12-migrate-orders-and-app-coordinator` 通過；`spectra coverage` 沒有缺口，D94 的一項除外；補上的測試與受影響的 snapshot 0 失敗。
  - 改寫的需求：
    - `app-layer-boundaries`：「A store-bound view only receives its own feature's store」、「Core and Shared do not reference Feature types」、「The iOS app does not depend on TCA」
    - `app-localization`：「Date section titles follow the time zone that grouped them and the order timestamp follows the environment's time zone」、「Language preference persistence」、「Language selection in Settings」、「Root navigation titles follow the selected App language」
    - `app-lock`：「Locking and unlocking do not drive data loading」
    - `color-system-foundation`：「The app does not force a global tint」
    - `condition-readability`：「Refactoring preserves existing behavior」、「Targeted multi-clause conditions use named rule boundaries」
    - `control-interaction-feedback`：「Custom controls express disabled state visually」
    - `control-touch-target`：「Tappable controls provide a 44 point minimum hit region」
    - `design-system-color-contrast`：「Semantic tones expose separate text and graphic colors」
    - `financial-formula-parity`：「A fixture subject without a Swift comparison keeps its cases」、「Fixture cases cover the boundaries of every subject」、「Fixtures express decimal values as canonical decimal strings」、「Parity fixtures are recorded from the current Swift implementation」
    - `gesture-and-target-affordance`：「Filter chips meet the minimum hit region through a shared component」
    - `honest-state-feedback`：「Load failure is surfaced with a reason and a recovery path」、「Total data-layer failure is surfaced at launch rather than silently absorbed」
    - `interface-consistency`：「Status colors match the meaning of the status」
    - `keyboard-dismissal-paths`：「Keyboard dismissal does not intercept touches globally」
    - `kmp-shared-module`：「Domain values and formulas live in separate modules」、「Shared formulas take calendar and time zone as input」
    - `leokit-adoption`：「Components without a LeoKit counterpart stay in the app design system」
    - `lookup-management`：「Payment method editing via the editor sheet」
    - `navigation-path-integrity`：「Order filtering preserves only a matching destination」
    - `option-picker`：「Add-option flows are preserved across platforms」
    - `order-campaign-assignment`：「The order editor selects from existing campaigns only」
    - `order-category-assignment`：「Renaming a category cascades into order category lists」
    - `order-category-filter`：「Category filter is presented as a trigger button with a searchable picker sheet」、「Category options are grouped by campaign activity」
    - `order-editor-options`：「The order editor receives its option lists when it is created」
    - `order-payment-receipt-status`：「Every order carries a payment receipt status」
    - `order-photo-attachments`：「Imported photos are normalized before storage」、「Photos persist with the order」、「View attached photos full screen」
    - `order-reconciliation-status`：「Selecting and adding a reconciliation status during order editing」
    - `order-row-summary`：「The order row has a status variant and a charged-amount variant」
    - `order-write-integrity`：「A failed write leaves nothing behind for later writes」、「Concurrent writes to the same entity are serialized through one database」
    - `persistence-error-contract`：「Currency metadata preserves cache and API error categories」、「Domain persistence errors preserve semantic failures」、「Persistence boundaries use complete typed throws contracts」、「Store quarantine uses a separate typed recovery error」、「Typed error conversion preserves existing data safety behavior」
    - `primary-store-switch`：「A shared database that cannot be opened blocks the normal interface」、「Every ledger write passes through one ledger writer」、「The primary store is fixed by a build constant」
    - `shadow-dual-write`：「Divergence is detected per write and by a daily checksum comparison」
    - `shared-presentation-store`：「A shared store lives as long as the element that presents it」、「Resident shared stores exist only while the ledger is ready」、「Store outputs are kept until they are taken」、「Swift reaches a shared store only through a non-generic facade」
    - `sheet-nested-presentation`：「Present media viewers as full-screen modals」、「Preserve top-level single-sheet picker presentation」
    - `swift-export-interop`：「Long-lived shared work ends through an explicit call」、「Swift-facing APIs carry no generic type parameters」、「Values from shared calls update UI state on the main actor」
    - `system-component-preference`：「Deliberately retained hand-built structures provide the behaviors they forgo」、「Replaced components restore the behaviors their hand-built versions lacked」
    - `test-guard-effectiveness`：「Editor form snapshots exclude system date pickers and compare one reference image」
    - `ui-test-element-identity`：「Identifier coverage categories」、「Accessibility identifier is the sole locator for UI tests」、「Identifiers for dynamic collections」
    - `ui-test-launch-harness`：「Deterministic data seeding by profile」、「Environment injection for time, locale, and identifiers」、「External dependency doubles in UI test mode」、「Test isolation between launches」、「UI test mode activation」
    - `ui-test-support-layer`：「Page object contract」
  - 移除的需求：`leokit-adoption`「Each feature moves to the shared store before it adopts LeoKit」、`order-photo-attachments`「Existing stores migrate with empty photo lists」
  - spectra-exclude: app-layer-boundaries / The UI test harness lives outside Core | 檔案放在哪個目錄是程式碼結構，執行時觀察不到
  - spectra-exclude: color-system-foundation / System components keep the default accent behavior | 不套用全域 tint 是根畫面沒有寫 tint 修飾、強調色資源檔沒有色值的固定設定，沒有輸入或分支決定它，執行時也只是系統元件的預設外觀，屬於固定樣式與程式碼結構
  - spectra-exclude: control-interaction-feedback / Enabled button is unaffected | 啟用與按下的外觀都是 LeoKit 套件內的固定樣式，App 沒有自己的實作或分支
  - spectra-exclude: control-touch-target / Photo thumbnail delete control is reachable | 刪除鈕的命中區是 label 上寫死的 44 x 44 框線，圖示大小也是固定值，沒有輸入或分支決定，而且只有訂單表單使用，屬於單一畫面的固定尺寸
  - spectra-exclude: control-touch-target / Search field clear control is reachable | sheet 內搜尋列的清除鈕以固定的最小尺寸 44 x 44 設在 label 上，沒有輸入或分支決定，屬於固定尺寸
  - spectra-exclude: control-touch-target / Enlarged hit region does not alter layout | 情境比較的是放大命中區之前與之後的版面，放大之前的版面已不存在，測試執行時沒有可以對照的一方
  - spectra-exclude: design-system-color-contrast / Status pill draws text and dot from different tracks | 固定樣式：BLStatusPill 直接寫明文字用 onSurface、圓點用 indicator、底色用 background，沒有分支決定用哪一軌，單元測試也讀不到 SwiftUI 畫面各部分用的顏色
  - spectra-exclude: design-system-color-contrast / Text on a filled background uses the on-indicator track | 撰寫規則：目前正式程式沒有任何地方在 indicator 實心底色上畫文字，執行時沒有可觀察的對象
  - spectra-exclude: design-system-color-contrast / Combined foreground accessor is gone | 程式碼結構與編譯期保證：BLTone 已沒有合併的前景色屬性，任何殘留的呼叫都無法編譯，測試執行時觀察不到
  - spectra-exclude: financial-formula-parity / Reviewing fixture coverage | 人工覆核規則：對照檔的案例是否涵蓋清單上的每個邊界，要由審查者比對案例內容與條文，程式執行時沒有這個輸出
  - spectra-exclude: interface-consistency / The status color has a single source | 規定的是呼叫端不可以自己寫狀態與顏色的對應，屬於程式碼結構，執行時只看得到顏色、分不出由哪裡取得，由審查確認
  - spectra-exclude: interface-consistency / Adding a status forces the track to be updated | 由沒有 default 的完整 switch 在編譯期保證，漏掉新狀態時 App 無法編譯，測試沒有機會執行
  - spectra-exclude: keyboard-dismissal-paths / No non-public identifier matching remains | 對原始碼的檢查：沒有視窗層級手勢，也不比對非公開型別名稱
  - spectra-exclude: keyboard-dismissal-paths / No background-layer dismissal remains | 對原始碼的檢查：背景層沒有掛收鍵盤手勢
  - spectra-exclude: kmp-shared-module / Inspecting module dependencies | 情境是執行 Gradle 的依賴清單，屬於建置設定
  - spectra-exclude: kmp-shared-module / Searching for system time zone access | 情境是搜尋 `:core-model` 與 `:domain` 的原始碼，屬於程式碼結構，執行時觀察不到
  - spectra-exclude: leokit-adoption / A color used only by an adopted feature | 驗的是顏色的宣告與資源已從原始碼刪除：仍有引用時編譯就會失敗，沒有引用時執行期沒有任何輸出可以觀察，09 的 task 10.2 也以搜尋結果確認並排除
  - spectra-exclude: order-write-integrity / Reintroducing a shared context is caught | 這是變異檢查：要先把正式程式改成共用同一個 context，再看守護測試是否失敗，一般的測試執行觀察不到
  - spectra-exclude: persistence-error-contract / A persistence-only service exposes the persistence error type | THEN 說的是函式簽名宣告的錯誤型別，由編譯器在編譯期檢查
  - spectra-exclude: system-component-preference / Order sections are built lazily | 延後建立由系統 List 負責，App 只選用這個容器，沒有分支、輸入或計算
  - spectra-exclude: system-component-preference / Accepted losses remain out of scope | THEN 規定審查時如何看待已接受的取捨 (不當成缺陷)，是給審查者的判斷規則，測試執行時沒有對應的行為可以觀察
  - spectra-exclude: system-component-preference / Search presentation restores its full behavior set | 取消鍵、搜尋樣式的 Return 鍵與聽寫都由系統搜尋欄提供，常駐顯示是共用修飾器裡一個寫死的顯示模式參數，App 沒有分支或輸入決定它們
  - spectra-exclude: system-component-preference / Settings rows restore press feedback | 按下時的醒目提示與右側箭頭是系統清單與導覽連結的固定樣式，App 沒有分支或輸入決定它們
  - spectra-exclude: test-guard-effectiveness / Batch snapshot run passes at any time of day | 規定的是快照的組成方式與整批重跑的結果，單一測試的斷言觀察不到執行時刻，也觀察不到有沒有單獨重跑
  - spectra-exclude: ui-test-support-layer / Screen readiness is uniform | 編譯期與測試碼結構的規定：共用協定要求每個 Page Object 提供根 identifier，等待就緒也只有協定擴充裡的一份實作，沒有任何 Page Object 另寫
  - spectra-exclude: ui-test-support-layer / Tests read as flows | 撰寫 UI 測試的規則：測試檔裡有沒有直接查詢元素是原始碼的寫法，執行結果看不出差別，由審查確認
  - spectra-exclude: ui-test-support-layer / Entering a root destination has one shape | 撰寫 UI 測試的規則：不同資料夾的測試是否都走同一個進入點是原始碼的寫法，執行時觀察不到，由審查確認
  - spectra-exclude: ui-test-support-layer / A Given step chains page object calls in a private helper | 撰寫 UI 測試的規則：前置步驟的 private helper 是否只串接 Page Object 呼叫、沒有重寫切分頁與等待，是原始碼的寫法，執行時觀察不到，由審查確認
  - spectra-exclude: control-touch-target / Enlarged hit region does not alter layout / measured controls | 放大之前的尺寸是歷史量測值，現在沒有可以對照的版面
  - spectra-exclude: gesture-and-target-affordance / Each chip is independently tappable / measured chips before consolidation | 統一元件之前的尺寸是歷史量測值，現在沒有可以對照的版面
  - spectra-exclude: order-photo-attachments / Swiping navigates between photos in stored order / swipe boundaries | 換頁與停在第一張、最後一張都由系統的分頁捲動提供，App 只決定照片的順序，順序由同一情境的 UI 測試驗證
  - spectra-exclude: persistence-error-contract / A persistence-only service exposes the persistence error type / Fetching orders through the service | 函式簽名宣告的錯誤型別由編譯器檢查
  - spectra-exclude: test-guard-effectiveness / Batch snapshot run passes at any time of day / editor sections and how each is guarded | 列出各區段由哪一種測試守護，是撰寫測試的規定，由審查確認
