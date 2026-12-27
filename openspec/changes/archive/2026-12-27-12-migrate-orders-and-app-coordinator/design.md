## Context

- KMP 遷移第 12 個 change，Phase 4 最後一段。工作分支 `kmp/phase-4-shared-presentation-12`，自 `11` 的 PR 分支頂端切出；PR 目標是 `features/kmp-3.0.0`，描述寫明要先合併 `11` 的 PR。合併後 Phase 4 結束 (刪除 `09` 至 `12` 的 phase branch)，出 3.0.0 的第一個 TestFlight build，`09` 至 `12` 都在這個 build 確認 (`09` 的 G8)。
- 閘門只擋合併與出 build，不擋開工：`11` 的合併是合併本 change 的條件 (見「收尾順序與 Phase 4 結束」)；`09` 至 `11` 之後的修正都要併入本分支。
- 本 change 出的 build 是 Phase 6 進場條件所說「含最後一個 Phase 4 change 的 build」，要走完一輪完整代購 (含照片與合併)、期間每天比對相同 (使用者決定 (2026-12-22))。
- `09` 至 `11` 完成後的狀態：
  - Kotlin Store：客戶、匯率、報價、總覽、分析、AI 摘要、設定、主檔管理、開團清單、詳情與編輯表單。所有帳本寫入經 `09` 的 Kotlin 提交佇列 (`LedgerWriter`)；反向寫回由 Swift 的 `LedgerWriteCoordinator` 經掛勾執行，序號也由它保存。
  - 仍是 TCA：Orders 模組 13 個 Feature、`LookupCatalogFeature` (`11` 移到本 change)、`MoreFeature`、`RootFeature`、`RootLaunchFeature`、`AppLockFeature`、`PersistenceFailureFeature`、開團分頁的路由 (`CampaignFeature` 精簡後) 與 `CampaignPresentationFeature`、Root 底下的開團投影 (`CampaignLoadFeature`，只讀)、`06` 的 `MigrationStatusFeature`。
  - 共存機制：`LedgerChangeClient`、三個 `refreshRequested(sequence:)` 與它們共用的 `LedgerRefreshGate`、`RootFeature.State.sharedStores` 與最外層的關閉比對、`Shared/SharedStore/TCA/` 的元素與容器 view、各 Feature 在 `Presentation/` 的工廠與它的 `DependencyKey` 註冊 (共用同一個 `sharedEnvironment`)；Root 啟動時以 `SettingsService` 讀偏好，Kotlin 端是 `10` 的 `PreferencesRepository`。
  - 平台能力在 `:capabilities` (`10`、`11`)，`10` 的 `AppEnvironmentEvents` 已涵蓋跨日、校時與回到前景。`09` 的 `VisualTokenScanTests` 以允許清單列出尚未套 LeoKit 的 feature。
- iOS 現況 (2026-12-22 讀碼)：
  - Orders 模組 13 個 Feature：`OrdersFeature` (容器)、`OrdersLoadFeature`、`OrderListFeature` (destination 有 `OrderCategoryPickerFeature`)、`OrderFilterFeature`、`OrdersPresentationFeature` (destination 有編輯、合併、AI 摘要)、`OrdersDetailNavigationFeature` (path 有 `OrderDetailFeature`)、`OrderEditFeature`、`OrderEditPickersFeature`、`OrderEditPhotosFeature` (`draftPhotos: [Data]`)、`OrderWritesFeature` (容器的子狀態)、`OrderMergeFeature`。編輯與合併是呈現的 destination，詳情是導覽 path 的元素，所以容器是它們的父層。
  - App 模組：`RootFeature` (偏好分送、開團投影、新增訂單時切分頁並呈現表單、深連結、日期脈絡)、`RootLaunchFeature`、`AppLockFeature`、`PersistenceFailureFeature`；`MoreFeature` 以導覽堆疊呈現客戶、主檔、設定等。
  - UI 測試的種子寫進 SwiftData 再匯入並切換 (`BLUITestHarness.swift`，種子程式在 `App/Testing/Seed/`)；`06` 的遷移目錄與 `-BLUITestMigration` 已在 harness 中，`09` 起它只有 `switched` (預設) 與 `notSwitched` (以空間不足中止切換，顯示阻擋畫面)。
- `09` 交給本 change 的事：衝突畫面與保留輸入 (見「訂單衝突畫面」)、照片以路徑顯示之後的雜湊核對 (見「照片以路徑進出，時間訊號沿用 `10`」)、以真的訂單清單重跑按鍵量測並刪除合成 Store、移除三個 `refreshRequested(sequence:)`、取代 TCA 的焦點綁定並加入一次性的自動聚焦 (見「移除 TCA 的範圍」)，以及由 Coordinator 接手 `sharedStores` 的關閉規則、把啟動準備以工廠參數傳入 (見「每個視窗一個 AppCoordinator，每個分頁一個 Coordinator」)。
  - TCA 相關套件：`swift-composable-architecture`、`swift-case-paths`、`swift-identified-collections`、`swift-navigation`、`swift-perception`、`swift-dependencies` 等 (`project.xcproj` 的 package product members)。
  - `.claude/rules/` 中提到 TCA 的規則檔：`ios-data-layer.md`、`ios-design-system.md`、`ios-navigation.md`、`ios-ui-tests.md`、`ios-unit-tests.md`，另有 `apps/ios/CLAUDE.md`。

## Goals / Non-Goals

**Goals:**

- 所有畫面由 Kotlin Store 驅動、使用 LeoKit；App 不再依賴 TCA。
- 分頁、導覽、呈現佇列、啟動、App 鎖與失敗畫面的呈現由 Swift 的 `AppCoordinator` 與各分頁的 Coordinator 承擔，行為與 2.8.0 相同，導覽不變式有對應的測試。
- 啟動的判斷以平台中立的輸入表達，Android 可直接沿用 `AppSessionStore`。
- 規格、規則檔與守門測試只描述現行架構。

**Non-Goals:**

- 不停止反向寫回，不刪除 SwiftData 相關程式碼、寫入協調者、掛勾與三個 `…WriteBack` (屬 `13`)。
- 不做 Android (屬 `14`、`15`)。
- 不改照片的儲存規則 (`05` 的內容定址檔案)。
- 不把資料遷移狀態頁搬成 Kotlin Store (`10` 的決定；本 change 只把它從 TCA 改成薄的 SwiftUI)。

## Decisions

### 照片以路徑進出，時間訊號沿用 `10`

- 本 change 不新增時間能力：跨日與校時沿用 `10` 的 `AppEnvironmentEvents`。
- 挑選與正規化在平台 UI 端：SwiftUI 的照片挑選器取得影像後，由 `PhotoService` 依 `:capabilities` 的 `PhotoNormalizationSpec` (最長邊與 JPEG 品質，兩個平台共用同一組數值) 正規化，寫到照片目錄的 `.staging/`，把路徑以意圖送進 `OrderEditStore`。
- Kotlin 狀態只放照片參照 (雜湊、位元組數、已存或新挑選)；存檔時 repository 以 `05` 的 `PhotoStore.adopt(path)` 把暫存檔搬到內容定址位置。畫面以檔案路徑顯示 (`ViewState` 對映成 URL)。
- 寫回 SwiftData 時，`09` 的 `OrderWriteBack` 從內容定址路徑讀位元組並核對雜湊，與本 change 無關。
- 顯示時的雜湊核對 (`09` 交接)：`SharedOrderAdapter` 移除後，不再有讀出整張訂單照片的地方，毀損的檔案會直接顯示，`requestPhotoRepair` 也不會再執行。改由 Swift 的照片載入器負責：畫面以路徑與雜湊要照片，載入器在背景讀檔並核對，使用和 `OrderWriteBack` 同一個函式；相同才交給畫面。
  - 檔案不在、讀不出來或雜湊不符時，該格顯示讀取失敗，不顯示空白也不顯示毀損的圖；同時以訂單編號呼叫 `requestPhotoRepair`，由比對與對齊從 SwiftData 補回，補回後重新開啟畫面就能看到。已記錄兩邊都沒有照片的訂單不重複要求，沿用它現有的檢查。
  - 編輯表單沿用的照片以 `PhotoInput.Stored` 帶雜湊存檔，由 `:data` 現有的檢查確認檔案存在而且大小相符，不在 Swift 重讀一次。
  - `13` 停止寫回後沒有補回的來源，載入器只留下核對與讀取失敗的顯示。
- 決策來源：主對話代選，依架構審查建議；雜湊核對的位置處理 `09` 交接的事項。未採用「Kotlin Store 處理照片位元組」：狀態每次變動都帶著最多 5 張照片跨界，`ByteArray` 在 data class 內以參考比較相等，Swift 也無法建構。未採用「只靠每天的比對核對雜湊」：每天的比對不讀照片內容，使用者會先看到毀損的圖。

### 葉節點先行，樞紐一次換

- 順序的理由：編輯與合併是呈現的 destination、詳情是導覽 path 的元素、寫入是容器的子狀態，先換容器會出現「Kotlin 父層、TCA 子層」，需要 `09` 沒設計過的反向宿主。
- TCA Feature → Kotlin Store 或 Coordinator 的對照 (依序四組；第 1 至 3 組各兩個提交，第 4 組五個提交)：

| 組 | TCA Feature | 去向 |
| --- | --- | --- |
| 1 合併 | `OrderMergeFeature` | `OrderMergeStore` (帶參數的工廠：要合併的訂單編號)，`OrdersPresentationFeature` 的 destination 宿主；合併計算在 Kotlin，結果以輸出交給表單 (見「編輯表單的四種開啟方式」) |
| 2 編輯 | `OrderEditFeature`、`OrderEditPickersFeature`、`OrderEditPhotosFeature`、`OrderWritesFeature` 的存檔部分 | `OrderEditStore` (帶參數的工廠：`OrderEditSeed`)，自己經 repository 存檔與新增選項；存檔帶開啟表單時的內容當基底，寫入成功才關閉，衝突時依「訂單衝突畫面」處理；TCA 清單由 `09` 的變更序號重新載入 |
| 3 詳情 | `OrderDetailFeature` | `OrderDetailStore` (帶參數的工廠：訂單識別值)，`OrdersDetailNavigationFeature` 的 path 宿主 |
| 4 樞紐 | `OrdersFeature`、`OrdersLoadFeature`、`OrderListFeature`、`OrderFilterFeature`、`OrderCategoryPickerFeature`、`OrderWritesFeature` 其餘部分 | 一個 `OrderListStore`：載入、篩選、類別選擇與寫入 (刪除、單筆與批次狀態) 都是它的狀態，不另建 Store (見下方「Store 的粒度」) |
| 4 樞紐 | `OrdersPresentationFeature`、`OrdersDetailNavigationFeature`、`CampaignFeature` (路由)、`CampaignPresentationFeature` | 各分頁的 Coordinator：path 與呈現佇列 (見「每個視窗一個 AppCoordinator，每個分頁一個 Coordinator」) |
| 4 樞紐 | `RootFeature`、`RootLaunchFeature`、`LaunchBlockFeature` | `AppCoordinator` 與 Kotlin `AppSessionStore` 的啟動階段；阻擋原因的文字與狀態頁留在 Swift |
| 4 樞紐 | `AppLockFeature`、`PersistenceFailureFeature` | 同一個 `AppSessionStore` 的鎖定狀態與啟動階段 (可選的處置來自平台的啟動準備) |
| 4 樞紐 | `MoreFeature` | 「更多」根畫面：選單的導覽由 `MoreCoordinator` 負責；有狀態的部分 (偏好的顯示) 讀 `PreferencesRepository`，沒有狀態時不建 Store |
| 4 樞紐 | `LookupCatalogFeature`、Root 的 `CampaignLoadFeature` | 刪除：所有讀者都已是 Kotlin Store，直接訂閱 `LedgerQueries` 的查詢來源 |
| 4 樞紐 | `06` 的 `MigrationStatusFeature` | 薄的 SwiftUI 畫面加 `@Observable` 模型，只讀 Swift 的 `MigrationEngine` 並送請求 |

- **Store 的粒度**：有自己的 `Destination`、會從不只一處開啟，或壽命和父層不同的畫面才是獨立的 Store。只改父層狀態、或結果由父層寫入的 sheet、選擇器與 alert，是父層狀態的欄位。
  - 篩選 sheet 與 iPad 的類別選擇器只改清單的篩選條件，尚未套用的草稿與捨棄確認都是 `OrderListState` 的欄位。
  - 幾個 Store 共用的部分是 data class 加純函式，副作用由宿主的 reducer 產生。訂單表單新增主檔選項時使用 `11` 的 `LookupAddForm`，它放在不屬於任何管理畫面的 `presentation/lookups`。
  - 訂單表單把使用者的輸入與參考資料 (主檔選項、匯率、幣別) 分成兩個型別：參考資料重新載入時不會動到輸入，草稿也只保存輸入。
  - 表單存檔成功後停在不可再送出的狀態，直到宿主關閉它。
- 第 4 組較大：除了轉接，還有清單、篩選與類別選擇 (約 1,300 行) 與 AI 摘要提示的組裝要搬；同組內移除 TCA (見「移除 TCA 的範圍」)。
- `OrderListStore` 照 `09` 合成 Store 定下的清單寫法：列物件只在資料變更時建立一次，公式、金額字串與搜尋文字在副作用內以 `compute` 算好，reducer 只篩選與分組既有的列物件。完成後以真的訂單清單重跑 `SharedStoreHostPerformanceTests` (2,000 列，門檻與裝置照 `09`「合成 Store 與量測」)：不過門檻時照該節的順序處理，通過後刪除合成 Store、它的啟動參數與 `App/Testing/SyntheticOrderList/`，量測與注音的 UI 測試改用訂單清單與訂單編輯。
- 收款狀態切換：`11` 交給 `OrderWritesFeature` 的路徑在第 4 組改成 `CampaignDetailStore` 直接呼叫 `updateReceiptStatus`，帶畫面看到的訂單 (`SeenOrder`)；`OrderWritesFeature` 這時已併入 Kotlin。寫入失敗、訂單已在別處合併或刪除時由開團詳情顯示通知，同一筆訂單寫入中不重複寫入，不同訂單可以同時寫入。
- `11` 的開團自動收單只在 `CampaignListStore` 執行，時機照 `campaign-management` 的規定 (第一次讀到開團、跨日)；第 4 組刪除 Root 的投影後不再有第二個載入者。兩個視窗各有一份 `CampaignListStore`，但判斷過的日期由 `11` 的 `CampaignAutoCloseSchedule` 記在行程層級，開第二個視窗不會再判斷一次。
- 決策來源：主對話代選，依架構審查建議。未採用「先換訂單容器並設計反向宿主」：反向宿主只用兩三個提交就丟。

### 訂單衝突畫面

- 遇到的問題：`09` 讓過期的存檔不寫入，但衝突時只套用最新內容並通知，使用者的輸入會遺失。`09` 至 `11` 的所有視窗共用同一個根 `Store`，表單是 modal sheet，正常操作碰不到這個情況；本 change 之後 iPad 的兩個視窗可以同時改同一筆訂單。
- 決定，訂單編輯表單：
  - 存檔是 `Effect.Commit`，表單在寫入成功後才關閉。衝突或失敗時表單保持開啟，輸入與新挑選的照片都保留。
  - 衝突狀態放在 `OrderEditStore`，內容是基底、資料庫目前的訂單與使用者的輸入。畫面說明這筆訂單已在別處更新、這次沒有儲存，並列出目前的訂單和基底不同的欄位，每個欄位並列「目前的內容」與「我輸入的內容」。商品明細、費用與照片各視為一個欄位，不逐項合併。
  - 使用者有兩個選擇。「以最新內容繼續」把基底換成目前的訂單：使用者改過的欄位保留輸入，其餘換成目前的內容，回到表單由使用者確認後再按一次儲存；期間又有修改時再走一次同樣的流程。「捨棄我的修改」關閉表單，刪除新挑選照片的暫存檔。
  - 訂單已被刪除時只說明訂單已不存在、這次沒有儲存，並只能關閉。不以輸入的內容新增訂單。
  - 合併確認的來源已變更時，說明來源訂單已更新並關閉表單，由使用者重新選擇訂單合併；草稿的金額是由舊的來源算出，不能沿用。
- 照片也要比對：`09` 的基底不含照片，因為當時的 `fetchOrders` 不帶照片，而且兩張表單不會同時開啟。兩個視窗各換一次照片時，後存的會蓋掉先存的，所以 `saveOrderPersistingPhotos` 多收開啟表單時的照片雜湊清單，在同一個交易內和目前的清單比對，順序也算在內；不同時回報衝突，`Conflict` 另帶目前的照片參照。`saveOrder` 不動照片，維持 `09` 的比對。Swift 入口在本 change 移除，不需要相容的寫法。
- 狀態、批次狀態與收款狀態的衝突：`updateStatus`、`updateReceiptStatus` 帶畫面看到的狀態，只有訂單已在別處合併時才會衝突 (`09` 的規則)。這時清單與詳情顯示目前的內容，並通知這次沒有變更；沒有輸入可以保留，所以不開衝突畫面。
- 兩個視窗之外的來源 (例如主檔改名連動訂單) 走同一條路徑，不另外判斷來源。
- 決策來源：主對話代選，處理 `09` 交接的事項。未採用「自動合併兩邊的修改後直接存檔」：可能存進使用者沒看過的金額組合。未採用「仍要覆寫的按鈕」：會蓋掉使用者沒有修改的欄位。未採用「偵測到別處更新就鎖住表單」：多數更新和正在改的欄位無關，會打斷輸入。

### 編輯表單的四種開啟方式

- 遇到的問題：合併確認就是編輯表單，但工廠只考慮新增與編輯；換掉合併畫面之後，合併計算由誰做、照片怎麼交給還是 TCA 的表單都沒有寫。`15` 保存草稿也需要能還原的入口。
- 決定：`:presentation` 定義 `OrderEditSeed`，`makeOrderEditStore` 只收它：

| 情況 | 內容 | 誰建立 | 基底 |
| --- | --- | --- | --- |
| `New` | 可選的開團名稱 | 訂單分頁的新增、總覽的首次使用、開團詳情 | 沒有 |
| `Existing(orderId)` | 只有訂單編號，Store 自己讀訂單與照片參照 | 訂單清單與詳情 | 讀到的訂單與照片雜湊 |
| `Merge(primaryId, secondaryId, keptPhotoHashes)` | 兩筆來源的編號與要保留的照片；Store 重新讀來源並以 `:domain` 的合併規則算出草稿 | `OrderMergeStore` 的輸出 | 讀到的兩筆來源 |
| `Restored(draft)` | 可序列化的草稿 `OrderDraft` (欄位文字、訂單編號、基底、照片雜湊與暫存檔路徑) | `15` 的 Android | 草稿帶著的基底 |

  - 種子只帶編號與雜湊，不帶訂單內容：開啟表單時一律讀最新的內容，不會以清單上過期的資料當基底。讀不到訂單時顯示已不存在，只能關閉。
  - `iOS` 沿用現況，不使用 `Restored` (行程終止後回到根畫面)；型別與轉換在本 change 完成並測試，`15` 不必改 Store。
- **草稿的序列化**：`OrderDraft` 以 kotlinx.serialization 轉成 JSON 字串，帶格式版本。金額與數量以使用者輸入的文字保存，日期存 epoch 毫秒，枚舉存保存值；版本不認得或讀不懂時回傳失敗，由平台改開新的表單並說明草稿無法還原。
  - 暫存照片已被系統清掉時，只移除那幾張，其餘內容照常還原，並告訴使用者少了幾張。
  - 基底過期不在還原時判斷，照「訂單衝突畫面」在存檔時處理。
- **`Merge` 的照片已經不在來源訂單**：代表來源在選擇之後改過，和「來源已變更」一樣，說明後只能關閉。
- 第 1 組完成、第 2 組還沒換時：`OrderMergeStore` 的輸出帶合併後的訂單與保留的照片雜湊，由 TCA 的宿主以 `09` 已有的讀取函式把照片讀成位元組，交給現在的表單；存檔仍由 TCA 執行。第 2 組完成後改以 `Merge` 開啟。
- 合併存檔成功的輸出帶兩筆來源的編號，路徑上已不存在的訂單詳情由收到輸出的一方關閉。
- 決策來源：主對話代選。未採用「合併另做一個確認用的 Store」：欄位、驗證與存檔和編輯完全相同，會有兩份規則。

### 還在 Swift 的訂單規則

- 訂單清單的搜尋比對：查詢文字去頭尾空白、轉小寫之後，和搜尋文字都轉成 NFC 再比對是否包含；大小寫不分，全半形與變音符號視為不同，和現在的 iOS 相同。搜尋文字在建立列物件時就先算好。類別選擇、合併候選與選項選擇仍用忽略大小寫與變音符號的比對 (iOS 的 `localizedStandardContains`)，全形與半形視為不同，也和現在相同。
- `LedgerOrderItem.subtotal`、訂單清單的搜尋文字 (`searchableText`) 與照片張數上限 (`maxPhotoCount`) 搬到 `:domain`；`displayID` 已由 `11` 搬移、費用欄位的規則已由 `10` 搬移。`subtotal` 與搜尋文字各有 Swift 與 Kotlin 結果相同的對照案例。
- 成本明細的標題、顏色與圖示留在平台端。
- 決策來源：主對話代選，沿用 `10`、`11` 的分界。

### 每個視窗一個 AppCoordinator，每個分頁一個 Coordinator

- 範圍：`AppCoordinator` (`@Observable @MainActor`) 每個場景 (視窗) 一份，持有目前分頁與各分頁的 Coordinator，啟動階段讀自行程層級的 `AppSession`；分頁的 Coordinator (`OrdersCoordinator`、`CampaignsCoordinator`、`MoreCoordinator` 等) 持有該分頁的 path 與呈現佇列，path 元素與呈現項目持有 `SharedStoreHandle`，Store 的壽命規則沿用 `09`。寫法依「Presentation 沿用 ios-dev-kit 的 Coordinator，ViewModel 換成 Kotlin Store」。兩個視窗各有自己的 `AppCoordinator` 與 Store，資料一致由 repository 保證，兩個視窗同時編輯同一筆訂單依「訂單衝突畫面」處理。啟動、App 鎖與資料庫失敗是行程層級的狀態，見「行程層級的 AppSession」。
- 關閉 Store 的規則由 `09` 的 `RootFeature.State.sharedStores` 比對移到 Coordinator，內容不變，直接使用 `Shared/SharedStore/` 裡不依賴 TCA 的清單比對 (`SharedStoreList`)：每次改變 path 或呈現項目之後，比對前後的 handle，對移除的每一個依序「取走剩下的輸出 → 關閉 → 處理取走的輸出」。path 與呈現項目只能經 Coordinator 的方法或系統返回手勢改變，兩者都走同一個比對。
- 畫面關閉後才失敗的寫入：沿用 `11` 的 `StoreRuntime.lateFailureCount` (只增加的次數；`SharedStoreFaultReporter` 只記錄診斷，不發通知)，訂閱者由 Root 換成 `AppSessionStore`，已告知的次數也記在它的狀態。
  - 只有使用中的視窗顯示：它的 `AppCoordinator` 在沒有其他呈現之後等 1 秒才顯示，期間的多次失敗合併成一則；啟動還沒完成或 App 鎖定時不顯示，解鎖後再告知。
  - 文字內容照 `11`「畫面關閉後的寫入失敗」。
- **兩個視窗時的行事曆提醒**：同一個開團的提醒，整個 App 一次只處理一個。`11` 由常駐的開團清單 Store 排隊；每個視窗各有一份 `CampaignListStore` 之後，排隊改由行程層級的 `CampaignReminderQueue` 負責 (`:presentation`，在 `:bridge` 註冊為單例)。
  - 以開團識別碼排隊，先到先處理；不同開團互不等待，沒有人等待時不保留該開團的項目。
  - 建立、重建與移除事件，以及刪除開團都在排隊內執行；輪到時才從儲存層讀取目前的提醒連結，再決定要建立、重建、移除或不用做，不依 Store 狀態裡可能過期的連結。
  - 行事曆權限的詢問在排隊之外：系統對話框可能停很久，不可以擋住另一個視窗。
  - Store 關閉後，已經排入的工作仍做完，失敗的告知方式不變。
- 目的地詞彙沿用 `09` 在 `:presentation` 定義的 `Destination`，`10`、`11` 的 Store 已經以 `Navigate(destination)` 送出目的地。本 change 只加訂單與設定頁需要的 case，並把解讀的人由父層 Feature 換成 Coordinator，不改寫前面的 Store；iOS 與 Android (`15`) 的 Coordinator 解讀同一份。
- 對 Store 的請求 (例如編輯表單存檔後的提醒請求) 由收到輸出的 Coordinator 呼叫 `handle.host.send(intent)`，每個請求一次，規則與 `09` 相同。
- 導覽不變式從 reducer 搬到 Coordinator：同一目的地只有一條抵達路徑、切分頁不清空「更多」堆疊、呈現佇列的時序 (例如前一張 sheet 關閉後才呈現下一張)、從總覽新增訂單時在同一次更新內切到訂單分頁並呈現表單、深連結推入開團詳情。這些以 `AppCoordinatorTests` (Swift Testing，直接測 `AppCoordinator` 與各分頁的 Coordinator) 驗證，`RootFeature*Tests`、`MoreFeature*Tests`、`OrdersPresentation*Tests`、`CampaignRouterTests` 等被刪的 TCA 測試逐一對到 `AppCoordinatorTests` 或 Kotlin Store 測試。
- 啟動：`AppSessionStore` 把平台的啟動準備結果對應成啟動階段 (準備中、需要處理、需要重新啟動 App、資料可用)。準備本身是 `:capabilities` 的 `AppLaunchPreparer` 能力：以監聽的方式通知每次的結果，並執行使用者選的處置。「需要處理」帶可選的處置清單 (代碼、是否要先確認、是否要先解鎖) 與一段只有平台自己解讀的說明；「資料可用」帶平台中立的 `LegacyDataState` (`absent`、`pendingImport`、`imported`)。iOS 實作在 Swift 的 `Core/Migration/` (切換程序、匯入、`08` 的資料庫失敗處置，`13` 加上停止寫回後的情況)，Android 固定回報 `absent` 與資料可用。
  - 名稱不用 `LaunchPreparation`：Swift 的 `Core/Migration/Launch/` 已有同名的型別，負責其中一段判斷。
  - 選了需要解鎖的處置而 App 還鎖著時，Store 記住它，解鎖成功才交給平台執行；已經在驗證時等那一次的結果。
  - 傳入方式：`SharedEnvironment.makeAppSessionStore(preparer:)` 的工廠參數。iOS 的實作依賴 SwiftData 與遷移狀態檔，這兩者在 `initKoin` 之後才開啟，所以不放進 `IosPlatformBindings`，也不加第二個 attach 入口 (`09` 的通則：這類實作只有寫回一個 attach，其餘由使用它的 Store 的工廠參數傳入)。Android 傳固定結果的實作。
- **行程層級的 AppSession**：啟動、App 鎖、資料庫失敗與關閉後失敗的通知是同一個 Kotlin `AppSessionStore`，由 `@Observable @MainActor` 的 `AppSession` 持有它的 handle；`AppSession` 由 App 進入點建立一次，以 init 參數交給每個視窗的 `AppCoordinator`。
  - **資料能不能用與內容要不要遮住是兩個獨立的值**：啟動階段決定能不能建立 Coordinator 與 Store，鎖定只在上面蓋一層遮罩。鎖定不會關閉畫面，解鎖後回到原本的位置；離開「資料可用」時才關閉所有 Store。
  - **前景只在一處彙總**：平台把整個 App 的前景狀態 (iOS 是 App 層級的 `scenePhase`，Android 是行程的生命週期) 送成一個意圖，視窗各自的狀態不送。
  - `AppCoordinator` 只讀 `AppSession` 的階段，不自己啟動準備、不要求驗證。開第二個視窗時沿用目前的階段，不會再跑一次啟動準備，每次冷啟動只重試一次的規則不受影響。
  - 回到前景由 App 層級的場景狀態判斷 (任一視窗使用中就是使用中)，只要求一次 Face ID，解鎖後全部視窗一起進入一般介面；全部視窗都離開前景才重新鎖定。
  - 復原資料庫期間，全部視窗都顯示失敗畫面，沒有視窗會在復原途中讀取。
  - 決策來源：主對話代選，依架構審查建議。未採用「啟動、App 鎖與資料庫失敗各一個 Store」：選處置時要先解鎖、解鎖後才執行的順序會落在 Swift 的 `AppSession`，`15` 要再寫一次，也沒有 Kotlin 測試。未採用「每個 `AppCoordinator` 各持有一份」：第二個視窗會重跑啟動準備，兩個視窗各自要求 Face ID，一個視窗復原資料庫時另一個還在讀。
- 設定頁的資料遷移入口改由 `LegacyDataState` 決定 (`absent` 時不顯示)，取代 `10` 的工廠參數。
- Swift 測試 `MigrationLaunchPreparerTests` 驗證 iOS 實作的各情況 (`13` 擴充)；`AppSessionLaunchTest`、`AppSessionLockTest`、`AppSessionResolutionTest` 與 `AppSessionLateFailureTest` 驗證對應與 App 鎖的先後。
- `ui-test-element-identity` 的無障礙識別碼全部沿用，UI 測試不改選取方式。
- 決策來源：依架構審查建議；Coordinator 的範圍與分頁的切法由主對話代選，名稱見下一節。未採用「啟動判斷整段放進 Kotlin」：Android 會帶進只屬 iOS 舊資料的判斷。未採用「全 App 一份 `AppCoordinator`」：兩個視窗會為同一張 sheet 各建一個編輯 Store 卻共用一份呈現狀態。

### UI 測試的種子直接寫進共用資料庫

- 種子改經 Kotlin 寫入共用資料庫：種子與寫入它的程式放在只給 Debug 使用的模組 (分層表標 `isDebugOnly`)，iOS 由 `:bridge` 的 `src/iosDebugMain` 提供入口，Android 由 `:app` 以 `debugImplementation` 依賴；`09` 至 `11` 放在 `iosDebugMain` 的故障替身 (每次失敗、第一次失敗、延遲) 與平台無關，一起搬進這個模組，`iosDebugMain` 只留入口，`15` 不必重寫；種子的設定 (各 profile 的訂單、主檔、開團) 移到共用程式碼，`15` 的 Android 沿用同一批。harness 以 `06` 的遷移目錄與 `09` 的 `-BLUITestMigration` 為基礎，預設啟動直接寫共用資料庫並標記為已切換。
- SwiftData 種子只留給指定 `-BLUITestMigration` 的測試：`switched` 寫 SwiftData 種子，經匯入與切換進入主內容；`notSwitched` 維持 `09` 的行為，以空間不足中止切換並顯示阻擋畫面。沒有這個參數時不再等於 `switched`。
- 預設啟動的 SwiftData 是空的，啟動後的每日比對會把種子全部列為不同並開始對齊。所以 harness 標記已切換時，同時把今天的比對記為已完成 (`isComparisonDue` 看的 `lastCheckAt`)；寫回照常執行，狀態頁的寫入次數仍會增加。某一筆寫回因為 SwiftData 沒有原本的資料而結果不同時，會照正式流程比對並對齊，只把共用資料庫的內容補進 SwiftData，畫面不變。需要比對的 UI 測試使用 `switched`。
- 決策來源：主對話代選，依架構審查建議；比對的處理是核對 `08`、`09` 的啟動流程後補上。未採用「預設啟動也寫一份 SwiftData 種子」：又回到兩份種子，兩份不同時會誤報不符。

### Presentation 沿用 ios-dev-kit 的 Coordinator，ViewModel 換成 Kotlin Store

- 移除 TCA 之後，iOS 採用 `ios-dev-kit` 的「MVVM + Coordinator」，由 Kotlin Store 取代 ViewModel。Coordinator 的檔案位置、分區、`Route`／`Sheet` 與 `push`、`pop`、`popToRoot`、`present`、`dismissSheet` 依 kit 的樣板 (2026-12-26 起以 `apps/ios/CLAUDE.md` 的規則為準，樣板內容相同)；不修改 kit。
- 名稱兩個平台相同：App 層的根是 `AppCoordinator`，每個分頁一個 `<Feature>Coordinator`。Android (`14`、`15`) 用同樣的名稱與職責，內部以 Navigation 3 的返回堆疊實作，規則寫在 `apps/android/CLAUDE.md`。
- 使用者在 2026-12-26 決定 kit 只用於程式風格與 Swift 語法，架構以專案自己的規則為準，所以不在 `apps/ios/CLAUDE.md` 維護差異。下表是規劃時的對照，保留作為設計理由：

| 項目 | kit | 本專案 | 理由 |
| --- | --- | --- | --- |
| 畫面邏輯 | Swift ViewModel | Kotlin Store，畫面經宿主與 `ViewState` 使用 | 兩個平台共用 |
| 決定去哪裡 | ViewModel 呼叫 Coordinator | Store 送出 `Destination`，宿主交給 Coordinator 轉成 `Route`、`Sheet` 或切換分頁 | 目的地詞彙由兩個平台共用 |
| path 元素與呈現項目 | 只帶值 | 另持有 `SharedStoreHandle`，以識別值比較 | Store 的壽命等於導覽元素 (`09`) |
| 呈現 | 一個 `sheet` | 加上呈現佇列，前一張關閉後才呈現下一張 | 現行的導覽不變式 |
| 「更多」底下的 Feature | 每個 Feature 一個 Coordinator | 共用 `MoreCoordinator` 的堆疊 | 同一個分頁只有一個導覽堆疊 |
| `AppCoordinator` 的數量 | 未規定 | 每個視窗一份 | iPad 可以同時開兩個視窗 |
| 測試 | 不為 Coordinator 寫單元測試 | 寫 (`AppCoordinatorTests`) | 被刪的 TCA 導覽測試要有對應 |

- 決策來源：採用 Coordinator 的名稱與 kit 規則、兩個平台名稱一致、差異寫在專案而不改 kit 是使用者決定 (2026-12-22)；其中「差異寫在專案」由使用者 2026-12-26 的決定取代 (kit 不再規範架構，不必列差異)，不改 kit 仍成立；表中的差異由主對話整理。未採用原本的 `AppShell` 與各分頁的 Router：職責和 Coordinator 相同，另取名稱會讓人以為是新的架構。

### 移除 TCA 的範圍

- Presentation 架構已決定，見「Presentation 沿用 ios-dev-kit 的 Coordinator，ViewModel 換成 Kotlin Store」。
- swift-dependencies 的去留已決定，見「Swift 端改以 init 注入，移除 swift-dependencies」。
- 移除範圍 (第 4 組的第二個提交，swift-dependencies 除外)：
  - `ComposableArchitecture` 與只被它使用的套件；`LedgerChangeClient`、只給它用的 `ledgerChangeFeed()` 與 `LedgerChangeFeed` (`:data` iosMain，變更序號本身由 `LedgerQuery` 使用，留下)、三個 `refreshRequested(sequence:)` 與 `LedgerRefreshGate`；`Shared/SharedStore/TCA/` 整個目錄 (宿主、容器 view 的核心與清單比對在上一層，留下)；各 Feature 工廠的 `DependencyKey` 註冊 (工廠本體留下，改由 Coordinator 呼叫)；`RootFeature.State.sharedStores` 的比對 (改由 Coordinator 執行)；`ProjectionWriteBoundaryScanner` 中 TCA 投影的部分。
  - TCA 的焦點綁定 `.bind(_:to:)`：由 TCA 匯入，移除後相關畫面無法編譯。先以 `grep -rn "\.bind(" apps/ios/BuyLedger` 列出還在使用的畫面，改用 `Shared/SharedStore/` 新增的 App 自有 modifier，語意相同：宿主的 `focusedField` 與 `@FocusState` 雙向同步，畫面出現時先套用宿主的值。同時加入一次性的自動聚焦 (`09` 交接)：Store 在狀態中放一個帶識別值的聚焦請求，宿主處理一次後不再套用，切換分頁再回來時不會重新彈出鍵盤。
  - `SharedOrderAdapter`、`SharedCampaignAdapter`、`SharedLookupAdapter`，以及 `:data` 與 `:bridge` 中只給它們用的入口 (已無呼叫者)；寫入函式收 `dateTolerance` 的 `internal` 版本與它的測試 (只有 iosMain 的 `OrderLedger`、`CampaignLedger` 會傳容許值)；`SettingsService`、Swift 的 `AISummaryProvider` 與 `AiSummaryProviderCatalogTests` 留下，理由見 `decisions.md` D47。
  - `Core/Domain` 中已無引用的 Swift 型別、公式與對照測試 (以編譯與 `grep` 確認)。
  - `10` 交接的收斂：總覽與分析只為 TCA 根重新載入而送的 `RefreshRequested` 輸出刪除；設定的 `PreferencesChanged` 留下，由它切換 App 語言。`BiometricAuthenticator.authenticate` 改收驗證的用途 (進入 App、開啟 App 鎖)，文字由平台決定；`BiometryKind` 改成中立的臉部與指紋，不用 Apple 的產品名稱，在 `14` 綁定 Android 之前改完。`BLTypographyStyle` 沒有使用者的級距與沒有規格條文的無用 `BL…` 元件一起刪除；`BLStatusPill`、`BLTagPill`、`BLAvatar`、`BLTone` 只剩測試引用，但有色彩規格的條文，連同規格由 `13` 移除。
  - `10` 交接的量測：以 2,000 筆訂單量測常駐分頁不在畫面上時，每次帳本變更重算的時間；總和超過 100 毫秒或讓按鍵量測變慢時，改成離開畫面的 Store 只記下「需要重算」，回到畫面才算。數字與結論寫進 `decisions.md`。
  - 保留到 `13`：`swiftData(database:)` 組成的 Service (寫回與讀取探針仍需要)、`LedgerWriteCoordinator`、`LedgerWriteBackHook`、`LedgerExclusiveWork`、三個 `…WriteBack`、只剩讀取探針的三個 `…Mirror`、`Core/Migration/` 的 checksum、匯出器與遷移引擎。
- 同一提交刪除舊 TCA：回退方式是 revert 本 change 的 PR 或裝回 2.8.0，不在程式碼中並存兩套 (維護成本與重複的守門)。決策來源：主對話代選，取代計畫的「舊 TCA 留到下一個 build 穩定才刪」。
- 狀態還原：Kotlin Store 沒有狀態還原的掛鉤；iOS 沿用現況 (行程終止後重開回到根畫面)。Android 以 `rememberSaveable` 保存未送出的輸入會與 Store 的草稿形成兩個來源，所以 `15` 只保存訂單編輯的草稿 (見 `15`「訂單編輯草稿的保存」)。
- 決策來源：計畫的決定是 Phase 4 結束時移除 TCA；移除範圍由主對話代選。

### Swift 端改以 init 注入，移除 swift-dependencies

**Supersedes**: service-database-layer-alignment / 依賴規範的原始碼掃描守門

- 範圍：移除 TCA 之後留下的 Swift 程式碼，即各 Coordinator、平台能力的實作、`Core/Migration/`、保留到 `13` 的 `swiftData(database:)` Service、`Core/` 的 Client／Store／Database 與它們的測試。Kotlin 端不受影響 (Koin 只在 `:bridge` 組裝，類別以建構子接收依賴)。
- 依賴一律由 init 參數傳入，不給預設值；不用 `.shared`、不引入第三方 DI container (規則寫在 `apps/ios/CLAUDE.md`，和 kit 的寫法相同)。
  - 平台能力的實作直接遵循 `:capabilities` 的介面，不另外宣告 Swift protocol。
  - `swiftData(database:)` 組成的 Service 維持 struct 裝 closure 的形狀，只移除 `DependencyKey` 與 `DependencyValues` 註冊；它們在 `13` 移除，不為此改寫成 protocol。
  - 現在時間、曆法、時區、語系、時鐘與識別碼同樣由 init 傳入。畫面讀 SwiftUI 的 `@Environment(\.locale)` 不變。
- 組裝根在 `App/`：App 進入點建立一次，持有 production 的 `ModelContainer`、Client、Store、Service 與平台能力，再交給行程層級的物件與各視窗的 `AppCoordinator`。只有它可以讀系統的時間、曆法、時區、語系與產生識別碼。
  - 組裝順序照 `10`「啟動順序」：UI 測試設定的前半 (不需要資料庫的部分) → 組成 `IosPlatformBindings` 並呼叫 `initKoin` → 開啟 SwiftData，UI 測試設定的後半在這一步 → 遷移組裝 (建立寫入協調者，以 `attachWriteBack(_:)` 接上掛勾) → 其餘物件。`IosPlatformBindings` 的成員不可以依賴 SwiftData 或狀態檔，因為它們在這之後才開啟。
  - 容器已由 `AppLaunchConfigurator.preparePersistence()` 以 `PersistenceContainer.makeBootstrap()` 在 App 進入點建立，結果是 `LaunchPersistence` (`08` 完成)；本 change 只把 `prepareDependencies` 注入的部分改成以參數往下傳。
  - UI 測試 harness 以同一個組裝根傳入測試的資料庫、固定時間與失敗注入，不再呼叫 `prepareDependencies`。
- 測試：以同一組 init 參數傳入替身。未指定的操作被呼叫時測試要失敗，維持現行 `testValue` 全為 `unimplemented` 的效果。`TestEnvironment.fixDateEnvironment` 與 `DependenciesTrait` 刪除，固定的時間、曆法與時區改成測試支援的常數，由各測試傳入。
- 守門：`DependencyConventionScanTests` 改寫。刪除型別下標與 `testValue` 兩條；保留共用容器與 model container 兩條；Feature 邊界與畫面兩條改成不出現 `import Dependencies`、組裝根以外不讀系統的時間、曆法、時區、語系與隨機識別碼。每條規則都做變異驗證。
- 順序：第 4 組的第四、五個提交，在 reducer 都移除之後才做，不必同時維持兩種注入。移除 TCA 的提交裡仍用 `@Dependency` 的檔案先直接 `import Dependencies`，下兩個提交再改掉。
- 決策來源：採用 init 注入是使用者決定 (2026-12-22)；Service 維持現有形狀、組裝根的範圍、守門的改法與提交順序由主對話代選。未採用「保留 swift-dependencies」：離開 TCA 之後，父物件建立子物件要自己包 `withDependencies(from:)`，漏包時測試的覆寫不會傳下去，也不容易發現；剩下的物件大多在啟動時組裝一次，用不到它。

### 視覺數值掃描收尾

- `09` 已在試點加入 `VisualTokenScanTests` 並以允許清單逐組縮減，本 change 收尾。
- 第 4 組套 LeoKit 後刪除允許清單與它的型別：掃描涵蓋 `Features/` 的每一個檔案，沒有例外，0 與條件式其中一邊寫死的數值也算違規；找不到任何原始檔時失敗。`leokit-adoption` 的「Screens take visual values only from tokens」據此修改。
- 決策來源：計畫要求「LeoKit 防 hardcode guard」；收尾方式依架構審查建議。

### 規格盤點以需求標題逐份檢查

- 只以 TCA 的用語搜尋會漏掉以架構中性用語寫的需求，例如 `persistence-error-contract`、`lookup-management`、`campaign-calendar-reminder`、`order-write-integrity`、`ui-test-launch-harness`，所以要逐份過需求標題。
- 第一個盤點 task：以 `grep -rlnE "TCA|TestStore|[Rr]educer|@Shared|@Dependency|SwiftData|Service|Feature" openspec/specs` 加上逐份過需求標題，列出所有描述 Swift 端實作方式的需求，逐條判斷：仍適用 (改寫成 Kotlin Store、Coordinator 或平台能力的說法)、已被新規格取代 (移除)、不受影響。改寫與移除以 `/spectra-ingest` 補進本 change 的 delta spec。
- 已知要移除：`test-guard-effectiveness` 的「Feature reducer tests run through TestStore」、`app-layer-boundaries` 的「Feature actions are grouped by who is allowed to send them」與「A screen backed by a shared store is hosted by its parent feature」、`shared-presentation-store` 中只屬共存期的三條 (「Shared stores and TCA features see the same data」、「A change from a shared store reloads the matching TCA state」、「Campaigns are closed automatically in one place during coexistence」)；「A shared store and its parent communicate through defined channels」改寫成 Coordinator 與 Store 之間的通道。
- 已知要改寫：`order-write-ordering` 的「Order write paths update presented state only after persistence resolves」保留合併先改畫面的例外，表單改成寫入成功才關閉之後，合併不必再先改畫面，盤點時移除這個例外。`shared-ledger-database` 的「Repository writes match the Swift services」以 Swift Service 描述，Swift 的寫入入口移除後改以 fixture 記錄的結果描述。
- `.claude/rules/` 與 `apps/ios/CLAUDE.md` 中 TCA 的規則同步改寫或刪除 (刪除前列出候選給使用者勾選)。
- 決策來源：主對話代選，依架構審查建議；刪除規則條目由使用者確認。

### 收尾順序與 Phase 4 結束

- 開工條件只有 `11` 的 PR 已開，而且 CI 與獨立審查都通過；實作、測試與審查不必等 `11` 合併。合併本 change 之前，`11` 要已合併；`09` 至 `12` 都在本 change 的 build 確認之後才封存。
- 依 `kmp-migration-governance`「Each phase closes in a fixed order」的共用 build 規則：以凍結的 2.7.0 (build 425 以後的 tag，424 缺修正不可使用) 與 2.8.0 的 tag 在模擬器各演練一次回退 → 兩個回退目標的到期日足夠，本 change 的 PR 帶版號 3.0.0 與 build 號，四個分支都併入最新的內容並通過 CI → `09` 至 `12` 的 PR 都只差「前一個 PR 已合併」時依序合併 → 使用者先做 Finder 本機備份 → 從 feature branch 出 build、上傳、標 tag → 使用者一次確認四個 change 的項目 → `09` 至 `12` 依序 archive (短命分支經 PR 合併)，之後刪除 `kmp/phase-4-shared-presentation` 與 `-10`、`-11`、`-12`。
- 2.8.0 是切換後唯一的回退目標，而且使用者會從它直接升級到本 change 的 build，所以要另外演練：從 2.8.0 升級、寫入、裝回 2.8.0、再升級，資料都要相同。
- 這個 build 之後要走完一輪完整代購 (含照片與合併)、期間每天比對相同，才能開始 `13` (使用者決定 (2026-12-22))。
- 決策來源：依 `01` 的收尾順序與治理規格的 Phase 6 進場條件；四個 change 共用一個 build 是使用者的決定 (`09` 的 G8)。

## Implementation Contract

- **每組**：換 Store 的提交 snapshot 不更新參考圖即通過；套 LeoKit 只更新該組參考圖並從 `VisualTokenScanTests` 允許清單移除該組檔案 (第 4 組完成後整份清單刪除)；Kotlin Store 測試對照表；`Guards` 0 失敗。
- **寫入與照片**：新增含照片的訂單、編輯不改照片、刪除訂單、合併兩筆訂單、批次改狀態、開團詳情切換收款狀態後，共用資料庫與 SwiftData 的 checksum 相同；照片在重新開啟編輯後一致；Kotlin 狀態不含位元組 (`OrderEditStoreOpenTest` 斷言狀態只含照片參照)；照片檔不在與雜湊不符時顯示讀取失敗，並各要求一次補回。
- **衝突**：`OrderEditStoreSaveTest` 涵蓋衝突時不寫入且表單與輸入都在、列出的欄位、「以最新內容繼續」後改過的欄位保留而其餘換成目前的內容、再次衝突、訂單已刪除、合併來源已變更 (含要保留的照片已不在來源)、草稿還原時缺照片與讀不懂的草稿；`OrderRepository` 的測試涵蓋照片清單不同時不寫入，資料列與照片檔都不變；訂單已在別處合併時，狀態更新只顯示目前的內容並通知。UI automation 在 iPad Air 11 (M4) 模擬器以兩個視窗編輯同一筆訂單並各換一次照片。
- **Coordinator**：`AppCoordinatorTests` 涵蓋「每個視窗一個 AppCoordinator，每個分頁一個 Coordinator」列出的導覽不變式；被刪的 Root、More、呈現與導覽類 TCA 測試都有對應 (對照表)；移除 path 元素或呈現項目後 Store 關閉一次、關閉前的輸出送達，以及關閉後才失敗的寫入只由使用中的視窗通知一次，各有測試；受影響的 UI 測試類別 0 失敗 (無障礙識別碼不變)；UI automation 在 iPhone 17 與 iPad Air 11 (M4) 模擬器實測五個分頁、App 鎖、資料庫失敗畫面 (以 UI 測試的失敗注入)、跨日後日期標題更新、從總覽新增訂單 (截圖紀錄)。
- **AppSession**：`AppCoordinatorTests` 涵蓋兩個 `AppCoordinator` 共用一個 `AppSession` 時，第二個視窗不重跑啟動準備、解鎖一次兩個視窗都進入一般介面、復原途中兩個視窗都是失敗畫面。
- **啟動**：`AppSessionLaunchTest`、`AppSessionLockTest`、`AppSessionResolutionTest` 與 `AppSessionLateFailureTest` 以工廠參數傳入替身的準備結果，涵蓋各準備結果的對應、鎖定時資料階段不變、需要解鎖的處置在解鎖成功後才執行一次、驗證失敗時不執行、回到前景只要求一次驗證，以及 `LegacyDataState.absent` 時直接進入一般介面且設定頁沒有資料遷移入口；`MigrationLaunchPreparerTests` 涵蓋 iOS 的已切換、待匯入、切換中止與資料庫失敗。
- **種子**：預設啟動的 UI 測試不經 SwiftData 匯入，啟動時也不做比對 (以 harness 的計數確認)；`-BLUITestMigration switched` 的測試仍走匯入與切換，`notSwitched` 顯示阻擋畫面。
- **按鍵量測**：`SharedStoreHostPerformanceTests` 以真的訂單清單跑完 2,000 列，在 iPhone 17 模擬器與實機 iPhone 12 都符合 `09` 的門檻；`grep -rn "SyntheticOrderList" shared apps/ios` 沒有結果。安裝到實機要使用者同意。
- **TCA 移除**：`grep -rn "ComposableArchitecture" apps/ios --include='*.swift' --exclude-dir=Guards` (守門測試的規則與案例會寫到這個名稱，不算) 沒有結果；`project.xcproj` 與 `Package.resolved` 不含 `swift-composable-architecture`；`grep -rnE "Shared(Order|Campaign|Lookup)Adapter|LedgerChangeClient|LedgerRefreshGate|refreshRequested" apps/ios/BuyLedger` 與 `grep -rn "dateTolerance" shared` 沒有結果；`Shared/SharedStore/TCA/` 不存在；原本使用 `.bind(_:to:)` 的畫面以 UI 測試確認鍵盤「完成」、送出後移到下一欄與開啟表單時的自動聚焦；建置、全部單元測試與受影響的 UI 測試類別通過。
- **注入**：`grep -rnE "import Dependencies|@Dependency|withDependencies|prepareDependencies" apps/ios --include='*.swift'` 沒有結果 (守門測試的案例文字除外)；`project.xcproj` 不含 `swift-dependencies`；改寫後的 `DependencyConventionScanTests` 每條規則放入違規寫法時失敗，還原後通過。
- **視覺數值守門**：故意在一個畫面寫 `.padding(13)`，`VisualTokenScanTests` 失敗並指出檔案與行；還原後通過；掃描沒有例外清單。
- **規格**：`spectra validate` 通過；被移除的需求在本 change 的 delta 中有 Reason 與 Migration。
- **範圍外**：停止寫回、Android。

## Risks / Trade-offs

- [訂單編輯是最複雜的畫面，換 Store 時行為容易遺漏] → 換 Store 前先把 `OrderEditFeatureTests` 等 TCA 測試逐條列成對照表，Kotlin Store 測試全部對上才刪 TCA 測試。
- [第 4 組一次換掉樞紐與導覽] → 前三組完成時所有子畫面已是宿主形式，樞紐不再有子畫面的狀態；第 4 組拆成換 Store、移除 TCA、套 LeoKit、平台實作改 init 注入、其餘改 init 注入並移除 swift-dependencies 五個提交，各自審查。
- [組裝根改寫時打亂啟動順序，或建出第二個 `ModelContainer`] → 組裝根只在 App 進入點建立一次；以 UI 測試確認 degraded 時的失敗畫面與復原，並以守門掃描擋下共用容器的靜態存取。
- [導覽不變式從 reducer 測試換成 `AppCoordinatorTests`] → 對照表逐一對應，Root、更多、深連結與各分頁的 UI 測試類別與 UI automation 補足。
- [衝突畫面很少出現，出錯時不容易發現] → 每種衝突都有 `OrderEditStoreSaveTest` 的案例，並以兩個視窗實際操作一次。
- [真的訂單清單不過按鍵量測的門檻] → 清單照 `09` 量過的寫法實作；仍不過時照 `09`「合成 Store 與量測」的順序處理，通過前不刪除合成 Store，方便找出差異。
- [同一提交刪除 TCA，沒有並存期] → 回退靠 revert PR 或裝回 2.8.0；`12` 的 build 要走完一輪完整代購才進 `13`。
- [移除 TCA 讓大量守門測試與規則失效] → 守門與規則的改寫列在同一個 change，刪除規則前讓使用者勾選。

## Migration Plan

- 依「收尾順序與 Phase 4 結束」：使用者先做 Finder 本機備份，再出 3.0.0 的第一個 build；確認後 `09` 至 `12` 依序 archive，並刪除它們的 phase branch。
- 回退：revert 本 change 的 PR (TCA 會隨之回來)；或裝回 2.8.0。
