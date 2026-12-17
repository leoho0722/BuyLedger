---
paths:
  - "apps/ios/BuyLedger/Core/**"
  - "apps/ios/BuyLedger/Features/{Orders,Campaigns,Lookups,Customers,Dashboard,Insights,More}/**"
  - "apps/ios/BuyLedger/Features/App/Presentation/Root/Root{Feature,NavigationOperations}.swift"
  - "apps/ios/BuyLedger/Features/App/Presentation/RootLaunch/RootLaunch{Feature,Operations}.swift"
  - "apps/ios/BuyLedgerTests/**/*{Persistence,Migration,Database,Residue,Shape,Backfill}*.swift"
  - "apps/ios/BuyLedgerTests/**/{Order,Campaign,Lookup}Service*.swift"
---

# iOS 資料層與 SwiftData

## 容器與注入

- **容器共用、Service 注入與 `liveValue` 不 seed 的規則在 `apps/ios/CLAUDE.md` 的「環境相依性與依賴注入」**。
- **持久層是普通 `actor` 的 `BuyLedgerDatabase`，不用 `@ModelActor`**：macro 綁定單一長命 `modelContext`，正是 save 失敗後殘留的成因 (見「訂單寫入」)；`@ModelActor` 的 init 還帶 main actor 隔離，只能在 `async` context 建立，同步的 computed `liveValue` 無法建立它。

## 訂單寫入

- **建立與更新分兩個入口**：`OrderService.createOrder` 遇到同編號資料列拋 `OrderError.identifierCollision` 且不寫入；`saveOrder` 才是 upsert。
    - 表單驗證通過後送 `delegate(.saveRequested)`，容器轉給 `OrderWritesFeature`，採用 `OrderDraft.resolveWriteResult` 算出的意圖呼叫 `createOrder`／`saveOrder`，不自行以 `editState.original == nil` 重算：兩者在並行刪除或詳情堆疊過期時會分歧，撞號會退回靜默覆寫。
- **每次讀寫都經 `BuyLedgerDatabase.read`／`write` 取得一次性 `ModelContext`；`write` 成功只呼叫一次 `save()`，closure 拋錯或 `save()` 失敗就丟棄該 context，不呼叫 `rollback()`**：長命 context 在 save 失敗後，即使 `rollback()` 讓 `hasChanges` 變回 `false`，model 實例仍留著改過的值或刪除標記，之後對同一筆資料的寫入會把殘留帶進 store。
    - Service 不持有跨呼叫的 `ModelContext`／`ModelContainer`，closure 內只回傳 `Sendable` 的 domain 值，不回傳 `@Model`。
    - 一次性 context 建立後設 `autosaveEnabled = false`，不可移除：`TestStore` 的 main serial executor 讓 `write` 跑在主執行緒，存檔失敗而被丟棄的 context 會被 SwiftData 反覆重存 (`Code=1560`)，撞上同一 process 內遷移測試的容器而整個測試 process 崩潰。
    - closure 是同步的，網路、行事曆、使用者確認等 `await` 步驟留在 Service 或 Feature，分成多次 `read`／`write`：`refreshIfStale`、付款方式更正 (確認前讀筆數、確認後寫入)、行事曆都不是單一交易。
    - 改動 `BuyLedgerDatabase` 的 context 生命週期或錯誤處理後跑 `OrderServiceResidueTests` (刪除首次儲存失敗後重試、同 id 建立、同 id 更新三個情境) 與 `CampaignServiceTests` 的 `renameCampaign_訂單更新儲存失敗後_改名不帶入失敗欄位`。
- **資料表無唯一性約束 (CloudKit 限制)，「查撞號再插入」必須在同一個 `write` closure 內完成**：`BuyLedgerDatabase` 是 actor 且 closure 同步執行，其他寫入插不進查詢與插入之間；拆成兩次呼叫會讓同編號並發寫入各自查無、各自插入。
    - live 只有一個 `BuyLedgerDatabase` 實例 (依賴快取只求值一次 `BuyLedgerDatabaseKey.liveValue`)，Service 內不另建；`OrderServiceTests.liveValue_連續解析兩次_取得同一資料庫實例()` 與 `OrderServiceConcurrencyTests.createOrder_並行建立相同識別值_只成功一筆其餘明確撞號()` 守門。
- **`LedgerOrder.id` 存完整長度的隨機識別碼，不截短**；需要短碼顯示時用 `LedgerOrder.displayID`。
- **`LedgerOrder` 是 immutable struct**：改欄位用 `rebuilt(...)` 只帶要改的欄位重建整筆 (參考 `renaming*`／`removingCampaign` 系列擴充方法)。
    - 新增 stored property 時同步補 `rebuilt` 的參數，並在 `LedgerOrderRebuildTests.makeOrder` 給非預設值：漏補時新欄位每次重建都靜默回到預設值，`makeOrder` 只用預設值時測試抓不到。
    - 新欄位帶預設值時，另外檢查其他逐欄對映：`OrderDraft.makeOrder` 的新訂單分支 (直接呼叫 `LedgerOrder(...)`) 與既有訂單分支 (呼叫 `rebuilt(...)`)，以及 `OrderRecord` 的 `init(order:)`、`apply(_:)` 與 `toDomain`。這些地方漏傳照樣編得過：新訂單分支漏傳等於新訂單一律存成預設值，既有訂單分支漏傳則該欄位的編輯不會寫入，`apply(_:)` 漏寫則更新時新欄位不會落盤。
- **照片位元組不隨訂單列常駐**：`OrderService.fetchOrders` 以 `propertiesToFetch` 排除 `photos` (回傳空陣列不代表沒有照片)，需要時用 `fetchOrderPhotos`；高頻的整表或多筆讀取路徑不得碰 `photos`。
    - `OrderRecord` 新增欄位要同步加進共用清單 `OrderRecord.propertiesToFetchExcludingPhotos` (`OrderService.fetchOrders` 與費用項目改名改寫訂單共用)：漏加時讀回的值仍正確，但該欄位改在讀取後逐筆延遲載入，讀取效能無聲退化；`OrderServicePropertiesToFetchTests` 守門 (比對清單與 target 的 `OrderRecord` 屬性，並確認兩個呼叫端都引用共用清單)。
    - `@Attribute(.externalStorage)` 對 `[Data]` 陣列不生效，不要依賴它。
- **`OrderRecord.apply(_:)` 永不寫照片**：照片只在插入 (`OrderRecord.init(order:)`) 與 `saveOrderPersistingPhotos` 的顯式覆寫時落地；不要把 `photos` 併進 `apply(_:)`，否則漏改的路徑會讓照片消失。

## 跨檔不變式

- **五種主檔 (訂單來源、商品類別、付款方式、對帳狀態、費用項目) 以 `@Shared(.lookupCatalog)` 的 `LookupCatalog` 為單一來源**，管理頁 CRUD 依種類分給管理 Feature：付款方式走 `PaymentMethodManagementFeature`，訂單來源走 `OrderSourceManagementFeature`，費用項目走 `FeeItemManagementFeature`，商品類別與對帳狀態走共用的 `LookupManagementFeature` (只接受窄型別 `LookupManagedKind`，建不出已有自己管理 Feature 的種類)。訂單來源的費用與接受的付款方式隨訂單來源一起讀寫。
    - 目錄以 `LookupService.fetchCatalog` 單次讀取，讀取失敗的種類記在 `LookupCatalogReadResult.failedKinds` 並保留原值；每筆主檔寫入在同一個 `write` 結尾讀出完整目錄並回傳，呼叫端整份採用，`LookupCatalog` 沒有逐項更新函式：記憶體端不重做寫入規則 (撞名合併、旗標合併)，交易內讀不出完整目錄時整筆寫入失敗。
    - 主檔目錄的寫入者只有 `Features/Lookups/` 內的 Feature (四個管理 Feature、`PaymentMethodCorrectionFeature`、`LookupCatalogFeature`)，其他功能 (含訂單端的 `OrdersFeature`、`OrderListFeature`) 以 `@SharedReader(.lookupCatalog)` 唯讀 (`ServiceOwnershipScanTests` 掃描 `Features/` 下 `Lookups` 以外的功能目錄，不得出現可寫入的 `Shared(.lookupCatalog)` 或 `Shared<LookupCatalog>`)。所有訂單載入都排在主檔目錄讀取結束之後 (Root 先送 `.more(.catalogLoadRequested)`)；表單新增選項經 Root 與 `MoreFeature` 交給 `LookupCatalogFeature` 落盤，成功才更新目錄，結果以 `.orders(.rootRequest(.optionAdditionCompleted(_:isStored:)))` 送回容器。
    - 表單已選訂單來源時，選擇器新增付款方式經 `LookupService.addAcceptedPaymentMethod` 在同一次 `database.write` 內寫入主檔與該訂單來源的接受清單；名稱已存在時只加入接受清單、保留主檔旗標，不以表單上的旗標覆寫。
    - 持久層改名成功後，`LookupManagementFeature` 或 `OrderSourceManagementFeature` 送出 `.delegate(.itemRenamed)` (付款方式與費用項目的編輯不送這個 delegate，見下方「付款方式編輯是一次原子操作」與費用項目條目)，`MoreFeature` 帶上主檔種類轉成 `.delegate(.lookupItemRenamed(kind:rename:))`，Root 送 `.orders(.rootRequest(.cascade(.lookupItemRenamed(kind:rename:))))`；容器轉給 `OrderWritesFeature`，由 reducer 的 `applyCascade` 更新共用訂單 (請求型別是 `OrdersCascadeRequest`)，分派經 `LookupKind.isReferenced(by:name:)`／`LookupKind.renamingReference(in:from:to:)` 處理。
    - 新增主檔種類時，編譯器只標出對種類窮舉的 switch：`LookupCatalogKind` (目錄的逐種類讀取與替換 (`LookupCatalogRecords.readItems`、`LookupCatalog.replaceItems`)、入口與管理畫面文字)，`LookupManagedKind` (`LookupCatalogRecords.renameItem`、`catalogKind`、`lookupKind`)，以及訂單會引用時 `LookupKind` 的窮舉 switch (訂單引用與改名 (`isReferenced`、`renamingReference`)、`LookupCatalogRecords.addItem`／`removeItem`、`LookupCatalog.names(for:)`，以及 Orders 端的新增選項 (`OrderEditOptions.applyAddition`、`OrderEditFeature.State.applyAddedOption`))。
        - `MoreFeature.Entry` 與 `Path` 是手寫列舉，新種類不會被要求補 case；補上 case 之後，推入對照、標題、圖示與 identifier 由窮舉 switch 標出。
        - 仍會靜默漏補的是 `MoreView.entryList` 手寫的入口列，以及 `MoreFeature.core` 的 `case .path: return .none` (新管理 Feature 的 delegate 沒有轉送時被吞掉)。
        - 新種類要決定加進 `LookupManagedKind` 走共用管理，或另立管理 Feature (補 `MoreFeature.Path` case、分欄層宿主與 `MoreView` 的分派)。
    - 入口與管理畫面的文字由 `LookupCatalogKind` 提供，`LookupKind` 只留訂單引用與改名的對映。
    - 共享範圍為主檔目錄 (`.lookupCatalog`)、幣別清單 (`.currencyCodes`)、訂單與開團容器的無鍵資料及載入狀態、`MoreFeature.State.orders` 與 `MoreFeature.State.ordersLoadState` 投影；其他跨 feature 狀態 (總覽與分析的訂單、開團與載入狀態，偏好等) 由 Root 以 `onChange` 投影成副本，跨 feature 意圖以 delegate 交給 Root，擴用前先確認需要共用引用。
    - 投影判準：Root 的投影目的地是推入或呈現時才建立的元素、且顯示期間要跟著更新時，才用宿主持有的無鍵 `@Shared` 加元素的 `SharedReader`；常駐的子 State (總覽、分析) 用副本。新增這類投影時在 `ProjectionWriteBoundaryScanner.sharedProjections` 加一列，並把屬性名列進宿主在 `projectionOwners` 的 `properties`，否則守門不涵蓋。
    - 宿主已因推入的元素持有共用引用時，同一宿主下的常駐子層讀同一份 `SharedReader`，不另存副本 (例如 `CampaignListFeature.State.orders`)。
    - `NameLookupRecordProtocol` 協定遵循放各記錄檔尾端的 extension，不碰型別主體：主體變動會改變 SwiftData 指紋、破壞 migration。
- **開團資料以 `CampaignFeature.State` 的無鍵 `@Shared` 為來源**：`campaigns`、`orders` (訂單投影)、`reminderLinks`、`isShowingUnpaidOnly` 四份，建立容器時同時指派給自己與各子 Feature 的 State，父子共用同一份引用。
    - 子 Feature 的 `init` 對唯讀資料只接 `SharedReader`，由父層以 `SharedReader(_:)` 轉換後傳入：`SharedReader` 沒有 setter 與 `withLock`，列表與詳情在編譯期就無法寫入投影與連結。
    - 開團與「更多」的訂單投影僅由 Root 以 `state.campaigns.$orders.withLock` 與 `state.more.$orders.withLock` 寫入，不能當成訂單資料來源；`Features/Campaigns/` 與 `Features/More/` 內投影的 `$orders` 只能作為 `SharedReader(` 的引數，`ProjectionWriteBoundary*Tests` 守門。
    - `MoreFeature.State.orders` 是同型的投影，推入客戶頁時以 `SharedReader(state.$orders)` 傳入。`MoreFeature.State.ordersLoadState` 同樣只由 Root 寫入，推入客戶頁時以 `SharedReader(state.$ordersLoadState)` 傳入；它不是載入狀態的來源，「更多」內不得寫入。
    - 共享寫入在 reducer 內同步完成，不移到 effect 裡再回送：`RootFeature` 的 `onChange(of: \.campaigns.campaigns)` 只觀察得到 reducer 內的 `withLock`。
- **訂單資料以 `OrdersFeature.State.orders` 的無鍵 `@Shared` 為來源**：容器建立同一份引用交給子層，清單與詳情只接 `SharedReader`，容器本身不寫。
    - 只有 `OrdersLoadFeature` (套用讀取結果) 與 `OrderWritesFeature` (寫入結果、cascade、`storedOrdersApply` 整筆替換) 在 reducer 內以 `withLock` 更新來源；不在 `.run` effect 內寫，也不外傳可寫引用，`ProjectionWriteBoundary*Tests` 分別守住來源與 Root 的投影寫入。
    - Root 的 `onChange(of: \.orders.orders)` 在實際修改來源的那一次 action 同步開團、「更多」、總覽與分析；這一次是載入回應、寫入回應或 `writes` 套用 cascade 的 action，不能以最初請求或 delegate 的時點代替。
    - `campaigns` 是容器持有的無鍵 `@Shared` 開團投影，清單只接同一份 `SharedReader`；容器可寫，但只有 Root 在 reducer 內以 `state.orders.$campaigns.withLock` 同步，Orders 內部與 helper 不寫入、不外傳可寫引用或重綁 projected reference，由 `ProjectionWriteBoundary*Tests` 守門。
    - `defaultCurrency`、`aiSummarySettings` 是 Root 寫入 Orders 的投影，Orders 內部與 helper 只讀；Root 透過容器的 State 方法處理新訂單、日期刷新與篩選導覽，不直接改清單子 State。
- **幣別清單以 `@Shared(.currencyCodes)` 在記憶體內共用**：Root 的 `RootLaunchFeature` 在 `refreshIfStale` 後讀一次 `fetchCodes`，刷新失敗也讀快取，成功且非空才更新；Orders 只以 `@SharedReader(.currencyCodes)` 建立選項。
    - 讀取失敗或空結果保留原值；只有共用清單為空時，表單選項才使用 `CurrencyCode.defaults`。
- **付款方式旗標正規化只有 `LedgerOrder.applyingPaymentMethodFlags(...)` 一處**：折抵上限與對帳狀態清空兩條規則都在這裡，手動編輯與回溯更正共用。
- **主檔改名是一次原子操作**：`LookupService.renameItem` 只接受 `LookupManagedKind` (商品類別與對帳狀態，只含名稱的主檔)，在一次 `database.write` 內改主檔與引用訂單，成功只 `save()` 一次；任一步失敗就丟棄整個 context，不能讓主檔與訂單只改一邊。名稱撞到既有項目時依主檔規則合併。
    - 訂單來源與付款方式不經 `renameItem`，改名由各自的整筆寫入 (`updateOrderSource`、`applyPaymentMethodEdit`) 在同一交易完成，改名入口才不會丟失設定；`LookupService` 沒有只改主檔不改訂單的操作，否則會留下孤兒引用。
- **付款方式編輯是一次原子操作**：`LookupService.applyPaymentMethodEdit` 在單一 `database.write` 內更新主檔，並以原名稱選取訂單後重算，失敗整批丟棄；`countOrders` 提供確認筆數。
    - 只更新既有訂單、不插入；交易內選取到零筆訂單時只更新主檔。
    - `PaymentMethodCorrectionFeature` 旗標有變時先以 `countOrders` 讀筆數，確認後才呼叫 `applyPaymentMethodEdit`；兩者之間若另有訂單寫入，確認筆數可能與實際重算的筆數不同，寫入一律以資料庫當下的訂單為準。
    - 取消確認時主檔旗標也不套用；零筆受影響或旗標未變的純改名不出現確認。
    - 資料流：`PaymentMethodCorrectionFeature` 讀筆數並要求必要確認 → `LookupService.applyPaymentMethodEdit` 原子寫入並回傳訂單與完整目錄 → `PaymentMethodCorrectionFeature` 整份採用目錄並送 `.delegate(.edited(plan))` → `PaymentMethodManagementFeature` 原樣轉送 `paymentMethodEdited` delegate → `MoreFeature` 原樣轉送 → Root 送 `.orders(.rootRequest(.storedOrdersApply(plan.affectedOrders)))` → 容器轉給 `OrderWritesFeature` 在 reducer 內處理 `storedOrdersApplyRequested`，原樣替換現存訂單 (編號重複時以後者為準)，不重算旗標、不重複落盤、不加回等待期間被刪除的訂單；改動時一併檢查這些型別。
    - 付款方式編輯成功不走 `.delegate(.itemRenamed)`：旗標是權威覆寫，語意與更名 cascade 不同。
    - 費用項目改名與合併走同一條替換請求：`LookupService.updateFeeItem` 在同一筆交易內改寫訂單來源設定與訂單的費用清單 (同一張訂單出現同名費用時合成)，回傳 `FeeItemWriteResult` (完整目錄與 `affectedOrders`) → `FeeItemManagementFeature` 整份採用目錄並送 `.delegate(.feeItemOrdersRewritten(orders))` → `MoreFeature` 原樣轉送 → Root 送同一個 `.orders(.rootRequest(.storedOrdersApply(orders)))`；Root 與 `OrderWritesFeature` 不重做合成規則。刪除 (費用項目、付款方式、訂單來源) 不改寫記憶體內的訂單。
- **開團刪除在單一 `database.write` 交易內完成**：`CampaignService.removeCampaign` 移除 `CampaignRecord`、剝除所有訂單 `campaignNames` 中的該名稱、移除 `CampaignReminderRecord`，最後單次 `save()`，並回傳被移除提醒連結的行事曆事件 id。
    - 行事曆事件在本機刪除成功後才移除，失敗不回滾，但要以 `CampaignReminderFeature` 的 `delegate(.failed(.eventRemovalAfterDeleteFailed))` 告知。
    - 資料流：`CampaignWritesFeature` 收到刪除結果才更新共用開團並送 `delegate(.deleted)` → `CampaignFeature` 移除該開團的詳情，再送 `delegate(.campaignDeleted)` 與 `.reminder(.campaignRemoved)` → Root 送 `.orders(.rootRequest(.cascade(.campaignDeleted(name))))` → 容器轉給 `OrderWritesFeature` 在 reducer 內調整共用訂單；改動時一併檢查這些型別。開團改名由 `CampaignService.renameCampaign` 在同一筆交易內更新開團與訂單的 `campaignNames`，`CampaignFeature` 送 `delegate(.campaignRenamed)` 後 Root 只送 cascade 同步記憶體內的訂單。
- **開團是否已收單一律呼叫 `Campaign.evaluatingAutoClose(asOf:calendar:)`** (`CampaignLoadFeature` 載入與 `OrdersFeature.State.makeEditOptions` 建構表單選項共用)，不各寫日期比對。
    - 結單日當天仍進行中，隔天 00:00 才轉已收單。
    - `asOf`／`calendar` 吃 reducer 注入的 `date.now`／`calendar`。
    - 自動結單的更新與存檔只由 `CampaignLoadFeature` 負責；Orders 的開團來自 Root 投影，選項建構只評估、不寫回。
- **營收歸屬一律呼叫 `LedgerOrder.revenueAttributionOrders(from:)`** (總覽本月損益、分析走勢與成本結構、客戶累計消費)，不各寫 predicate。
    - 類別彙總用另一口徑 `isCountedInCategoryBreakdown`，開團彙總 (`CampaignSummary`) 只排除合併結果；這些口徑刻意並存、不可互換。
    - 被現存合併結果列為來源的訂單不計入營收；合併結果刪除後來源恢復計入。不在來源訂單上寫永久標記。
    - 合併結果被取消時，來源維持排除且該筆營收不計；這與刪除後恢復計入是刻意不同的規則。
- **客戶列的資格取自全部訂單** (成員、initials、tier、最近訂單日期)，金額與筆數取自營收歸屬子集，讓訂單全部取消的客人仍在名單且顯示零元。
- **成長率的百分比與方向同源**：`DashboardStats.ratio` 與 `InsightsStats.trendRatio` 都以本期減上期的差額除以 `abs(previous)` 計算 (上期為 0 時為 `nil`)，百分比文字與 `BLTrend(delta:)` 的方向都由這個比值的正負決定。

## Schema 與遷移

- **改 schema 前先 invoke `/swiftdata-schema-migration`**：schema 全定義在 `Core/Persistence/Database/BuyLedgerSchema.swift` (`VersionedSchema` + `BuyLedgerMigrationPlan`)，目前的 floor 與 target 以 `BuyLedgerMigrationPlan.schemas` 為準。
- **top-level `@Model` 要改形狀時，每個引用它的保留版本 (含 floor) 先各自凍結一份內嵌 shadow，不只上一版**：target 的 `models` 引用 top-level `@Model`，沒改過形狀的型別可由多個版本共用 top-level (各版本引用的是 shadow 還是 top-level 看 `BuyLedgerSchema.swift` 各版本的 `models`；`SchemaShapeGuardTests` 的字面值在兩者形狀相同時一樣，分不出來)；直接改 top-level 會破壞仍引用它的舊版指紋、導致遷移失敗。
    - 凍結後檢查在該版本 context 內執行的遷移程式 (`BuyLedgerMigrationPlan.stages` 的 closure 與 `Core/Persistence/Database/` 的遷移專用 Records)，對該型別的引用改成該版本的 shadow：只用到型別名稱的引用 (`FetchDescriptor<X>`、`X(name:)`) 改形狀後照樣編得過，形狀守門也不檢查這裡。
    - shadow 的 doc 寫明凍結原因，並註明 runtime 不讀寫 (或勿新增讀寫)，不保留已移除機制的描述。
    - shadow 不以 domain 型別建立 (V16 至 V18 的 `OrderRecord` shadow 都以原始值初始化，不接 `LedgerOrder`)：domain 型別之後增刪欄位時，凍結的 shadow 不必跟著改。
- **保留版本的形狀由 `SchemaShapeGuardTests` 以字面值鎖住** (屬性名稱、型別、optional、屬性選項、屬性預設值、`indices`、`uniquenessConstraints` 與 `entityVersionHashesByName`)：轉紅代表某個保留版本的指紋變了，改回原形狀或先凍結 shadow，不改字面值；只有新增版本時才為該版本補一組字面值。
- **遷移方式依改動類型選擇**：
    - 加欄位、加表、丟棄零列 entity、加索引 (`#Index`) → `.lightweight`。
    - 改欄位名 → `@Attribute(originalName:)` (lightweight，底層欄位名不變)。計畫內已沒有執行欄位改名的階段，下次使用先以落地 store 測試確認；V16 至 V18 的 `OrderRecord` shadow 與 top-level `OrderRecord` 的 `originalName: "verificationStatus"` 屬於凍結形狀 (`SchemaShapeGuardTests` 的字面值鎖住)，不是殘留，不可刪。
    - 改既有欄位型別 → 新型別放新名稱的新欄位，與舊欄位並存一個版本，再依下面兩條搬值並在下一版移除舊欄位：新欄位的值由既有資料列算出走「回填衍生資料」，離開並存版本時還要讀舊欄位走「移除欄位且要讀舊欄位」。費率遷移是實例 (V18 並存、V19 移除)。同名欄位不能一步改型別：同一個版本放不下新舊兩種型別，單一 `.custom` 階段只能經記憶體搬值；要保留原名時先以新名稱並存搬值、移除舊欄位，之後再以 `@Attribute(originalName:)` 改回原名。
    - 改 `@Model` 類別名 → SwiftData 沒有 entity 級 originalName，新舊 entity 要並存：新增並存版本，`models` 同時列新舊 entity (加表)；離開並存版本的階段在 `willMigrate` 以遷移專用 Records 補上新 entity 缺的列、`save()`，確認新 entity 已持有舊列的值後才刪舊列，同一階段的目標版本不再列舊 entity (丟棄已清空的舊 entity)。專案內沒有這類遷移的實例：進入並存版本的階段能否用 `.lightweight` 以落地 store 測試判定 (並存版本的發版條件見下方「搬移既有值」)，驗收項目見 `/swiftdata-schema-migration` 的「需要搬移值時」。
    - 新欄位的值要由既有資料列算出 (回填衍生資料) → `.custom`，只用 `didMigrate`：lightweight 補不了。回填計算寫成遷移專用 Records 的 private 純函式 (如 `FeeBackfillRecords`，放 `Core/Persistence/`)，輸入輸出只用原始值與持久層自有 struct、名稱與列舉原始值寫字面值，不引用會演進的 domain 型別；寫回抽成只補空的函式 (如 `FeeBackfillRecords.fillMissing(in:)`)，重跑不覆寫既有資料，補救重跑共用同一個函式。
    - 移除欄位、且遷移時要讀被移除的欄位 (如補救未完成的回填) → `.custom`，這類工作放 `willMigrate`：此時 context 仍是上一版形狀，`didMigrate` 時欄位已移除。讀寫被移除欄位的遷移專用 Records 改引用上一版凍結的 shadow (如 `FeeBackfillRecords` 引用 `BuyLedgerSchemaV18.OrderRecord`)：引用 top-level 會在 target 移除欄位後編不過，而引用的型別仍是 top-level 時，之後改它的形狀編譯器不會提醒。證據是 `SchemaMigrationTests` 的 V18 → V19 落地 store 測試。不需要讀舊欄位的單純移除沒有實測，先以落地 store 測試判定 `.lightweight` 是否足夠。
    - stage 種類拿不準時，用 `SchemaMigrationTests` 的落地 store 遷移測試判定，不憑文件推測。
    - 落地 store 測試要把舊 store 遷移到中間版本時，用只到該版本的測試專用計畫 (`BuyLedgerMigrationPlan` 的 `schemas`／`stages` 前綴，見 `SchemaMigrationTests` 的 `MigrationPlanThroughV17`)：已觀察到計畫在該版本之後還有 `.custom` 階段時，以完整計畫遷移到中間版本會丟 `loadIssueModelContainer`。store 已在要開啟的版本時，完整計畫開得起來 (`SchemaMigrationTests.schemas_V16資料庫以V16開啟_讀回陣列欄位對帳狀態與照片()`)。
- **搬移既有值 (改 `@Model` 類別名、改欄位的表示方式) 時，值全程留在資料庫，不放在記憶體**：新舊形式先在一個並存版本共存，搬值的寫入只補新形式還沒有的部分，舊形式由離開並存版本的階段移除。
    - 不把值放進可變 `static` 或其他行程級儲存，再跨 closure 或跨階段取用，也不採「讀進記憶體並刪舊列、之後再寫回」的作法：中途失敗時舊列已丟棄、記憶體隨行程消失，值無從找回；留在資料庫，重跑才能從還在的值接續。
    - 只補缺是重跑安全的前提：中斷後重跑既不丟值也不重複 (寫回函式的寫法見上方「回填衍生資料」)。「搬移未完成」怎麼判定、以什麼鍵比對新形式已有的值 (資料表沒有唯一性約束，同名重複列要先決定處置)，寫進引入該遷移的需求。
    - 並存版本的編號：在鏈尾新增時取下一個整數 (V18 即是)；只有要補插在已發布的整數版本之間時才用次版號，型別名不用底線。
    - 並存版本與移除舊形式的版本同一次發版，沒有 App 停在並存版本 (V18 與 V19 即是，沒有發行版以 V18 為 target)：補值至少在離開階段的 `willMigrate` 做一次；進入階段也回填時 (V18 在開發期間是 target，所以 V17 → V18 也回填)，離開階段的「未完成」判定只在並存版本不單獨發版時成立 (V18 → V19 以「沒有任何費用項目」判定)。
    - 並存版本要單獨發版、讓 App 停在並存版本執行的作法沒有實例：只補缺會把使用者在並存版本刪掉的值補回來，動手前先決定怎麼分辨「還沒搬」與「使用者改掉或刪掉」，以及停留期間的寫入以新舊哪一邊為準。
    - 費率遷移是現存實例：V18 同時持有舊費率欄位與費用項目，回填只補沒有費用項目的訂單與訂單來源，V18 → V19 在移除舊費率欄位前先以仍在資料庫的費率補完中斷的回填。
- **加索引不需凍結 shadow，但證據只涵蓋「單一 `String` 欄位的單欄 `#Index`、不拉新版本」** (`SchemaMigrationTests.init_同版本schema加單欄索引_直接開啟並保留資料()`)：複合索引、非 `String` 欄位、伴隨拉新版本的索引調整要另補落地 store 測試。
    - 「store 開得起來」不能證明指紋沒變：SwiftData 會為未登記的改動自動推導輕量遷移。
    - `OrderRecord` 現有的 `Date` 欄位索引超出上述證據，由 `SchemaMigrationTests` 的兩條落地 store 遷移測試守住。
- **`LedgerCustomer` (含 `CustomerTier`)、`OrderStatus`、`LedgerOrderItem` 內嵌於 `OrderRecord` 與各版 shadow，費用的持久層 struct (`PersistedFeeEntry` 於 `OrderRecord`，`PersistedFeeItemValue`、`PersistedAcceptedPaymentMethod` 於 `OrderSourceRecord`) 只出現在 V18 起的版本，這些版本都直接引用 top-level 定義，沒有另外凍結**：改內嵌 struct 的鍵或 stored property，會同時改變所有引用它的版本讀取既有資料列的方式。
    - 費用的持久層 struct 以原始字串存列舉，在 `OrderRecord` 的對映處與 domain 的 `OrderFeeEntry` 互轉，domain 型別演進不影響 schema 指紋；原始字串對不到列舉時 `toDomain()` 丟出 `fetchFailed`，不靜默略過。
    - 要刻意變更時，先在每個保留版本的 shadow 內凍結一份舊形狀並改引用它，再以落地 store 遷移測試判定：凍結副本能否保住指紋未實測，不憑推測；並 invoke `/swiftdata-schema-migration`。
    - `LedgerOrderItem` 的自訂 `Codable` 刻意不寫出 `id`，不改回合成 `Codable`：合成版會多寫 `id` 鍵，改變既有資料列的編碼形狀。
- **`CampaignStatus`、`PaymentReceiptStatus` 以 raw value 字串存進記錄**：移除或改名 raw value 後，既有資料列的字串轉不回該 enum，`toDomain()` 會丟出 `fetchFailed`，需要遷移。
- **內建幣別常數 (`CurrencyCode.twd` 等) 的代碼以字串存進訂單、幣別清單與預設幣別設定**：三者都以不會失敗的 `CurrencyCode(rawValue:)` 讀回，改代碼不會拋錯，而是讀回的幣別不再等於該常數，匯率與報價以 `.twd` 判斷基準幣別的分支會走錯，結果靜默算錯。
- **落盤 enum (`OrderStatus`、`CustomerTier`、`CampaignStatus`、`PaymentReceiptStatus`，以及以原始字串存進費用 struct 與 `FeeItemRecord` 的 `FeeCalculation`、`FeeRateBase`、`FeeRounding`、`FeeEntryOrigin`) 新增 case 只更新 `PersistedValueShapeTests` 的字面值**：`OrderStatus`、`CustomerTier` 內嵌於 `OrderRecord`，改名或移除 raw value 比照內嵌 struct 的刻意變更處理；費用列舉改名或移除 raw value 會讓既有資料列轉不回 enum，需要遷移。
- **新的內嵌值型別要在同一個 change 加進 `PersistedValueShapeTests`**：該測試鎖住內嵌 struct 的編碼鍵與 stored property 列表、落盤 enum 的 raw value 與內建幣別代碼；形狀改變時失敗訊息指回本檔。
- **移除舊版本會抬高 floor，單向不可逆**：停在低於新 floor 的 store 會失去遷移路徑 (啟動時保留原始檔案並顯示阻斷式復原畫面)。
    - 只在確定沒有 store 停在被移除版本時才可移除，這個前提由使用者確認：提議前列出被移除版本最後作為 target 的發行版與日期、保留它的維護成本；agent 不自行認定前提成立，也不預設不可行。
    - 「已在 target 就安全」是單一裝置的結論，建立在 CloudKit `.disabled` 上；啟用同步前要重新評估。
- **store 開不起來時保留檔案、退到 in-memory 並阻斷正常介面**：恢復資料要補正確的 migration stage，或經使用者確認後搬移 store 改用空白資料庫 (`PersistenceFailureFeature`)。
    - 搬移走 `PersistenceRecoveryService.quarantineStore`，由 `BuyLedgerDatabase.quarantineStore()` 依建立時給定的 `StoreLocation` 處理 (production 為 `.applicationSupport`)，不從 container 推斷：降級後 container 是 in-memory，仍要能隔離磁碟上的 store。
