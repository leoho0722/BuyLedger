自訂費用項目拆分的第二段 (共四段，見 design「Context」)。**前置**：`01-fee-prep-refactor` 已 archive 並提交為 `80d8aa1f` (2026-11-18 主對話以 `git log` 與 design「Context」列出的檔案確認)；它留給本 change 的事項已依 design「`01-fee-prep-refactor` 收尾帶入的調整」分進各任務。工作分支沿用 `features/custom-fee-items` (主對話代選)。本 change 到 `04-remove-legacy-fee-fields` 之間不出 TestFlight (見 design「Schema V18 以單一自訂階段遷移並建立初始主檔」)。各任務標「原 x.y」的是它在 `custom-fee-items` 2026-11-17 版 tasks 的編號。

平行組與分工 (依 2026-11-17 `hc ls`，實作者與審查者由主對話代選；派工前以 `hc ls` 依角色重新對應，不在時改派並記錄)：

- **角色**
  - 實作者：`claude-haiku-max-impl` (t8)、`claude-sonnet-xhigh-impl` (t16)；Codex 終端 `codex-luna-max-impl` (t9)、`codex-sol-xhigh-impl` (t1n) 可接標為「當下空出的實作者」的任務。
  - 審查者：`hc ls` 標示為 reviewer 的終端 (11/17 為 t17、t1p)，一位審正確性並逐檔逐條做 style 閘門，一位審架構；沒有時改用 `opus-xhigh-reviewer` 與 `fable-arch-reviewer` 子代理。兩者都沒有參與本 change 的實作。
- **組 A (費用型別與純函式)**：1.1 → 1.2 → 1.3 只改 `Core/Domain/` (1.1 另改 `LedgerOrder` 的重建輔助、`makeOrder` 與 `apps/ios/BuyLedgerTests/Fixtures/LedgerOrder+Fixture.swift`) 與其測試，實作 `claude-haiku-max-impl`；1.4 只新增 `Core/Persistence/Database/FeeBackfill.swift`、持久層 struct 與 `FeeBackfillTests.swift`，不依賴其他任務，由當下空出的實作者先做。
- **組 B (V18)**：2.1 改 `Core/Persistence/` (含 `BuyLedgerSchema.swift`、`PersistenceContainer.swift`、records)、`Features/Orders/Data/OrderService.swift` 與 `PersistedValueShapeTests`、`SchemaShapeGuardTests`、`SchemaMigrationTests`，排在 1.1、1.4 之後，由當下空出的實作者接手 (不要固定排在 `claude-sonnet-xhigh-impl` 的串列鏈上，避免成為全案的關鍵路徑)。
- **組 C (主檔資料與服務)**：3.1 → 3.2 → 3.3 → 3.4 改 `Features/Lookups/Domain/`、`Features/Lookups/Data/` (含新增的 `FeeItemRecords.swift`、`OrderSourceRecords.swift`)，3.4 另改 `Features/App/Presentation/Root/RootFeature.swift`、`Features/More/`、`Features/Orders/Presentation/Root/` (`OrdersRootRequest.swift`、`OrdersFeature.swift`) 與 `Features/Orders/Presentation/OrderWrites/`，實作 `claude-sonnet-xhigh-impl`；3.1 排在 2.1 與 1.3 之後。
- **組 D (主檔管理畫面)**：4.1 → 4.2 改 `Features/Lookups/Presentation/` 與 `Features/More/`，實作 `claude-haiku-max-impl`；4.1 在 3.4 之後 (同檔：`MoreFeature`)，另改 `Presentation/Components/` 的 `LookupItemList.swift`、`LookupPresentationQueue.swift` 與 `PaymentMethodManagementFeature`。4.2 另改 `Features/Lookups/Data/` 的輔助型別 (`LookupRecordDispatch`、`NameLookupRecords`、`PaymentMethodRecords`)、`Features/Lookups/Domain/` 的 `LookupManagedKind` 與 `LookupItemRename`、`LookupItemOperations` 與服務測試 (`renameItem` 收窄)，同一時間沒有其他任務改這些檔。
- **組 E (種子資料與 UI 驗收)**：5.1 改 `App/Testing/Seed/`、`BLUITestSeedDataTests` 與 `apps/ios/BuyLedgerUITests/` (主檔管理的 Page Object 與新增的 UI 測試)，在 4.2 之後，實作 `claude-sonnet-xhigh-impl`。
- **組 F (收尾)**：6.1 文件 → 6.3 審查 → 組 G → 組 H → 6.2 完整回歸。6.2 原排在 6.3 之前；2026-11-19 加入組 G 後改排到最後，兩台的 UI 回歸只在全部改動完成後跑一次。
- **組 G (ios-dev-kit 5.1.0 的 `static` 對齊，第 7 節)**：7.1 至 7.5 在 6.3 之後同時進行，各自只改任務列出的檔案；7.6 在 7.1 之後 (同檔 `OrdersMergeFlowOperations.swift`)。實作者依序接手：`claude-sonnet-xhigh-impl` 做 7.1 再做 7.6，`codex-sol-xhigh-impl` 做 7.2 再做 7.5，`claude-haiku-max-impl` 做 7.3，`codex-luna-max-impl` 做 7.4 (主對話代選)。7.7 審查、7.8 文件在六個任務之後依序進行。
- **組 H (ios-dev-kit 6.0.0 的常數與 local function，第 7 節)**：7.10 至 7.13 在 7.9 之後同時進行，各自只改任務列出的檔案。實作者：`claude-sonnet-xhigh-impl` 做 7.10，`codex-sol-xhigh-impl` 做 7.11，`codex-luna-max-impl` 做 7.12，`claude-haiku-max-impl` 做 7.13 (主對話代選)。7.15 (`claude-sonnet-xhigh-impl`)、7.16 (`fable-arch-reviewer` t1p 唯讀確認) 與 7.18 (`codex-luna-max-impl`) 在 7.9 或 7.13 之後同時進行，7.17 (`codex-sol-xhigh-impl`) 在 7.16 之後，7.19 在 7.17 之後，7.20 在 7.19 之後由同一位實作者接手；同時進行的任務改的檔不重疊。7.14 審查與文件在全部之後。
- **共同規則**
  - 實作者只改檔案，交回前只跑 `swiftc -parse`；建置、測試、snapshot 重錄與勾選 task 都由主對話執行，同一時間只跑一組測試。每次派工前後比對 `git status --short`。
  - 行為任務先寫會失敗的測試再實作 (TDD)，新寫或改到的單元測試依 `<方法>_<情境>_<預期>` 命名；UI 測試依 `.claude/rules/ios-ui-tests.md`「命名與測試結構」(類別 `<Screen>UITests`、方法 `test<Member>_<情境>_<預期>`)；都用 Given／When／Then，預期值寫字面值。
  - 依 design「中途只要求建置與單元測試全過」：中途的任務只跑建置與受影響的單元測試，UI 測試集中在 5.1 與 6.2。
  - 依 design「字串目錄與 identifier 由主對話統一寫入」：實作者在回報裡列出新的字串 key 與正體中文、英文，以及新的 identifier 名稱，由主對話寫進 `Localizable.xcstrings` 與 `BLAccessibilityID+*.swift`；移除最後一處使用時也列出，主對話 grep 確認後刪除。這類任務都要跑 `LocalizationCatalogTests` 與 `AccessibilityIdentifierScanTests`。2.1、4.2 要改的 `.claude/rules/ios-data-layer.md` 也由實作者列出改寫文字、主對話寫入。

## 1. 費用型別與純函式

- [x] 1.1 (原 2.2；前置：`01-fee-prep-refactor` 的重建輔助與合併改寫已完成，新增欄位只需改一處) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。依 design「費用項目主檔與訂單費用快照」、與「移除 codegen 後的資料形狀寫法」，讓 spec「A fee item defines how one fee is calculated」與「An order stores its fees as snapshots that later lookup changes do not alter」的資料形狀成立：在 `Core/Domain/` 各以同名檔 (`<Type>.swift`) 新增 `FeeCalculation`、`FeeRateBase`、`FeeRounding` (`unrounded`、`roundUp`、`roundHalfUp`、`roundDown`)、`FeeEntryOrigin`、`FeeItemInfo`、`FeeItemValue`、`AcceptedPaymentMethod`、`OrderSourceInfo`、`OrderFeeEntry`，寫法比照同目錄既有的手寫型別 (例如 `LedgerOrder`、`OrderStatus`) 與 ios-dev-kit 的 domain Model 樣板；`LedgerOrder` 新增 `var feeEntries: [OrderFeeEntry] = []` (合成的 memberwise init 因此帶預設值，既有建構點不用改；`04-remove-legacy-fee-fields` 改回沒有預設值的 `let`)，舊欄位保留；重建輔助、`makeOrder` 與合併都傳遞 `feeEntries`，其中 `OrderDraft.makeOrder` 的既有訂單分支改成 `existingOrder.rebuilt(...)` (design「`01-fee-prep-refactor` 收尾帶入的調整」)；`LedgerOrder.fixture` 新增直通的 `feeEntries: [OrderFeeEntry] = []` 參數 (舊費率參數的轉換留給 `03-order-quote-fee-entries`)。先寫測試證明改名、改狀態、套用付款方式旗標、以草稿更新既有訂單 (`OrderDraft.makeOrder` 的既有訂單分支) 都保留 `feeEntries`。驗證：實作者交回前 `swiftc -parse`；主對話 iOS 與 iPadOS 各 build 一次成功；該測試與完整單元測試 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-haiku-max-impl` (t8)，分兩階段。9 個型別的 enum 為 `String` raw value (等於 case 名稱)；`rateBase` 不是 Optional，固定金額時不使用 (主對話代定)；`OrderFeeEntry` 為 `Codable, Equatable, Sendable` (`LedgerOrder` 是 `Codable`)，其餘 struct 為 `Equatable, Sendable`。`OrderMerge.merged` 已走 `primary.rebuilt(...)`，沒有改；新訂單分支的 `feeEntries` 維持預設 `[]` (草稿的費用清單在 `03-order-quote-fee-entries`)。測試：`LedgerOrderRebuildTests.makeOrder` 預設帶兩筆費用，既有 9 個重建案例都驗到 `feeEntries`；新增 `OrderDraftTests.resolveWriteResult_編輯既有訂單並改備註_保留原訂單的費用快照()`。實作前 (`rebuilt` 與 `makeOrder` 未改) 這 10 條因 `feeEntries` 為 `[]` 失敗，實作後通過。完整單元測試 (iPhone 17，iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 2165 條：2162 通過、0 失敗、3 條既有預期失敗；iPad Air 11-inch (M4) (`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`) 建置成功。
- [x] 1.2 [after: 1.1] (原 2.3；真依賴：需要 1.1 新增的型別) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。依 design「費用金額計算集中在 Core/Domain」與「尾數處理逐項設定」，讓 spec「A fee entry's amount follows its calculation, base and rounding」成立：在 `Core/Domain/` 新增國外刷卡支付金額與單筆費用金額的純函式 (`Decimal` 運算)。先寫 `OrderFeeEntryAmountTests`，涵蓋規格「fee entry amounts」範例表與兩種算法 × 兩種基準 × 四種尾數處理。驗證：實作者交回前 `swiftc -parse`；主對話跑該類別 0 失敗，且實作前同一批測試是失敗的。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-haiku-max-impl` (t8)，分兩階段。介面 (主對話代定)：`FeeBaseAmounts` (`foreignCardPayment`、`chargedAmount`，另有 `static func foreignCardPayment(itemCost:foreignDomesticShipping:)`)、`OrderFeeEntry.amount(on:)`、`FeeRounding.rounded(_:)`；`Decimal+Extensions.swift` 補 `roundedHalfUpToInteger()`、`roundedDownToInteger()`，`roundedUpToInteger()` 不變。`OrderFeeEntryAmountTests` 5 個測試 (範例表 6 列、16 個組合、國外刷卡支付金額、.5 邊界、整數不變)，實作前 (三個函式回傳 0) 全部失敗，實作後通過。完整單元測試與 2.1 同一輪。
- [x] 1.3 [after: 1.2] (原 2.4；同一實作者依序；並需要 1.1 的型別) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。依 design「帶入與切換規則」與「費用的歸屬：刷卡費是採購成本，平台費跟訂單來源，金流費跟組合」，以純函式實作 `03-order-quote-fee-entries` 的 spec「Fees are brought in from the order source, the payment method combination, and new-order items」與「Changing the order source keeps a payment method the new source accepts」所需的規則 (規則全文見本 change design「帶入與切換規則」)，並讓本 change 的 spec「Renaming or deleting lookup items propagates to configurations and orders」的合成規則有純函式可用：在 `Core/Domain/` 新增帶入規則、名稱比較函式 (依 design「費用項目依名稱排序」，以 `localizedStandardCompare` 為準，供主檔清單、成本圖表、分析頁共用)，以及兩個合成用的純函式：「由兩筆已算出的金額組成不處理尾數的固定金額」(3.2 與 `03-order-quote-fee-entries` 的合併訂單共用)，和以它為基礎的「同一張訂單兩筆同名費用合成一筆」(設定相同且不處理尾數時相加數值，否則改成固定金額合計，沿用原本那一筆的來源與位置；只給 3.2 的改名用，合併訂單的分支條件與基準不同)。帶入規則輸入目前的費用清單、費用項目、訂單來源設定、訂單來源與付款方式，回傳新的費用清單與付款方式是否保留；涵蓋新訂單自動帶入、選來源、選付款方式、同名取代並改用帶入來源、主檔已刪除的項目略過、換來源時保留或清空付款方式。先寫 `OrderFeeEntryResolverTests`、`FeeNameOrderingTests` (中文名稱的字面值預期順序) 與 `OrderFeeEntryCombinationTests` (含規格「combined entries」三列)，含規格「order source switches」範例表與「brought-in fee replaces a same-name entry」情境。驗證：實作者交回前 `swiftc -parse`；主對話跑這三個類別 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-haiku-max-impl` (t8)，分兩階段。介面 (主對話代定)：`LookupNameOrdering.areInIncreasingOrder(_:_:)`、`OrderFeeEntryResolver` (`newOrderEntries`、`selectingOrderSource`、`selectingPaymentMethod`，結果型別 `OrderFeeEntryResolution`，清空付款方式時為空字串)、`OrderFeeEntryCombination` (`fixedAmount(keeping:keptAmount:mergedAmount:)`、`combined(_:with:on:)`、`renaming(_:from:to:on:)`)。名稱排序給所有主檔用，型別與測試命名為 `LookupNameOrdering`／`LookupNameOrderingTests`，不用 task 原文的 `FeeNameOrderingTests` (主對話代定)。`localizedStandardCompare` 依目前語系比較：實作者問是否改走依賴注入，主對話代定不改 (design「費用項目依名稱排序」定案以它為準、與現行主檔清單一致，單元測試計畫鎖 zh-Hant)，doc 加 Note。測試 16 個 (含 03 的三個情境標記)：實作前 15 個失敗，「找不到舊名稱，原樣回傳」在空殼下通過，是防誤報案例 (主對話接受)；實作後全過。完整單元測試 (iPhone 17，iOS 26.5) 2210 條：2206 通過、0 失敗、1 條停用、3 條既有預期失敗。
- [x] 1.4 (原 2.5) 負責：當下空出的實作者，主對話建置與測試。依 design「Schema V18 以單一自訂階段遷移並建立初始主檔」與「持久層以自有的 Codable 型別存費用快照與訂單來源設定」，讓 spec「Fee rates migrate into fee entries and seeded lookups」的回填規則以純函式成立，不動 schema：在 `Core/Persistence/` 宣告持久層自有的 Codable struct (列舉存原始字串)，回填純函式放在 `apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfill.swift`；輸入是原始值的訂單列 (id、日期、訂單來源、付款方式、三個費率，欄位沿用 V17 的名稱 `cardFeeRate`、`platformFeeRate`、`paymentFeeRate`) 與主檔名稱列，輸出是費用項目、要重建的主檔記錄、訂單來源設定與每張訂單的費用清單，名稱與列舉原始值用字面值，不引用 domain 型別。先寫 `apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillTests.swift`，重現規格「migrated values」範例表、「Names used only by orders get records」、零費率不建立、空字串不建組合、同日期以 id 決定、沒有訂單時的預設值。驗證：實作者交回前 `swiftc -parse`；主對話跑 `FeeBackfillTests` 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-sonnet-xhigh-impl` (t16，主對話代選)，分兩階段。持久層 struct 為 `PersistedFeeEntry`、`PersistedFeeItemValue`、`PersistedAcceptedPaymentMethod` (`Core/Persistence/Records/`)；純函式為 `FeeBackfill.backfill(orders:existingOrderSourceNames:existingPaymentMethodNames:) -> FeeBackfill.Output` (名稱由實作者取，主對話採用)。輸出的名稱清單、訂單來源設定與接受的付款方式以 `String` 的 `<` 排序，訂單費用依刷卡、平台、金流 (主對話代定)。`FeeBackfillTests` 16 個測試 (17 筆案例)：實作前 (回傳空結果) 15 個失敗，唯一通過的「名稱皆已在主檔，沒有缺少的名稱」是防誤報案例；實作後全過。完整單元測試同 1.1 那一輪。範例表的 `spectra-scenario` 標記行 105 字元，因標記格式固定而接受。

## 2. V18 遷移

- [x] 2.1 [after: 1.1, 1.4] (原 2.6；真依賴：record 對映要用 1.1 的型別，階段要呼叫 1.4 的純函式；V15、V16 的 shadow 已由 `01-fee-prep-refactor` 凍結) 負責：當下空出的實作者，主對話建置與測試。依 design「Schema V18 以單一自訂階段遷移並建立初始主檔」與「訂單來源設定存在訂單來源記錄上」，讓 spec「Fee rates migrate into fee entries and seeded lookups」、「Data preservation across retained migrations」的「以新形式承接被取代的欄位」與 `01-fee-prep-refactor` 的「Retained schema version shapes are locked by a test」在 V18 成立：
  - 先 invoke `/swiftdata-schema-migration`；依凍結矩陣把 V17 的 `OrderRecord`、`OrderSourceRecord`、`PaymentMethodRecord` 凍結為 shadow。守門裡 V15 至 V17 的字面值不得修改，凍結漏抄 (例如 `#Index`) 時守門會轉紅；V18 成為 target 後，由主對話印出 V18 的字面值補進守門。
  - 新增 `FeeItemRecord`；`OrderSourceRecord` 新增設定陣列；`OrderRecord` 新增 `feeEntries` (元素為 1.4 的 struct，在 record 對映處與 domain 型別互轉，舊欄位暫時保留)。
  - 新增 V18 為 target 與只有 `didMigrate` 的 `.custom` 階段：讀 V18 的列、呼叫 1.4 的純函式、寫回。寫回抽成一個只補空的函式 (只寫入沒有費用清單的訂單、沒有設定的訂單來源，主檔記錄只補缺的)，`04-remove-legacy-fee-fields` 的補救重跑也用它；`PersistenceContainer` 指向的 schema 改到 V18。
  - 「需回填衍生資料時用 `.custom`」的規則文字，以及把 1.4 的持久層 struct 與 `FeeCalculation`、`FeeRateBase`、`FeeRounding`、`FeeEntryOrigin` 補進「Schema 與遷移」內嵌型別與落盤 enum 清單的改寫文字，列在回報裡，由主對話寫入 `.claude/rules/ios-data-layer.md`。
  - `OrderService.propertiesToFetch` 加上 `feeEntries`，並新增守門測試確認 `OrderRecord` 除 `photos` 外的 stored property 都在清單內。
  - 依 `.claude/rules/ios-data-layer.md`「新的內嵌值型別要在同一個 change 加進 `PersistedValueShapeTests`」，在該測試加入 1.4 的每個持久層 struct：編碼輸出的鍵、依宣告順序列出的 stored property 標籤與型別，以及以字面值 payload 解碼的結果；`FeeCalculation`、`FeeRateBase`、`FeeRounding`、`FeeEntryOrigin` 的 raw value 以字面值集合比對 (這些字串存進 `FeeItemRecord` 與持久層 struct)。
  - 依 design「`01-fee-prep-refactor` 收尾帶入的調整」的守門與遷移測試：`SchemaShapeGuardTests` 加上屬性預設值的比對 (`Schema.Attribute.defaultValue`，實作前以 Apple 文件確認能讀出；V15 至 V17 的既有字面值不改，只補預設值)；印出字面值的擷取程式留在測試檔並預設停用，主對話用它補 V18；`SchemaMigrationTests` 三處逐欄建構 shadow 的程式收成一個 helper。

  `SchemaMigrationTests` 新增 V17 落地 store 案例，重現規格「migrated values」、「Names used only by orders get records」與「The old fields are kept at V18」，以及全新 store 主檔為空的案例，另補一個帶主檔資料列 (訂單來源、付款方式) 的 V15 → target 遷移案例，確認主檔記錄與欄位值保留。驗證：實作者交回前 `swiftc -parse`；`SchemaShapeGuardTests.swift` 的 V15 至 V17 字面值除了新增的預設值以外沒有 diff；主對話跑 `SchemaMigrationTests`、歷史形狀守門、`propertiesToFetch` 守門、`PersistedValueShapeTests` 與 `OrderService*Tests` 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-sonnet-xhigh-impl` (t16，主對話代選)，分兩階段。V17 的 `OrderRecord`、`OrderSourceRecord`、`PaymentMethodRecord` 凍結為 shadow (`OrderRecord` 帶 V17 才有的 `#Index([\.id], [\.date])`)；V18 全部引用 top-level，新增 `FeeItemRecord` (`name` 索引，不遵循 `NameLookupRecordProtocol`：無法只用名稱建立)；寫回放 `FeeBackfillMigration.fillMissing(in:)` (主對話代定)。`OrderRecord` 的三處對映都帶 `feeEntries`，原始字串轉不回 enum 時丟 `RecordDecodingError`。`SchemaShapeGuardTests` 加屬性預設值比對 (以 Apple 文件確認 `Schema.Attribute.defaultValue`；V15 至 V17 的既有字面值不改，預設值放新增的 `defaults` 欄位)，擷取程式以 `@Test(.disabled(...))` 保留；主對話暫時啟用它印出 V18 字面值補進守門後還原 (雜湊一致)，並把它的換行判斷由 `+ 1` 改 `+ 2` (`|\` 是兩個字元，原本會印出 101 字元的行)。實作者另新增 `OrderServiceFeeEntriesTests` (讀回與更新落盤) 與 `OrderServiceDecodingTests` 的失敗路徑案例；主對話補上兩檔漏的 `import Foundation`。階段 A：三條回填案例如預期失敗；另有三條既有的中間版本遷移測試因以完整計畫開在 V16／V17 而開不起來 (`loadIssueModelContainer`)，主對話代定改用 `SchemaMigrationTests` 內只到目標版本的測試專用計畫，斷言不改，規則寫進 `.claude/rules/ios-data-layer.md`。階段 B 後全過。變異驗證 (主對話，一次套上五處再逐一還原)：`propertiesToFetch` 拿掉 `\.feeEntries`、`apply(_:)` 不寫 `feeEntries`、V17 shadow 的 `notes` 預設值改成 `"x"`、`PersistedFeeEntry` 的 `calculation` 編碼鍵改名、`origin` 對不到時改為預設 `.other`，分別讓 `OrderServicePropertiesToFetchTests`、`OrderServiceFeeEntriesTests.saveOrder_…`、`SchemaShapeGuardTests` 的 V17 案例 (指紋相同、只有預設值不同)、`PersistedValueShapeTests` 的費用快照編解碼、`OrderServiceDecodingTests` 轉紅；還原後與實作者交回的內容一致 (`OrderService.swift` 只差 `\.feeEntries` 一行)。規則文字依實作者回報精簡後由主對話寫入 `.claude/rules/ios-data-layer.md`。`CampaignFeatureTestSupport` 仍以 V17 建暫存 store (只用 `CampaignRecord`)，主對話代定不改。完整單元測試 (iPhone 17，iOS 26.5) 2194 條：2190 通過、0 失敗、1 條停用 (擷取程式)、3 條既有預期失敗；iPad Air 11-inch (M4) 建置成功。

## 3. 主檔資料與服務

- [x] 3.1 [after: 2.1, 1.3] (原 3.1；真依賴：服務讀寫 2.1 的 record，並用 1.3 的名稱比較函式；接在 `01-fee-prep-refactor` 拆好的服務與管理 Feature 上) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「訂單來源設定存在訂單來源記錄上」與「主檔異動後以交易結果更新記憶體內的訂單與目錄」，讓 spec「Order sources carry fees and accepted payment methods」、「Fee items have their own management screen」、「Lookup data has a single source shared by every consumer」與「A feature-owned service is used only by its feature」(費用項目也經同一個 `LookupService`) 的資料層成立：
  - `LookupCatalog` 新增依名稱排序的 `feeItems` (用 1.3 的名稱比較函式) 與 `orderSourceInfos`，`orderSources` 改由 `orderSourceInfos` 衍生名稱；`LookupCatalog` 與 `LookupService` 既有的排序 closure 一併改用 1.3 的名稱比較函式。`LookupCatalogKind` 補上費用項目 case 與它的文字 (新字串列在回報裡，由主對話寫入)，`LookupRecordDispatch.readItems` 跟著補 case，讀取與寫入後的完整目錄才對種類窮舉；沒有 production 呼叫端的 `entrySubtitle` 一併決定刪除或接上入口，寫進紀錄；`MoreFeature.Entry` 的費用項目入口留到 4.1。
  - 讀寫依 design「`01-fee-prep-refactor` 收尾帶入的調整」放在 `Features/Lookups/Data/` 的新輔助型別：費用項目在 `FeeItemRecords`，訂單來源設定在 `OrderSourceRecords`，由 `LookupService` 的 `liveValue` 呼叫。
  - `LookupService` 新增費用項目的讀取、新增、刪除，以及選擇器新增付款方式用的單一寫入：一筆交易內新增付款方式主檔 (名稱已存在時不改旗標)、加入訂單來源的接受清單，訂單來源記錄已刪除時一併重建。編輯以 `updateFeeItem(originalName:edited:onCollision:)` 與 `updateOrderSource(originalName:edited:onCollision:)` 各一個操作整筆寫入名稱與設定，這裡先完成名稱不變的情況，改名與撞名的分支由 3.2、3.3 補上；名稱是否改變以 `LookupItemRename(oldName:newName:).normalizedNewName` 判斷，不另寫一份修剪。每一筆寫入沿用 `01-fee-prep-refactor` 的做法回傳完整目錄。
  - 被引用時改算法、設定重複、撞名這類業務拒絕以回傳的結果列舉表示，不用 `PersistenceError`。「被引用時不能改算法」與「訂單來源設定的不變式」寫成 `Features/Lookups/Domain/` 的純函式 (見 design「被訂單來源引用的費用項目不能改算法」)，服務呼叫它們，4.1、4.2 的表單也呼叫同一組。
  - 費用項目被訂單來源設定引用時拒絕修改算法，並回傳引用它的訂單來源。
  - 訂單來源設定的寫入拒絕同一個費用項目同時出現在自身費用與任何一個組合，以及同一個清單內重複；不同組合各有同一個費用項目可以寫入。

  先寫 `LookupServiceFeeItemsTests`、`LookupServiceOrderSourceConfigurationTests` (含規格「Each accepted payment method carries its own value of the same fee item」與「A fee item on both the order source and a payment method is refused」) 與 `LookupCatalogTests` 的新案例。驗證：實作者交回前 `swiftc -parse`；主對話跑這三個類別與既有 `LookupService*Tests` 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-sonnet-xhigh-impl` (t16)，分三段 (主對話代定：A0 行為不變的目錄形狀調整、A 測試與空殼、B 實作)。A0：`LookupCatalog.orderSources` 改成由 stored `orderSourceInfos` 衍生的 get-only computed (不提供會丟掉設定的 setter)，測試 17 個檔 47 處寫入點改用新增的 `OrderSourceInfo.fixture(name:)`，主檔排序改用 `LookupNameOrdering`；完整單元測試全綠。A：新增 `feeItems`、`LookupCatalogKind.feeItem` (7 組字串由主對話寫入 `Localizable.xcstrings`；`entrySubtitle` 沒有呼叫端，刪除，4 個 `orders.lookup.message.manage*` key 隨之由主對話刪除)、結果／拒絕／違規／碰撞型別 (`FeeItemWriteOutcome`、`FeeItemRejection`、`FeeItemViolation`、`FeeItemCollisionPolicy`、`OrderSourceWriteOutcome`、`OrderSourceRejection`、`OrderSourceConfigurationViolation`、`OrderSourceCollisionPolicy`)、規則 `FeeItemRules`、`OrderSourceConfigurationRules` 與輔助型別 `FeeItemRecords`、`OrderSourceRecords`；名稱改變時暫時回傳 `renameUnavailable` (主對話代定，3.2／3.3 移除)。實作前新服務測試 20 條與規則測試失敗，既有目錄測試與防誤報案例通過；主對話替 `LookupCatalogTests` 補漏的 `import Foundation`。B：選擇器新增付款方式另寫 `PaymentMethodRecords.addPaymentMethodKeepingExisting` (既有 `addPaymentMethod` 會覆寫旗標)；儲存失敗的測試依規則改用 `ResidueProbeModels.makeDiskFixture` (schema 加三個 record)。實作者改了一處規則測試的輸入 (合法案例的比例誤寫成 2，改為 0.02／0.01，預期值不變)。完整單元測試 2242 條有 2 條失敗：兩個「依名稱排序」的預期把 `IG` 排在 `蝦皮` 前，但 zh-Hant 的排序規則把漢字排在拉丁字母前 (現行主檔清單同樣如此)，是預期值寫錯，主對話改為 `["蝦皮", "IG"]` 並加註解後重跑這兩個類別 18 條通過。主對話代定：原記錄已被並行刪除時以原名稱重建 (比照付款方式的 upsert)；訂單來源新名稱為空白時服務視為沒改名，空白名稱由 4.2 的表單擋。待辦：`BLUITestLookupOverrides` 的新寫入 closure 在 5.1 視 UI 測試需要補；`.claude/rules/ios-data-layer.md` 的「四種主檔」改寫併入 6.1。
- [x] 3.2 [after: 3.1] (原 3.2；同檔：`FeeItemRecords`；真依賴：需要 1.3 的合成純函式，已排在 3.1 之前) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「主檔改名與刪除的連動」、「帶設定的主檔改名就地更新，撞名時詢問是否合併」與「主檔變更不回溯既有訂單」，讓下列 spec 的費用項目部分在服務層成立：「Renaming or deleting lookup items propagates to configurations and orders」、「Renaming an order source or fee item onto an existing name asks before merging」、「An order stores its fees as snapshots that later lookup changes do not alter」。內容包括：
  - `updateFeeItem` 的改名分支：就地改名，以 `onCollision` 參數明示撞名時拒絕或合併；合併時「被改名那筆的設定」取表單送出的值。
  - 合併：先照一般編輯檢查「被改名那筆被引用時，送出的算法必須等於它已存的算法」，再以「送出的算法」與「既有名稱那筆已存的算法」比較，任一邊被引用且不同就拒絕並回傳引用的訂單來源 (兩步判斷寫成 `Features/Lookups/Domain/` 的純函式，4.1 的預檢共用)；其他情況依參數保留既有名稱或被改名那筆的設定，訂單來源設定的引用改成既有名稱：同一個清單並存時保留既有名稱的數值；同一個訂單來源內一邊在自身費用、另一邊在組合時，保留既有名稱那邊的位置與數值。
  - 任何改名讓訂單出現同名費用時，呼叫 1.3 的「同一張訂單同名費用合成」純函式。
  - 刪除時從所有訂單來源設定移除，訂單保留。
  - 改名與合併的交易回傳改寫後的訂單與完整目錄；刪除只回傳目錄。

  先寫 `LookupServiceFeeItemCascadeTests`，涵蓋規格的費用項目情境、「Merging fee items with different calculations is refused while referenced」、「A rename that is not a merge still combines same-name entries」、「Merging fee items keeps the existing name's placement within an order source」與「A merge that would change a referenced calculation through the editor is refused」，另含「既有名稱那筆被引用、被改名那筆沒被引用，送出時改了算法並改用新設定」與「被改名那筆被引用、送出時把算法改成與既有名稱那筆相同並保留既有設定」兩個拒絕案例。驗證：實作者交回前 `swiftc -parse`；主對話跑該類別與 `LookupServiceRenamesTests` 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-sonnet-xhigh-impl` (t16)，分兩階段。主對話代定：`FeeItemWriteOutcome.written` 改帶 `FeeItemWriteResult` (`catalog`、`affectedOrders`，比照 `PaymentMethodEditResult`)、移除 `FeeItemRejection.renameUnavailable`、`LedgerOrder.feeBaseAmounts` 放 `Core/Domain` (03 的訂單公式共用)。純函式為 `FeeItemRules.mergeBlockers(renamed:edited:existing:in:)` 與 `FeeItemReferences` (`renaming`、`removing`)。實作者代定 (主對話採用)：原記錄已被並行刪除時照樣走完連動並以送出的設定新建或合併；合併後被改名那筆的引用一律改成既有名稱；第一步擋下時只列第一步的引用者；改寫訂單時先以 `propertiesToFetch = [\.feeEntries]` 篩選，再對符合的訂單 `toDomain` (延遲載入其餘欄位)。主對話修正 `LedgerOrderFeeBaseAmountsTests` 一處 fixture 引數順序 (編譯錯誤)，並對 `feeBaseAmounts` 做變異驗證 (改基準後兩條測試轉紅，還原後雜湊一致)。實作前 `LookupServiceFeeItemCascadeTests` 14 條中 12 條失敗；兩條通過的是儲存失敗 (空殼的改名同樣在交易內被丟棄) 與「被改名那筆被引用且送出算法改成與既有相同」(第一步檢查已擋下)，主對話接受。實作後完整單元測試 2271 條中 1 條崩潰：`SchemaMigrationTests.stages_V15資料庫升至V16_保留對帳狀態與主檔()` 的 `Crash: BuyLedger`，崩潰執行緒是主執行緒計時器觸發的 SwiftData 存檔從 `KeyedEncodingContainer.encodeNil` 丟出 Objective-C 例外 (測試計畫仍為不平行)；單獨重跑 `SchemaMigrationTests` 14 條通過、再跑完整套件 2271 條 (2267 通過、0 失敗、1 條停用、3 條既有預期失敗) 且沒有新的崩潰報告，判定為偶發，留給 6.3 審查留意。
- [x] 3.3 [after: 3.2] (原 3.3；同檔：`OrderSourceRecords`、`PaymentMethodRecords`、`LookupCatalog.swift`) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「名稱作為主檔之間的關聯鍵」 (連動集中在 `Features/Lookups/Data/` 依種類的輔助型別)，讓同兩條 spec 的訂單來源與付款方式部分在服務層成立：
  - `updateOrderSource` 的改名分支：就地改名 (合併時被改名那筆的設定取表單送出的值)；撞名合併取聯集、衝突以既有名稱為準：兩邊都接受的付款方式，底下費用逐筆聯集；跨位置衝突保留既有名稱那邊的位置與數值。訂單上只替換名稱，沿用現行以 `LookupKind` 為鍵的改名 delegate，不回傳訂單。
  - 付款方式的改名連動掛在付款方式編輯 (`applyPaymentMethodEdit`) 上：同步所有訂單來源的接受清單，出現兩筆同名時保留既有名稱的費用；照舊回傳回溯重算的訂單。
  - 刪除付款方式時從所有接受清單移除：清理只放在 `removeItem(.paymentMethod)` 的路徑，不放進 `applyPaymentMethodEdit` 改名時也會呼叫的共用 `removePaymentMethod`，否則改名時接受清單與費用會在同步之前被刪掉。刪除訂單來源時一併刪除設定。
  - 每筆寫入沿用 `01-fee-prep-refactor` 的做法回傳完整目錄。

  先寫 `LookupServiceOrderSourceCascadeTests`，涵蓋規格「Merging order sources takes the union」、「A payment method accepted by both sources gains the fees it lacks」、跨位置衝突、付款方式編輯改名 (接受清單與費用跟著改名、沒有被刪掉) 與刪除。驗證：實作者交回前 `swiftc -parse`；主對話跑該類別、`LookupServicePaymentMethod*Tests` 與 `LookupServiceRenamesTests` 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-sonnet-xhigh-impl` (t16)，分兩階段。純函式為 `OrderSourceMerging.merged` 與 `PaymentMethodReferences` (`renaming`、`removing`)；`OrderSourceRecords.updateOrderSource` 完成撞名拒絕、合併 (合併結果也再檢查不變式)、就地改名與訂單引用改名 (`NameLookupRecords` 抽出 `renameOrderSourceReferences`，不走刪舊插新)；付款方式編輯改名時同步接受清單，接受清單的刪除清理只放在 `LookupRecordDispatch.removeItem(.paymentMethod)`；移除 `OrderSourceRejection.renameUnavailable`。實作者問 `renameItem(.paymentMethod)` 是否也同步接受清單，主對話代定不同步 (production 沒有呼叫端，4.2 刪除該分支)。實作前 `LookupServiceOrderSourceCascadeTests` 11 條中 9 條、兩個純函式測試共 9 條失敗；通過的是儲存失敗 (空殼的改名同樣在交易內丟棄)、刪除訂單來源 (既有行為) 與「原樣回傳」防誤報案例；主對話對「刪除訂單來源」做變異驗證 (不刪記錄時轉紅，還原後雜湊一致)。驗收的類別都通過。完整單元測試 2294 條中 1 條崩潰，與 3.2 紀錄同一條 (`SchemaMigrationTests.stages_V15資料庫升至V16_保留對帳狀態與主檔()`)，例外為 `NSUnknownKeyException: the entity OrderRecord is not key value coding-compliant for the key "verificationStatus"`，記為「«unknown» 測試」的警告 (不在測試自己的流程內)；近 3 輪完整套件崩潰 2 次，已不視為單純偶發，交 `opus-xhigh-reviewer` (t17) 唯讀調查根因，6.2 完整回歸前必須解決。
- [x] 3.4 [after: 3.3] (原 3.4；真依賴：需要 3.2、3.3 回傳的改寫結果) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「主檔異動後以交易結果更新記憶體內的訂單與目錄」，讓 spec「Lookup data has a single source shared by every consumer」與「Renaming or deleting lookup items propagates to configurations and orders」在記憶體成立：
  - 費用項目改名與合併完成後要交出交易回傳的訂單：這裡先加 `MoreFeature.Delegate` 的 case 與 `RootFeature` 的處理，`RootFeature` 原樣替換 `OrdersFeature` 的訂單，不重做合成規則。沿用現行付款方式回溯的替換請求 (`OrdersRootRequest.paymentMethodFlagsApply` → `OrderWritesFeature.paymentMethodFlagsApplyRequested` → `OrdersCascadeOperations.applyPaymentMethodFlags`)，三者改成不指涉付款方式的名稱 (例如 `storedOrdersApply`)，Root 從兩處送出；費用項目管理 Feature 到 4.1 才建立，它的 delegate 與 `MoreFeature` 的轉送在 4.1 補上。付款方式編輯沿用現行的回傳訂單路徑；訂單來源的改名與合併沿用現行的名稱 delegate；刪除不改寫記憶體內的訂單。
  - 管理端一律整份採用回傳的完整目錄。

  先寫 `RootFeature` (以 `.more(.delegate(…))` 送入) 與 `OrdersCascadeOperations` 的新案例，以及 `ProjectionWriteBoundary*Tests` 的涵蓋；含「刪除訂單來源接受的付款方式後，不重啟即從記憶體目錄中該訂單來源的接受清單消失」(選擇器的端到端案例在 `03-order-quote-fee-entries` 的訂單編輯)。驗證：實作者交回前 `swiftc -parse`；主對話跑這些類別與 `RootFeature*Tests` 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-sonnet-xhigh-impl` (t16)，分兩階段。改名 (主對話代定)：`OrdersRootRequest.paymentMethodFlagsApply` → `storedOrdersApply`、`OrderWritesFeature.Action.paymentMethodFlagsApplyRequested` → `storedOrdersApplyRequested`、`OrdersCascadeOperations.applyPaymentMethodFlags` → `applyStoredOrders`，既有測試跟著改名；新增 `MoreFeature.Delegate.feeItemOrdersRewritten([LedgerOrder])`，Root 收到後送同一個 `storedOrdersApply` (付款方式編輯與費用項目改名合併共用)。新測試：`RootFeatureFeeItemOrdersTests` 2 條 (實作前失敗、實作後通過)、`OrdersCascadeOperationsStoredOrdersTests` 3 條與 `PaymentMethodManagementFeatureTests` 的「確認刪除後採用回傳目錄中已移除的接受清單」(既有行為，一寫就通過；主對話變異驗證：`applyStoredOrders` 不替換、刪除後只採用付款方式清單，3 條轉紅，還原後雜湊一致)。`ProjectionWriteBoundary*Tests` 不需更新字面值。文件：`apps/ios/CLAUDE.md` 的 `rootRequest` 列舉與 `.claude/rules/ios-data-layer.md`「付款方式編輯是一次原子操作」的資料流改成新名稱 (主對話寫入)；費用項目的送出點在 4.1 建立管理 Feature 後補進同一節。完整單元測試 (iPhone 17，iOS 26.5) 2300 條：2296 通過、0 失敗、1 條停用、3 條既有預期失敗。

## 4. 主檔管理畫面

- [x] 4.1 [after: 3.4] (原 4.1；真依賴：畫面呼叫 3.1 至 3.3 的服務；同檔：`MoreFeature`) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。依 design「帶設定的主檔各自擁有管理 Feature」，讓 spec「Fee items have their own management screen」與「Renaming an order source or fee item onto an existing name asks before merging」的費用項目部分成立：
  - 先做行為不變的共用調整 (design「`01-fee-prep-refactor` 收尾帶入的調整」)：`LookupItemList` 的 `if kind == .paymentMethod` 改成由呼叫端傳入列的動作種類 (互斥模式用 enum)，三個既有管理畫面的顯示不變；合併確認框要在表單關閉後呈現時，把付款方式管理的 `pendingAlert` 收進 `LookupPresentationQueue` (泛型暫存待呈現的目的地)，通知改成可以帶資料以列出引用的訂單來源；確認框改由表單自己呈現時不改佇列，選擇與理由寫進紀錄，並把 `.claude/rules/ios-navigation.md` 的改寫文字列在回報裡。既有的 `PaymentMethodManagementFeature*Tests`、`LookupManagementFeature*Tests`、`OrderSourceManagementFeature*Tests` 與 `SnapshotLookupsTests`、`SnapshotPaymentMethodManagementTests` 不改預期值即通過。
  - 新增費用項目管理 Feature 與 `MoreFeature` 入口 (`Entry`、`Path` 的 case)：清單、空狀態、新增、編輯、刪除；改名與合併後的 delegate 經 `MoreFeature` 轉送到 3.4 加好的處理，補端到端案例。
  - 編輯表單欄位：名稱、算法、只在比例時顯示的基準、尾數處理、預設值、新訂單自動帶入。
  - 表單驗證：空名稱、比例超出 0 至 100%、負的固定金額、新增時與既有名稱重複；被訂單來源引用時不能改算法，並顯示引用它的訂單來源。
  - 改名撞名時：以單一確認框說明名稱已存在，提供「合併並保留既有設定」、「合併並改用新設定」、「取消」三個動作 (不連續呈現兩個確認框，見 `ios-navigation.md` 的連續 alert 陷阱)；合併前以主檔目錄呼叫 3.1、3.2 的純函式，預檢「被引用時不能改算法」與「費用項目合併」的兩步判斷，被拒時留在表單顯示原因與引用的訂單來源，不出確認框；確認後才由服務回傳的拒絕，走與 `destination` 分開的通知狀態。
  - 新字串與 identifier 列在回報裡，由主對話寫入。

  先寫 `FeeItemManagementFeatureTests` 與 `FeeItemEditFormFeatureTests` (TestStore)。驗證：實作者交回前 `swiftc -parse`；主對話跑這兩個類別、`RootFeature*Tests`、`AccessibilityIdentifierScanTests`、`LocalizationCatalogTests` 0 失敗。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-haiku-max-impl` (t8)，分三段 (A0 行為不變的共用調整、A 測試與空殼、B 實作)。主對話代定：合併確認框由表單 (`FeeItemEditFormFeature`) 自己呈現，所以不把 `pendingAlert` 收進佇列；通知改成可帶資料的 `LookupNotice` (由 `LookupWriteFailure` 改名，新增 `feeItemUpdate` 與 `feeItemRejected`)；`LookupItemList` 改吃呼叫端傳入的列動作 (`RowAction`)、頁尾與列內容。A0 完成後完整單元測試全綠 (2300 條，snapshot 不變)。實作者代定、主對話採用：「更多」入口放在付款方式之後、對帳狀態之前，配色 `.blPink`；非改名的修改失敗用新文案 `feeItemUpdatedTry`。主對話寫入 27 個字串 (英文標籤改成與既有條目一致的 Title Case) 與 `BLAccessibilityID.More.Row.feeItems`、`BLAccessibilityID.FeeItemEdit` 的 10 個 identifier，並修一處測試編譯錯誤 (`@MainActor` 型別的靜態 fixture 被 `@Sendable` 替身 closure 直接引用)。紅燈：表單 10 條、管理 7 條如預期失敗；另有三條不在預期內，由實作者在 B 處理：`LocalizationCatalogTests.literalPercentageKeys` 擋下比例範圍訊息寫死 `100%` (主對話把字串改成兩個位置參數，表單以 `FeeItemRejectionMessage.resource(for:locale:)` 依畫面語系格式化 0% 與 100%)、刪除確認框預期值的建法錯誤、Root 端到端的共享寫入斷言位置。實作者另把「新增有效的費用項目」的 Given 目錄去掉會撞名的 `包材費` (預期值不變)。B 後完整單元測試 2339 條中 4 條失敗：3 條是測試的初始 State 沒先設 destination (TCA `ifLet` 警告，非 reducer 問題，實作者修正)，1 條是「更多」頁 snapshot 多了費用項目列 (主對話目視確認只差這一列後更新基準圖)；修正後相關 6 個類別 44 條通過。規則：`.claude/rules/ios-navigation.md` 補「費用項目的合併確認框由表單自己呈現」並把管理 Feature 的數量改為四個，`.claude/rules/ios-data-layer.md` 補費用項目改名與合併的資料流 (主對話寫入)。待 6.3 審查：通知用的 `FeeItemRejection.message` 與表單用的 `FeeItemRejectionMessage` 兩處都有拒絕文字。
- [x] 4.2 [after: 4.1] (原 4.2；同檔：`MoreFeature`、主檔管理共用的呈現檔) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。依 design「帶設定的主檔各自擁有管理 Feature」，讓 spec「Order sources carry fees and accepted payment methods」與「Renaming an order source or fee item onto an existing name asks before merging」的訂單來源部分成立，並讓「Payment method editing via the editor sheet」(訂單來源與費用項目經各自的編輯器提供「編輯」)、「Lookup item management operations are preserved across platforms」與「Platform-adaptive lookup management presentation」(訂單來源與費用項目的滑動動作是刪除與編輯)、「Adding a lookup kind is a compile-time obligation」(`renameItem` 只涵蓋商品類別與對帳狀態) 的對應部分成立：
  - 訂單來源管理的動作改為「編輯」。
  - 新增訂單來源編輯表單：名稱、訂單來源的費用、接受的付款方式與各自的費用。表單只提供既有的費用項目與付款方式，同一個付款方式不重複；自身費用已有的費用項目不出現在組合的可選清單，任一組合已有的也不出現在自身費用的可選清單，同一個清單內不重複 (以 3.1 的不變式純函式判斷)；確認時以 `updateOrderSource` 整筆寫入。
  - 撞名時詢問是否合併，確認文字說明聯集規則。
  - 訂單來源管理改用 `updateOrderSource` 後，服務的 `renameItem` 改吃共用管理 Feature 的窄型別 (商品類別、對帳狀態；`LookupManagedKind` 依服務端的資料語意改名，或在 doc 寫明兩種用途相同的理由)，刪除訂單來源與付款方式的改名分支 (`renameOrderSource`、`renamePaymentMethod`)，不留沒有呼叫端、會刪舊插新丟掉設定的入口。測試同步：
    - `LookupServiceRenameNoOpsTests` 以 `LookupRenameOperation.allCases` 跑四種的參數化案例 (空白或未變更不開交易、改名後照片不變)，訂單來源改由 `updateOrderSource` 的測試承接，付款方式由付款方式編輯的測試承接。
    - `RootFeatureLookupRenameTests` 的 `renameItem` 替身改成 `updateOrderSource`。
    - `LookupServiceRenamesTests` 中訂單來源的案例確認已由 `LookupServiceOrderSourceCascadeTests` 涵蓋後刪除；`renameItem_付款方式名稱衝突_合併旗標並更新訂單` 驗的旗標合併行為隨 `renamePaymentMethod` 移除 (付款方式編輯是權威覆寫)，直接刪除。
    - `.claude/rules/ios-data-layer.md`「主檔改名是一次原子操作」段落改寫成新入口的文字列在回報裡，由主對話寫入。
  - 評估把 `LookupItemRename` 改成建構時就修剪並拒絕空白與未變更的值 (表單、Service 與 cascade 共用一條規則)；採用時同步 `LookupItemRenameTests` 與呼叫端，不採用時在紀錄寫明理由。
  - 寫入失敗沿用一次性提示。

  先寫 `OrderSourceEditFormFeatureTests` 與 `OrderSourceManagementFeatureTests`。驗證：實作者交回前 `swiftc -parse`；主對話跑這兩個類別、`LookupService*Tests`、`AccessibilityIdentifierScanTests` 0 失敗；`SnapshotLookupsTests` 的差異由主對話確認後重錄。
  - 紀錄 (2026-11-18，主對話)：實作 `claude-haiku-max-impl` (t8)，分兩階段。主對話代定：撞名確認框由表單 (`OrderSourceEditFormFeature`) 自己呈現 (說明聯集規則，「合併」「取消」兩個動作)，比照 4.1；改名與合併成功後沿用以 `LookupKind` 為鍵的改名 delegate。主對話寫入 16 個字串與 `BLAccessibilityID.OrderSourceEdit` 7 個 identifier，並修三處編譯問題：`LookupItemList` 是泛型 View，Feature 不能引用 `LookupItemList.RowAction`，抽成頂層 `LookupItemRowAction`；兩個檔補 `import Foundation`。紅燈：表單 2 條、管理 5 條如預期失敗。實作者代定、主對話採用：`LookupManagedKind` 保留名稱並在 doc 寫明「共用管理與改名服務都只涵蓋只含名稱的主檔」；`LookupItemRename` 不改成建構時驗證 (未變更是合法的 no-op，判斷已集中在 `normalizedNewName`，改成可失敗會讓多個呼叫端處理 nil)；空白新名稱在 `updateOrderSource` 沿用原名稱 (與 3.1 的決定一致，表單擋空白)。`renameItem` 改吃 `LookupManagedKind`，刪除訂單來源與付款方式的改名分支；`LookupServiceRenameNoOpsTests` 改跑 `LookupManagedKind.allCases`，`LookupServiceRenamesTests` 的訂單來源案例與付款方式旗標合併案例刪除 (主對話確認付款方式的空白名稱與照片保留由 `LookupServicePaymentMethodEditsTests` 承接)，`RootFeatureLookupRenameTests` 的訂單來源案例以 `updateOrderSource` 替身重建。完整單元測試 2360 條中 1 條失敗：重建的 Root 案例把共享訂單的寫入斷言放在後面的 `cascadeRequested`，主對話依規則移到送出後第一個 `receive` (與原測試相同的位置) 後該類別 3 條通過；snapshot 沒有差異。`.claude/rules/ios-data-layer.md`「主檔改名是一次原子操作」依實作者的文字改寫 (主對話寫入)。

## 5. 種子資料與 UI 驗收

- [x] 5.1 [after: 4.2] (原 8.6 的主檔部分與原 9.1 的主檔管理 UI 測試；真依賴：需要 4.x 的畫面，種子資料要用 3.1 的主檔寫入形狀) 負責：`claude-sonnet-xhigh-impl` 實作，主對話執行 UI 測試。依 design「種子資料與 UI 驗收跟著功能放」，讓 spec「Deterministic data seeding by profile」的費用設定部分成立，並以 UI Automation 實測主檔管理的新行為：
  - **種子資料**：populated profile 加入 design 列出的四個費用項目 (`刷卡手續費` 自動帶入、`包材費` 不自動帶入) 與三個訂單來源設定 (`蝦皮` 有 `平台手續費` 並接受 `信用卡` 帶 `金流手續費`；`官方網站` 接受 `信用卡`，`金流手續費` 數值不同；`Instagram` 只接受 `銀行轉帳`)；名稱都是使用者資料，不是 String Catalog key。種子訂單的費用清單不在這裡改 (留給 `03-order-quote-fee-entries`)。先寫 `BLUITestSeedDataTests` 的新案例，重現規格「Populated profile seeds fee configuration」與「Seeded master data names are user data」涵蓋費用項目名稱。
  - **Page Object**：`LookupManagementScreen` (或依 `.claude/rules/ios-ui-tests.md` 拆出的費用項目、訂單來源 Page Object) 補上費用項目編輯表單、訂單來源編輯表單與合併確認框的方法；identifier 由主對話寫入。
  - **UI 測試**：新增費用項目 (含比例超出範圍時表單不關閉並顯示原因)；設定訂單來源的費用與接受的付款方式後重新進入仍顯示該設定；費用項目改名撞名時出現單一確認框的三個動作，選「取消」後兩筆都保留。類別與方法依 `.claude/rules/ios-ui-tests.md`「命名與測試結構」命名 (同一畫面有多個測試型別時用 `<Screen><行為>UITests`)。

  驗證：實作者交回前 `swiftc -parse`；主對話跑 `BLUITestSeedDataTests`、`AccessibilityIdentifierScanTests`、`UITestConventionScanTests` 0 失敗；新增的 UI 測試類別與 `LookupManagementUITests`、`LookupManagementInputFocusUITests` 在 iPhone 17 (iOS 26.5) 與 iPad Air 11-inch (M4) 各 0 失敗，且實際執行數大於 0。
  - 紀錄 (2026-11-18，主對話，未勾選)：實作 `claude-sonnet-xhigh-impl` (t16)。種子在 `BLUITestSeedData+Fees.swift`，由所有寫入主檔的 profile 共用 (數值與 03 的範例表一致：蝦皮平台手續費 0.05、信用卡金流手續費 0.02，官方網站 0.0275，Instagram 只接受銀行轉帳)；`categoryFilterLarge` 的付款方式主檔沒有信用卡，實作者原本把它排除在測試參數外，主對話代定改成讓蝦皮接受該組合的第一個付款方式，測試參數維持全部寫入主檔的組合；實作者另加「訂單來源設定引用的名稱都存在於主檔」測試 (主對話採用)。主對話寫入 `BLAccessibilityID.OrderSourceEdit` 的 `feeItemPicker(index:)`、`feeValueField(index:)`、`paymentMethodPicker(index:)`，由 `claude-haiku-max-impl` (t8) 掛到 `OrderSourceEditFormSheet`。紅燈：`BLUITestSeedDataTests` 兩條新案例失敗。iPhone 17 首輪 UI 實測：既有 `LookupManagementUITests`、`LookupManagementInputFocusUITests` 通過，新的 `FeeItemEditUITests`、`OrderSourceEditUITests` 7 條失敗 5 條，根因：兩個表單的數字欄沒有 `.decimalPad` 與鍵盤工具列完成鍵 (App 缺陷，實作者依授權補上，違反「每個有輸入的畫面至少兩條收鍵盤路徑」)、選單式 Picker 的選項在無 identifier 的 `CollectionView` 內且選取值併在 label (測試 helper 修正)；主對話另把訂單來源表單費用選單的標題由「費用項目管理」改成既有的「費用項目」(`orders.lookup.label.feeItem`)。修正後 iPhone 這 7 條全過，相關單元守門與種子測試 92 條通過。**待辦**：iPad Air 11-inch (M4) 的前提測試 `OrderEditKeyboardDismissUITests` 2 條失敗 1 條 (「數字鍵盤或 Popover 未能收起 (呈現方式：浮動數字面板)」)，依 `.claude/rules/ios-ui-tests.md` 是模擬器處於硬體鍵盤狀態，需使用者在 Device Hub 的 Device 選單切換 Simulate Hardware Keyboard 後重跑前提與本 task 的 UI 測試，才能勾選。
  - 紀錄 (2026-11-19，主對話)：使用者在 Device Hub 切換硬體鍵盤後，iPad Air 11-inch (M4) (iPadOS 27.2，`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`) 先單獨跑 `OrderEditKeyboardDismissUITests` 2 條通過，再於 6.3 修正後的程式碼跑完整 UI 回歸：245 條通過、2 條失敗、25 條略過 (iPhone 專屬)。其中 `FeeItemEditUITests` 5 條、`OrderSourceEditUITests` 2 條、`LookupManagementUITests` 16 條、`LookupManagementInputFocusUITests` 2 條全數通過。失敗的 2 條是 `OrdersRegularSearchBarUITests` 的直向案例 (搜尋欄與詳情導覽列同時上移 20pt)，單獨重跑仍重現，硬體鍵盤前提照常通過；重開模擬器後兩個類別 6 條全過，判定為模擬器長時間連跑的環境狀態 (02 沒有改 Orders 清單的畫面)。6.3 的修正改過本 task 的 UI 測試與 Page Object，iPhone 17 的對應類別要在修正後重跑通過才勾選。
  - 紀錄 (2026-11-20，主對話)：勾選時把未歸入任何任務的改動歸進本任務：`BLUITestSeedProfile.swift`、`FeeItemEditScreen.swift`、`XCUIApplication+PickerInteraction.swift`；另有 7.9 新增的 `BLAccessibilityID.Orders.dateHeader(index:)` 與 `OrdersCompactListView` 的日期標題 (7.9 勾選時漏列，spectra 不能補登已完成的任務，改歸在這裡)。驗證以 6.2 的兩台完整 UI 回歸為準。

## 6. 文件、回歸與審查

- [x] 6.1 [after: 5.1] (真依賴：文件要描述完成後的現況) 負責：`claude-haiku-max-impl` 整理改寫文字，主對話寫入與審閱。依根目錄 `CLAUDE.md` 的文件同步鐵則逐列比對 `git status --short`：`.claude/rules/ios-data-layer.md` (需回填資料時的 stage 種類、內嵌型別與落盤 enum 清單、主檔改名的原子操作、主檔管理分工)、`apps/ios/CLAUDE.md` 與 `apps/ios/README.md` 的專案結構 (費用項目管理 Feature、`FeeBackfill.swift`) 反映現況；V17 為 target 的描述改成 V18。驗證：`grep -rnE 'V17' apps/ios/CLAUDE.md .claude/rules apps/ios/README.md` 只剩描述歷史版本的引用；主對話逐列記錄「有影響，已同步」或「確認無文件影響」。
  - 紀錄 (2026-11-18，主對話)：`claude-haiku-max-impl` (t8) 唯讀起草改寫文字並逐列比對 `git status --short` (159 列)，主對話審閱後寫入。有影響、已同步：`.claude/rules/ios-data-layer.md` (五種主檔與 `FeeItemManagementFeature`、「新增主檔種類時」改寫並依程式碼核對窮舉 switch 清單 (刪去已不存在的「選擇器與失敗訊息」)、改名 delegate 不涵蓋付款方式與費用項目、`OrderWritesFeature` 改為 `storedOrdersApply`、shadow 凍結範圍改為「target 以外每個保留版本 (含 floor)」(原文與 V15 的影子不符)、內嵌型別與費用 struct 分開敘述)；`.claude/rules/ios-ui-tests.md` 新增選單式 `Picker` 選項與讀值的例外條目；`apps/ios/README.md` (專案結構的 `Database/`、`Lookups/` 各層、「更多」五種主檔、「主檔資料」的寫入與同步路徑、target 改 V18 與回填走 custom)。實作期間已由主對話寫入的 `ios-data-layer.md`、`ios-navigation.md`、`apps/ios/CLAUDE.md` 核對無誤。其餘列 (種子、Core 型別、records、測試、字串與 identifier、openspec) 確認無文件影響。`grep -rnE 'V17' apps/ios/CLAUDE.md .claude/rules apps/ios/README.md` 0 命中。依賴 5.1：5.1 只差 iPad UI 實測，若 iPad 修正改到行為，再回頭核對文件。
- [x] 6.2 [after: 7.21] (真依賴：回歸要在所有改動完成後；2026-11-19 加入第 7 節後由 6.1 改為 7.8，加入 7.9 後改為 7.9，加入 7.10 至 7.14 後改為 7.14，加入 7.21 後改為 7.21) 負責：主對話。完整回歸：iPhone 17 (iOS 26.5) 跑完整單元測試；iPhone 17 與 iPad Air 11-inch (M4) 跑完整 UI 測試；有既有 UI 測試失敗時在本 change 修正後重跑。驗證：各回歸 0 失敗，結果記進本 change 的驗證紀錄。
  - 紀錄 (2026-11-19，主對話，未勾選；以下都是第 7 節修正前的對照組)：
    - 6.3 修正前，iPhone 17 跑完整 UI 回歸：22 條轉向類失敗，是模擬器長時間連跑造成的；另有 1 條焦點雜訊。
    - 6.3 修正後：
      - 完整單元測試連續 5 輪，各 2404 條 0 失敗。
      - iPad Air 11-inch (M4) 的結果見 5.1 的紀錄。
      - iPhone 17 (iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 重開後跑完整 UI 回歸：213 條通過、7 條失敗、52 條略過 (iPad 專屬)。
    - iPhone 的 7 條失敗都是「點欄位左側後，未取得鍵盤焦點或鍵盤與數字 Popover 框線未穩定」，分屬 `CampaignEditInputFocusUITests`、`FxInputFocusUITests`、`LookupManagementInputFocusUITests`、`MergeFlowInputFocusUITests`。這是 `.claude/rules/ios-ui-tests.md` 記載的硬體鍵盤狀態訊息，重開模擬器後這個狀態會回來。
    - 最終回歸前，兩台先依規則排除硬體鍵盤狀態再跑。
  - 紀錄 (2026-11-20，主對話)：第 7 節 (7.9 至 7.21) 全部完成後的最終回歸。
    - 完整單元測試 (iPhone 17，iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`)：7.21 修正後 2410 條通過、0 失敗、1 條略過；之後沒有再改程式碼，沿用這一輪。
    - 兩台都先跑硬體鍵盤前提 `OrderEditKeyboardDismissUITests` 2 條通過，再跑完整 UI 測試 (不含 `LaunchPerformanceTests`)。
    - iPad Air 11-inch (M4) (iPadOS 27.2，`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`)：252 條通過、0 失敗、25 條略過 (iPhone 專屬)。
    - iPhone 17：207 條通過、22 條失敗、48 條略過。22 條的失敗訊息都是「轉向後 App 視窗寬仍未大於高」(模擬器長時間連跑後不再轉向，與 6.3 修正前的 22 條轉向類失敗同型)。抹除模擬器、開機並設淺色後，前提 2 條通過，只重跑這 22 條：18 條通過、0 失敗、4 條略過。略過的 4 條轉向成功後依設計只在 iPad regular 版面驗證 (`CampaignsUITests`、`OrdersAdaptiveLayoutUITests`、`OrdersRegularColumnWidthUITests`、`RootNavigationContinuityUITests` 各 1 條)，原本的失敗發生在略過判斷之前。合計 225 條通過、0 失敗、52 條略過 (iPad 專屬)，與 iPad 的總數 277 條一致。
- [x] 6.3 [after: 6.1] (真依賴：審查要看 6.1 之後的 diff；2026-11-19 6.2 改排到第 7 節之後，本 task 改依 6.1，第 7 節的改動由 7.7 審查) 負責：「角色」中的兩位審查者唯讀審查 (一位審正確性並逐檔逐條做 style 閘門，一位審架構)，主對話同時審查並合併取捨。驗證：審查結論與處理方式記進驗證紀錄，修正後重跑受影響的測試 0 失敗；審查前後比對 `git status --short` 與檔案雜湊，確認審查者沒有改檔。
  - 紀錄 (2026-11-18，主對話)：審查者依當下 `hc ls` 選定 (主對話代選)：正確性與逐檔 style 閘門 `opus-xhigh-reviewer` (t17，162 個 Swift 檔逐檔審過)，架構 `fable-arch-reviewer` (t1p)；兩者都未參與實作。審查後 `shasum -c` 168 檔一致、未追蹤與修改的檔案集合不變。
    - **擋住完成的三項**：
      - 「回填只補空」沒有測試：補 `FeeBackfillMigrationTests` 兩條 (部分已填的 V18 容器、連跑兩次筆數與內容不變)；該句只在 Requirement 內文、delta spec 沒有對應 Scenario，主對話代定不補 Scenario、測試不掛標記。
      - 「Changing a fee item's rate leaves existing orders unchanged」沒有測試：補 `LookupServiceOrderSourceConfigurationTests` 的兩條落盤案例 (以新 read context 讀回訂單仍是 0.05)。
      - style 閘門約 190 條：見下方修正分工。
    - **崩潰前置 (6.2 的偶發 `Crash: BuyLedger`)**：t17 唯讀調查根因 (TestStore 的 main serial executor 讓 `write` 跑在主執行緒，存檔失敗而被丟棄的 context 被 SwiftData 重存，撞上 `SchemaMigrationTests` 的容器)，**使用者選定「先實測 B，不行再 A」**。B (`BuyLedgerDatabase` 的 `read`／`write` 建立 context 後設 `autosaveEnabled = false`) 實測有效：`OrdersFeatureStatusFailuresTests`＋`ProjectionWriteBoundaryGuardsTests` 的 `save failed` 由 12 行 (9 行 `Code=1560` 重存) 降為 3 行 (只剩刻意製造的 `Code=1590`)；`OrderServiceResidueTests`、`CampaignServiceTests` 等 16 條通過；接著連續 5 輪完整單元測試各 2404 條 0 失敗、0 次崩潰、`Code=1560` 0 行。規則寫進 `.claude/rules/ios-data-layer.md`「訂單寫入」與 `ios-unit-tests.md`「完整回歸」。
    - **修正分工** (派工單 `fix-6.3.md` 由主對話撰寫；檔案範圍互不重疊，四包同時進行)：A1 Core、持久層、Orders `claude-sonnet-xhigh-impl` (t16)；A2 Lookups 的 Data／Domain `codex-sol-xhigh-impl` (t1n)；B Lookups 畫面、More、Root `claude-haiku-max-impl` (t8)；C UI 測試、Page Object、種子與測試注入 `codex-luna-max-impl` (t9)。B 未做完的測試風格項與兩條 R3 測試再分 F1 (t16) 與 F2 (t1n) 補件。
    - **主對話代定的裁決**：`BuyLedgerSchema` 的版本 enum 寫法維持 (與 `/swiftdata-schema-migration` 範例一致，改動有指紋風險)；`*+Message.swift`、`BLUITestSeedData+*.swift`、`OrderDraft+WriteResult` 的跨檔 extension 維持；`OrderFeeEntryCombination.combined` 維持 internal；`appliesToNewOrders` 維持 (落盤屬性名)、`showsRateBase` 改 `shouldShowRateBase`；`OrderFeeEntryResolver`、`FeeBackfill.backfill` 維持命名；費用項目拒絕文字收成單一入口 (`FeeItemRejection.message`，`FeeItemRejectionMessage.resource` 只處理需要語系的比例範圍)，通知對空白名稱與負數金額改用專屬文字；`spectra-scenario` 標記行不受行寬限制；行寬以字元計；指向 03 spec 的三個標記保留；只呈現合併確認框的測試不掛「Declining the merge changes nothing」；`LookupItemList` 屬性改字母序；費用列舉的顯示文字放 `Presentation/Formatting/` 的 extension (與 `OrderStatus+Presentation` 同型)；比例範圍訊息的中文句尾不加標點 (同組驗證訊息中文都沒有、英文都有)；付款方式費用列的 identifier 改用全表單攤平的單一序位 (`paymentFeeItemPicker(index:)`、`paymentFeeValueField(index:)`，兩層序位不符合「變動值只能在最後一段」)，序位由 State 提供；`OrdersRootRequest.optionAdditionCompleted` 補 label 不在本 change 做 (HEAD 既有、牽動約 15 處未改到的測試)。
    - **t1p 架構**：問題 1 (`-BLUITestLookupWriteFailure` 涵蓋五個新寫入) 已改；問題 2 兩個整筆寫入對空白名稱一致拒絕 (新增 `OrderSourceRejection.emptyName`，`OrderSourceRecords.updateOrderSource` 只收已正規化的整筆設定)，design「改名判斷」照現況改寫 (取代 4.2 紀錄中「空白名稱沿用原名稱」的決定)；問題 3 的一句 doc 已加，其餘帶進 04 的 ingest；問題 4 (百分比換算與 `FormatStyle`)、問題 7 帶進 03 的 ingest；問題 5 只記下；問題 6 與 R9 一併處理；清單副標題的 2.75% 顯示成 2.8% 已改為最多兩位小數。
    - **t17 正確性 R1–R12**：R1 費用項目列合併為單一無障礙元素、Page Object 拿掉 `.firstMatch`；R2 V15 → V18 遷移案例補照片位元組與其他欄位斷言；R3 補費用項目管理與訂單來源表單的分支測試；R4 補純函式邊界案例；R5 UI 測試驗算法與清單副標題、補付款方式底下的費用；R6 原項目已不存在時仍檢查合併阻擋；R7 `applyStoredOrders` 改 `Dictionary(_:uniquingKeysWith:)`；R8 訂單來源表單改欄位或列操作時清掉錯誤；R9 見上；R10 主對話以變異實測 (拿掉 `\.feeEntries` 時費用快照仍正確讀回) 判定漏列只會延遲載入，改正 `ios-data-layer.md` 的說法，守門測試改比對遷移計畫最後一版並搬到 `Guards/`；R11 「四種主檔」等過時註解改寫；R12 標記改用 Scenario 標題。
    - **變異驗證** (主對話)：拿掉 R6、R8、空白名稱拒絕、回填只補空的 guard、`propertiesToFetch` 的 `\.feeEntries` 五處，對應的新測試各自失敗 (5 條)，還原後雜湊一致。
    - **主對話修正的編譯問題**：`BLUITestSeedData+Fees.swift`、`RootFeatureLookupRenameTests.swift` 補 `import Foundation`；`Decimal.literal` 的位置參數改用 `#fileID` 等內建字面值 (`#_sourceLocation` 在沒有 `import Testing` 的 fixture 找不到)；13 處從未改動的 `var initialState` 改 `let`。
    - 修正後完整單元測試 (iPhone 17，iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 2404 條 0 失敗 (1 條略過)。
    - 修正後的 UI 測試：iPad Air 11-inch (M4) 完整回歸結果見 5.1 的 2026-11-19 紀錄；iPhone 17 待重跑。
    - 6.3 之後 ios-dev-kit 升到 5.0.0、5.1.0，新條文的修正見第 7 節。
  - 紀錄 (2026-11-20，主對話)：勾選時把審查修正中未歸入任何任務的改動歸進本任務：`BuyLedgerDatabase.swift`、`LookupCatalogFeature.swift`、`SharedKey+LookupCatalog.swift`、`PaymentMethodCorrectionFeature.swift`、`OrderListFeature.swift`、`OrdersEditorOptions.swift` (註解由「四種主檔」改「五種主檔」)、`OrderSourceEditForm` 的 `AcceptedPaymentMethodRow`、`OrderSourceFeeRow`、`PaymentFeeRow`，以及測試支援 `Decimal+TestLiteral.swift`。

## 7. ios-dev-kit 5.1.0 的 `static` 對齊

7.1 至 7.6 依 design「依 ios-dev-kit 5.1.0 對齊 `static` 用法」修正 01 (`80d8aa1f`) 與本 change 的 `static`。條文以安裝版 ios-dev-kit 5.1.0 為準 (`SKILL.md` 鐵則 3 與 12、`references/coding-style.md`「`static` 的使用時機」與「強制解包」、`references/file-templates.md` tests 一節與 `data/Records.swift`)。六個任務共同的規則如下：
- 各任務只改自己列出的檔案。改到的檔整檔對齊：檔內其餘 `static` 也依判斷順序與用途表處理，實作者在回報中逐一列出每個 `static` 的結論。
- 行為不變：不新增可觀察行為，不另寫先失敗的測試；被改寫的測試只改呼叫方式、helper 宣告與固定資料的寫法，斷言與 `spectra-scenario` 標記保留。測試改走 Feature 時，原斷言的預期值逐條保留。
- 驗證：實作者交回前跑 `swiftc -parse`；全部任務交回後，主對話建置並跑完整單元測試 (iPhone 17，iOS 26.5) 0 失敗，`grep -rc 'spectra-scenario:' apps/ios/BuyLedgerTests apps/ios/BuyLedgerUITests` 的合計不少於 200 (2026-11-19 修正前的實際計數)。

- [x] 7.1 [after: 6.3] (真依賴：6.3 的修正改到同一批檔案) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。Core/Domain 換持有者與訂單合併：`OrderFeeEntryCombination` 的 `combined`、`fixedAmount` 改成 `OrderFeeEntry` 的 instance 方法，`renaming` 改成 `LedgerOrder` 的 instance 方法 (基準用自己的 `feeBaseAmounts`)；`FeeBaseAmounts.foreignCardPayment` 改成 `init(itemCost:foreignDomesticShipping:chargedAmount:)`；01 的 `OrderMerge.merged` 改成 `LedgerOrder` 的 instance 方法，只被它使用的 helper 與常數改成 local function 或區域 `let`；`OrderFeeEntryResolver` 只改 `bringingIn` (三個對外函式留給 03)；`FeeItemRecords` 的純轉換與只被一個函式使用的內部 helper 依判斷順序改寫，並改呼叫新的 `LedgerOrder` 方法。範圍：`apps/ios/BuyLedger/Core/Domain/` 的 `OrderFeeEntryCombination`、`OrderFeeEntry`、`LedgerOrder`、`FeeBaseAmounts`、`OrderFeeEntryResolver`、`OrderMerge`，`Features/Lookups/Data/FeeItemRecords.swift`，`Features/Orders/Presentation/Root/Plans/OrdersMergeFlowOperations.swift` (只改 `merged` 的呼叫處)；測試 `apps/ios/BuyLedgerTests/Core/Domain/` 中受影響的檔 (含以自訂工廠建立的 `static let` 固定資料)，以及呼叫 `OrderMerge.merged` 的 `RootFeatureDefaultCurrencyTests`、`OrderEditCampaignOptionsTests`、`OrderServiceMergeTests`。驗證：見本節開頭；另以 `grep -rn 'OrderFeeEntryCombination\.\|OrderMerge\.merged\|FeeBaseAmounts\.foreignCardPayment' apps/ios` 確認 0 命中。
  - 紀錄 (2026-11-19，主對話)：實作 `claude-sonnet-xhigh-impl` (t16)。
    - 改動：
      - `OrderFeeEntry` 新增 `combined(with:on:)`、`combinedAsFixedAmount(keptAmount:mergedAmount:)`。
      - `LedgerOrder` 新增 `renamingFeeItem(from:to:)` 與 `merged(with:now:isCardless:)`。
      - `FeeBaseAmounts` 新增 `init(itemCost:foreignDomesticShipping:chargedAmount:)`。
      - 刪除 `OrderFeeEntryCombination.swift` 與 `OrderMerge.swift`；`OrderMergeTests` 改名為 `LedgerOrderMergeTests`，改名測試搬到新的 `LedgerOrderFeeItemRenamingTests`。
    - 主對話代定：
      - `FeeItemRecords` 內聯後，`overwriteRecord`、`apply` 只剩 `updateFeeItem` 呼叫，改成 local function，與派工單「留 `private static`」不同，依判斷順序採用。
      - `FeeBaseAmounts` 在本體加新 init 後，連帶手寫逐欄位 init (7.7 兩位審查者都同意維持)。
      - 保留 t16 新增的「同名比例費用基準不同」測試：基準改由訂單自己提供，原本 4 條改名測試都是固定金額，基準取錯也會通過。
      - 方法命名照 t16。
- [x] 7.2 [after: 6.3] (真依賴：6.3 的修正改到同一批檔案) 負責：`codex-sol-xhigh-impl` 實作，主對話建置與測試。Lookups 的 Data 與 Domain：`FeeItemReferences`、`PaymentMethodReferences` 的 `renaming`／`removing` 與 `OrderSourceMerging.merged` 改成 `OrderSourceInfo` 的 instance 方法，放在 `apps/ios/BuyLedger/Features/Lookups/Domain/` 的 `OrderSourceInfo+<行為>.swift`，只被它們使用的 helper 改成 local function；`OrderSourceConfigurationRules.feeListViolation` 改成 local function；`OrderSourceRecords` 的純轉換依判斷順序改寫並改呼叫新方法；對應的測試型別依新的受測型別命名 (`<TypeUnderTest><行為>Tests`)。範圍：上述 Domain 檔與 `Features/Lookups/Data/OrderSourceRecords.swift`；測試 `apps/ios/BuyLedgerTests/Features/Lookups/` 的 `FeeItemReferencesTests`、`PaymentMethodReferencesTests`、`OrderSourceMergingTests`、`OrderSourceConfigurationRulesTests`、`FeeItemRulesTests` 與 `LookupService` 的 `CatalogResult`、`FeeItemCascade`、`FeeItems`、`OrderSourceCascade`、`OrderSourceConfiguration`、`RenameNoOps` 六個測試檔 (測試 helper 與固定資料)。驗證：見本節開頭；另以 `grep -rn 'FeeItemReferences\.\|PaymentMethodReferences\.\|OrderSourceMerging\.' apps/ios` 確認 0 命中。
  - 紀錄 (2026-11-19，主對話)：實作 `codex-sol-xhigh-impl` (t1n)。
    - 改動：
      - `OrderSourceInfo` 新增 `renamingFeeItem`／`removingFeeItem`／`renamingPaymentMethod`／`removingPaymentMethod`／`merging(_:)`。
      - 3 個測試型別改名為 `OrderSourceInfo<行為>Tests`。
      - 225 個 `#expect`／`#require` 與 31 行標記保留。
    - 位置：本 task 原本放在 `Features/Lookups/Domain/OrderSourceInfo+<行為>.swift`，7.7 審查後依使用者決定併回 `Core/Domain/OrderSourceInfo.swift`，測試搬到 `BuyLedgerTests/Core/Domain/`。
- [x] 7.3 [after: 6.3] (真依賴：6.3 的修正改到同一批檔案) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。Lookups 畫面：`FeeItemRejectionMessage.resource` 改成 `FeeItemRejection` 的 instance 方法，與 `FeeItemRejection+Message` 放在一起，只被它使用的 helper 改成 local function；`FeeItemEditFormFeature`、`OrderSourceEditFormFeature` 建構 alert 的方法與只在實例建立後呼叫的函式改成 instance 方法，`OrderSourceEditFormFeature.State.feeValue` 改讀自己的 `catalog`。範圍：`apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemRejection.swift`、`Presentation/Components/` 的 `FeeItemRejectionMessage.swift` 與 `FeeItemRejection+Message.swift`、`Presentation/FeeItemEditForm/` 的 `FeeItemEditFormFeature`、`FeeItemEditFormSheet`、`Presentation/OrderSourceEditForm/OrderSourceEditFormFeature.swift`；測試 `FeeItemEditFormFeatureTests`、`FeeItemManagementFeatureTests`、`OrderSourceEditFormFeatureTests`、`OrderSourceManagementFeatureTests`、`LookupCatalogFeatureTests`、`FeeItemRejectionMessageTests` (測試 helper 與固定資料)。驗證：見本節開頭；另以 `grep -rn 'FeeItemRejectionMessage\.' apps/ios` 確認 0 命中。
  - 紀錄 (2026-11-19，主對話)：實作 `claude-haiku-max-impl` (t8)。
    - 改動：
      - `FeeItemRejection.localizedMessage(locale:)` 取代 `FeeItemRejectionMessage.resource`。
      - 兩個表單建構 alert 的方法改成 instance。
    - 主對話代定：`OrderSourceEditFormFeature.State` 的 `defaultDraftFee`、`draftFee` 改成 `OrderSourceFeeDraft` 的 `init(defaultFor:)`、`init(_:in:)`，`OrderSourceFeeDraft.swift` 加入範圍，並連帶手寫逐欄位 init。
    - 7.7 審查後，`+Message` 檔依使用者決定併回 Domain 型別。
- [x] 7.4 [after: 6.3] (真依賴：6.3 的修正改到同一批檔案) 負責：`codex-luna-max-impl` 實作，主對話建置與測試。持久層、守門與其餘測試：`FeeBackfill` 只被一個函式使用的常數與 helper 依判斷順序改寫 (`backfill` 本身合格)；`FeeBackfillMigration` 的純轉換與只被 `fillMissing` 使用的內部 helper 改成 local function 或直接寫；`ActionGroupingScanner` 只給 `ActionGroupingScanTests` 使用，整份收進該測試型別成為 `private` 成員，讀檔迴圈與測試本體放在一起；`ResidueProbeModels.schema` 改成每次新建的工廠；其餘測試的 helper 與固定資料依判斷順序改寫 (只在一處使用的直接寫、只被自己型別使用的改 `private func`／`private let`、與 `Decimal.literal` 重複的 helper 刪除)。範圍：`apps/ios/BuyLedger/Core/Persistence/Database/` 的 `FeeBackfill.swift`、`FeeBackfillMigration.swift`；測試 `apps/ios/BuyLedgerTests/Core/Persistence/` 的 `FeeBackfillTests`、`FeeBackfillMigrationTests`、`SchemaMigrationTests`、`SchemaShapeGuardTests`，`Guards/` 的 `OrderServicePropertiesToFetchTests`、`ToolReadableWidthGuardTests`、`ActionGrouping/ActionGroupingScanner.swift` 與 `ActionGroupingScanTests.swift`，`Support/` 的 `ResidueProbeModels.swift` 與 `OrderServiceResidueTestSupport.swift`，`Features/App/` 的 `RootFeatureCampaignLoadingTests`、`RootFeatureLoadRequestsTests`、`RootFeatureNewOrderOptionsTests`，`Features/More/MoreFeatureTests`，`Features/Orders/OrderServiceFeeEntriesTests`。驗證：見本節開頭；另以 `grep -rn 'ActionGroupingScanner' apps/ios` 確認 0 命中。
  - 紀錄 (2026-11-19，主對話)：實作 `codex-luna-max-impl` (t9)。
    - `FeeBackfill`、`FeeBackfillMigration` 只被一個函式使用的常數與 helper 寫進呼叫處，或改成 local function。
    - `ActionGroupingScanner` 整份收進 `ActionGroupingScanTests`，檔案刪除。
    - `ResidueProbeModels.schema` 改成 `makeSchema()`。
    - 測試 helper 改成 `private func`。
    - 7.7 審查後，`FeeBackfillMigration` 改名為 `FeeBackfillRecords`，`FeeBackfill` 剩下的常數與 helper 收進 `backfill`。
- [x] 7.5 [after: 6.3] (真依賴：6.3 的修正改到同一批檔案) 負責：`codex-sol-xhigh-impl` (7.2 之後接手) 實作，主對話建置與測試。UI 測試種子改成 init 注入的型別：`BLUITestSeedData` 以 `static func` 對傳入的 `ModelContainer`／`ModelContext` 做 insert 與 save，呼叫者是 UI 測試 harness，不在 5.1.0「資料存取 helper」允許的入口 (Database 實作、Service 正式實作、版本化 migration callback)，改成持有 `ModelContext` 的型別，由 harness 建立後呼叫，是否 save 由 harness 決定；只被一個函式使用的常數與 helper 依判斷順序改寫。各 profile 寫入的資料逐筆不變。範圍：`apps/ios/BuyLedger/App/Testing/Seed/` 全部檔案、`App/Testing/BLUITestHarness.swift`；測試 `apps/ios/BuyLedgerTests/App/Testing/` 的 `BLUITestSeedDataTests`、`BLUITestSeedDataCategoryFilterTests`。驗證：見本節開頭；另以 `grep -rnE 'static func (seed|insertLookups|insertOrders|insertFeeItems|applyFeeConfiguration)' apps/ios/BuyLedger/App` 確認 0 命中。
  - 紀錄 (2026-11-19，主對話)：實作 `codex-sol-xhigh-impl` (t1n)。
    - 改動：
      - `BLUITestSeedData` 改成持有 `ModelContext` 的 struct，harness 與測試建立 context、呼叫 `seed(_:referenceDate:)`，並自己 `save()`。
      - 6 個 `BLUITestSeedData+*.swift` 拆成情境型別 (7.7 審查後統一命名為 `BLUITestSeed<主題>`，共用建構型別為 `BLUITestSeedOrderValues`)。
      - `BLUITestSeedDataCategoryFilterTests` 改名為 `BLUITestSeedCategoryFilterTests`。
      - 各 profile 寫入的內容經靜態比對不變。
    - `BLUITestHarness` 既有的可變 `static var modelContainer` 與 3 個 static I/O：**使用者 2026-11-19 決定本 change 不修**，見 design 範圍外。
- [x] 7.6 [after: 7.1] (同檔：`OrdersMergeFlowOperations.swift`，7.1 先改 `merged` 的呼叫處) 負責：`claude-sonnet-xhigh-impl` (7.1 之後接手) 實作，主對話建置與測試。只有一個呼叫型別的 Orders 輔助 enum 收回 Feature：`OrdersCascadeOperations` 的函式收回 `OrderWritesFeature` 的 private 方法，巢狀的 `Request` 移成被多個型別使用的獨立型別；`OrdersMergeFlowOperations` 收回 `OrdersFeature`；`OrdersContainerPlan+Presentation.swift` 的 `newOrder`、`mergeConfirmation` 改成 `OrdersFeature.State` 的方法，`mergedOrder` 直接寫在 `OrdersFeature` 的呼叫處。測試改經 Feature 的 `TestStore` 驗證同樣的結果；`ProjectionWriteBoundaryGuardsTests` 依新的檔案位置改寫掃描設定，守門範圍不縮小 (改寫前後各做一次變異驗證)。`apps/ios/CLAUDE.md`「重複的計算或讀寫分派收進同域輔助型別」的改寫文字列在回報，由主對話寫入。範圍：`apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/` 的 `OrdersCascadeOperations.swift` 與 `OrderWritesFeature.swift`、`Root/OrdersFeature.swift`、`Root/Requests/OrdersRootRequest.swift`、`Root/Plans/` 的 `OrdersMergeFlowOperations.swift` 與 `OrdersContainerPlan+Presentation.swift`，以及引用 `OrdersCascadeOperations.Request` 的檔案 (`Features/App/Presentation/Root/` 與測試 `RootFeatureLookupSyncTests`、`RootFeatureLookupRenameTests`、`RootFeatureCampaignsTests`、`RootFeatureCascadeTests`、`CampaignIntegrationRenameTests`、`CampaignIntegrationDeleteTests`)；測試 `OrdersCascadeOperationsStoredOrdersTests`、`OrdersContainerPlanPresentationTests`、`OrdersPresentationFeatureTransitionTests`、`Guards/ProjectionWriteBoundary/ProjectionWriteBoundaryGuardsTests.swift`。驗證：見本節開頭；另以 `grep -rn 'OrdersCascadeOperations\|OrdersMergeFlowOperations' apps/ios` 確認只剩改寫後的守門設定或 0 命中；`ProjectionWriteBoundary*Tests` 0 失敗，且兩次變異都讓守門轉紅。
  - 紀錄 (2026-11-19，主對話)：實作 `claude-sonnet-xhigh-impl` (t16)。
    - 改動：
      - `OrdersCascadeOperations` 的函式收回 `OrderWritesFeature` (`applyCascade`、`applyUpdates`)，巢狀 `Request` 移成 `OrdersCascadeRequest`。
      - `OrdersMergeFlowOperations` 與 `OrdersContainerPlan+Presentation.swift` 收回 `OrdersFeature`，3 個檔刪除。
      - 測試改名為 `OrderWritesFeatureStoredOrdersTests`、`OrdersFeatureFormPrefillTests`；7 個測試檔只換型別名。
      - `ProjectionWriteBoundaryGuardsTests` 的合成案例路徑改指向仍存在的非擁有者檔，掃描器與寫入者清單不變。
    - 依判斷順序與 7.1 同樣的理由，`trimmedName`、`normalizedRename` 內聯後改成 local function。
    - 變異驗證 (主對話)，兩個變異都已還原、雜湊一致：
      - 在 `OrderWriteOperations.swift` 加 `state.$orders.withLock { $0 = [] }`：`sharedProjectionViolations_掃描正式原始碼_沒有投影寫入或可寫參考外傳` 失敗。
      - 在 `OrdersContainerPlan+Requests.swift` 加接收 `inout OrdersFeature.State` 的函式：`findViolations_掃描正式原始碼_只有根功能寫入投影` 失敗。
    - 改寫前的樹已無法重現，所以不做改寫前的變異；掃描器邏輯未改。
- [x] 7.7 [after: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6] (真依賴：審查要看六個任務的修正結果) 負責：「角色」中的兩位審查者唯讀審查 (`opus-xhigh-reviewer` t17 審正式程式碼，`fable-arch-reviewer` t1p 審測試)，逐檔逐條對照 ios-dev-kit 5.1.0 的 `static` 條文與既有 style 閘門，主對話同時審查並合併取捨；修正派回原任務的實作者。驗證：審查前後比對 `git status --short` 與檔案雜湊；修正後完整單元測試 0 失敗，`spectra-scenario` 標記合計不少於 200；審查結論與處理方式記進驗證紀錄。
  - 紀錄 (2026-11-19，主對話)：審查者依 `hc ls` 選定 (主對話代選)，兩者都沒有參與第 7 節的實作。
    - 分工：`opus-xhigh-reviewer` (t17) 審正式程式碼 29 檔，`fable-arch-reviewer` (t1p) 審測試 53 檔。
    - 審查前後雜湊與 `git status --short` 一致，兩位審查者都沒有改檔。
    - 兩位都確認行為保留：搬移與內聯後的邏輯與舊版相同。
    - 有 HEAD 版本的測試檔，t1p 以腳本逐條比對 `#expect`／`#require`、測試名與標記行；02 新增的檔沒有開工前版本，以交付報告與完整單元測試為準。
    - **發現**：
      - `static` 規則：正式程式碼必改 3 則，測試 0 則。內聯後，`FeeBackfill`、`OrderSourceRecords` 剩下的常數與 helper 只被一個函式使用；`FeeBackfill` 另有 3 個 local function 缺 `///`。
      - 排版必改：t17 5 則、t1p 6 則，包含寫在另一個 closure 內的 closure 要多行、單一表達式 closure 用 `$0`、可併成一行的斷行、空行、MARK、`- Returns`。
      - 跨檔 extension 違規 1 則，兩位都提出。
      - 建議 10 則、疑問 4 則。
    - **使用者決定**：跨檔 extension 照 kit，本 change 新增的 9 檔併回主檔，既有的同型檔記為後續 (見 design)。
    - **主對話代定**：
      - 只有一個呼叫端的 helper：少於 10 行的寫回呼叫處，11 至 14 行的視為「約 15 行」維持。`OrderServicePropertiesToFetchTests.listedProperties` 維持，寫回會讓 `#require` 落在 When。
      - 以字面值呼叫 memberwise init 建出、被多個測試共用的常數寫 `private static let` (`OrderServiceFeeEntriesTests.feeEntries` 改回)。
      - `FeeBackfillMigration` 改名 `FeeBackfillRecords`。
      - 種子型別統一為 `BLUITestSeed<主題>`，`Builder` 後綴改掉 (`BLUITestSeedOrderValues`)。
      - `ActionGroupingScanTests` 方法段指向已內聯函式的測試，改成行為名。
      - 顯式 init 與較長的 local function 維持，兩位審查者都同意。
    - **修正分工** (派工單 `fix-7.7.md`，四包的檔案互不重疊)：
      - t16：Core 併回與 `OrderWritesFeature`。
      - t1n：`OrderSourceRecords`、Lookups 服務測試與種子。
      - t8：`+Message` 併回與 Lookups 畫面測試。
      - t9：持久層、守門與其餘測試。
    - 修正後完整單元測試 (iPhone 17，iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 2405 條 0 失敗 (1 條略過)；`spectra-scenario:` 標記合計 200。
    - 編譯警告只在第 7 節沒改過的 `OrdersViewLayoutTests`、`ColorContrast`，是既有的警告。
    - **記為後續**：`OrderService` 有兩個 TestSupport；`OrdersContainerPlanTestSupport` 已被 `OrdersFeature` 與 `RootFeature` 的測試使用，歸屬待整理。
- [x] 7.8 [after: 7.7] (真依賴：文件要描述審查修正後的現況) 負責：主對話。依根目錄 `CLAUDE.md` 的文件同步鐵則逐列比對 `git status --short`，同步下列文件：
  - `apps/ios/CLAUDE.md`「重複的計算或讀寫分派收進同域輔助型別」：只有一個型別呼叫的計算寫成該型別的方法，多個型別共用時才收進輔助 enum。
  - `apps/ios/CLAUDE.md`「Feature 目錄」的 `Data/` 輔助型別：依 5.1.0 的資料存取 helper 條件與 `<Name>Records` 命名改寫，並把 `<Feature>Formatters` 與狀態樣式放 `Presentation/Formatting/` 的條目對照跨檔 extension 的決定改寫。
  - `.claude/rules/ios-data-layer.md`：`OrdersCascadeOperations` 兩行、`FeeBackfillMigration.fillMissing` 的名稱。
  - `.claude/rules/ios-unit-tests.md`：「Guards 自己的掃描 helper 依職責命名成型別」改成多個測試型別共用時才獨立成型別。
  - `.claude/rules/ios-ui-tests.md`：模擬器的硬體鍵盤狀態可以用 `mobilebuildmcp simulator-management toggle-connect-hardware-keyboard` 排除 (2026-11-19 在 iPhone 17 實測，切換後焦點類別 8 條全過)。
  - `apps/ios/README.md`：目錄樹與段落中被移除或改名的型別與資料夾。
  - 驗證：`grep -rn 'OrderFeeEntryCombination\|OrdersCascadeOperations\|OrdersMergeFlowOperations\|FeeItemReferences\|PaymentMethodReferences\|OrderSourceMerging\|FeeItemRejectionMessage\.\|FeeBackfillMigration\|ActionGroupingScanner\|OrderSourceInfo+\|FeeCalculation+Presentation\|Rejection+Message' apps/ios/CLAUDE.md apps/ios/README.md .claude/rules` 0 命中；逐列記錄「有影響，已同步」或「確認無文件影響」。
  - 紀錄 (2026-11-19，主對話)：依 `git status --short` 逐列比對第 7 節的改動。
    - **有影響，已同步**：
      - `apps/ios/CLAUDE.md` 輔助 enum：只有一個呼叫型別時寫成該型別的方法，多個型別共用才收進 enum。
      - `apps/ios/CLAUDE.md`「Feature 目錄」：
        - 自己型別的顯示文字寫在主檔，不跨檔 extension。
        - `<Name>Records` 的條件、入口與內部 helper 規則。
      - `apps/ios/CLAUDE.md` UI 測試前提：兩台都先跑 `OrderEditKeyboardDismissUITests`。
      - `apps/ios/CLAUDE.md`「過渡例外」新增 4 項：
        - 既有的跨檔 extension 檔。
        - 只有一個呼叫型別的既有輔助 enum。
        - `BLUITestHarness`。
        - `LookupRecordDispatch` 的命名。
      - `.claude/rules/ios-data-layer.md`：cascade 與 stored orders 兩處，以及 `FeeBackfillRecords`。
      - `.claude/rules/ios-unit-tests.md`：Guards 的掃描 helper 只在多個型別使用時才獨立成型別。
      - `.claude/rules/ios-ui-tests.md`：硬體鍵盤狀態先以 `toggle-connect-hardware-keyboard` 切換，沒生效再到 Device Hub。
      - `apps/ios/README.md`：`FeeBackfillRecords`。
    - **確認無文件影響**：
      - 種子型別改名：README 只寫「各情境資料」。
      - 併回 Core 與 Domain 的方法與顯示文字：README 的 Domain 描述不列檔名，也沒有 Lookups 的 `Formatting/` 這一列。
      - 測試檔改名與搬移：沒有文件列出。
      - `.claude/rules/ios-navigation.md`：引用的型別沒有改名。
    - 驗證的 grep 0 命中。
- [x] 7.9 [after: 7.8] (真依賴：修正 `/spectra-verify` 與 `/spectra-review` 對 7.8 完成後狀態的發現) 負責：`codex-luna-max-impl` 補既有測試的標記，`claude-sonnet-xhigh-impl` 補新測試，主對話改字串目錄、表單標題與 enum 寫法，並建置與測試。讓 verify 與 review 的發現在本 change 解決：
  - **字串目錄**：刪除沒有程式使用的 `orders.lookup.label.renameOrderSource`、`orders.lookup.label.renamePaymentMethod`。
  - **費用數值欄**：訂單來源表單的費用數值欄原本借用費用項目的「預設值」，改用專用 key `orders.lookup.label.feeValue` (費用數值／Fee Value，主對話代定)。
  - **沒有標記的 29 個規格情境** (對照由 `fable-arch-reviewer` t1p 唯讀完成)：
    - 21 條在既有測試補標記。
    - 4 條補新測試後標記 (**使用者 2026-11-19 決定在本 change 補**)：ui-test-launch-harness 的空 profile 訂單清單空狀態、populated profile 啟動即列出種子訂單、未知 profile 退回空資料且 store 為空、種子日期依參考時間分在今天與昨天區段。
    - 5 條記為排除，見下方 `spectra-exclude`。
  - **費用項目管理頁的空清單**：補 snapshot，放在 `SnapshotLookupsTests`，比照商品類別的空狀態案例。
  - **無 case enum**：本 change 改過的檔中，空本體依 kit 樣板寫成 `{`、空一行、`}`。
  - **改到的測試檔**：依 5.1.0 整檔對齊 `static`。
  - **驗證**：
    - `spectra coverage 02-fee-items-and-lookups` 沒有 missing。
    - `LocalizationCatalogTests`、`AccessibilityIdentifierScanTests` 與完整單元測試 0 失敗。
    - 新增的 UI 測試與受影響的 UI 類別在兩台各 0 失敗。
  - spectra-exclude: lookup-management / iOS and iPadOS keep the system List | 版面是實作寫死的系統 `List` 結構與 footer 文字，屬測試範圍準則排除的固定內容；滑動動作由「iOS swipe-to-delete is retained」的測試涵蓋
  - spectra-exclude: lookup-management / A new kind does not compile until its differences are supplied | 編譯失敗無法在測試執行中觀察；由編譯器對 `LookupKind`、`LookupManagedKind` 與 `LookupCatalogKind` 的窮舉 switch (含 `LookupRecordDispatch` 的讀寫分派) 檢查
  - spectra-exclude: lookup-management / Cascade contains no per-kind branching at the call site | 「呼叫端沒有依種類分支」是原始碼結構，執行結果觀察不到；委派後的逐種類行為由 `OrderWritesFeatureCascadeTests.cascadeRequested_四種主檔改名_只更新指定種類(kind:)` 驗證
  - spectra-exclude: schema-migration-plan / Relocating binary payloads preserves them byte for byte | 現行遷移計畫沒有搬移儲存位置的版本 (`photos` 各版本都沒有外部儲存)，前提無從建立；V16→V17 照片位元組保留由 `SchemaMigrationTests.stages_V16資料庫升至V17_保留訂單照片與對帳主檔` 驗證
  - spectra-exclude: schema-migration-plan / Stage kind is settled by test evidence | 規範的是開發時選 stage 種類的依據，執行中觀察不到；落地 store 的證據是 `SchemaMigrationTests` 的 V16→V17 (lightweight) 與 V17→V18 (custom) 案例
  - 紀錄 (2026-11-19，主對話)：
    - **主對話**：
      - 字串目錄刪除 2 筆沒有程式在用的條目，依字母序插入 `orders.lookup.label.feeValue`。
      - `OrderSourceEditFormSheet` 的費用數值欄改用新 key。
      - 7 個檔的無 case enum 空本體照 kit 樣板改寫。
    - **`codex-luna-max-impl` (t9)**：在 17 個既有測試檔補上 21 條情境的標記 (含多處並列)，並整檔判定 `static`：
      - `OrderDetailUITests` 的 5 個只用一次的 `static let`，寫回使用處或改成區域 `let`。
      - `RootFeatureLookupCatalogAdditionsTests.optionAdditionAction` 改成 `private func`。
      - `@Test(arguments:)` 的資料維持 `static`。
    - **`claude-sonnet-xhigh-impl` (t16)**：
      - `BLUITestConfigurationUITests` 新增 3 條：空資料的訂單清單空狀態；有資料時總覽顯示內容，清單列出 `UITEST-MIN-001` 至 `003`；種子訂單分在今天與昨天區段 (只在 compact 執行，regular 清單每列自帶日期、沒有區段，iPad 依版面 skip)。
      - `BLUITestSeedDataTests` 新增「無法辨識的種子情境 store 維持空白」。規格「a warning is logged」的那一段以 `print` 輸出，測試觀察不到，未驗證。
      - `SnapshotLookupsTests` 新增費用項目管理頁的空清單 snapshot。
      - 既有 3 條測試掛上標記。
      - 新增 identifier `BLAccessibilityID.Orders.dateHeader(index:)`，掛到 `OrdersCompactListView` 的日期標題；`OrdersScreen` 新增 2 個 Page Object 方法。這兩處由主對話授權 t16 直接改。
    - **覆蓋檢查**：`spectra coverage` 82 條有標記、5 條排除、0 條 missing。
    - **完整單元測試**：第一輪 2406 條通過，新 snapshot 首次錄製而失敗 1 條。主對話目視確認基準圖 `feeItemManagementEmptyBaseline`：顯示「目前已建立 0 項」、「尚無費用項目」與費用項目專用的說明文字。

7.10 至 7.14 依 design「依 ios-dev-kit 6.0.0 補齊常數與 local function」修正 01 與本 change 改到的檔。條文以 kit 維護 session 轉述的 6.0.0 定案內容為準 (尚未發布，派工單附原文)；5.1.0 的共同規則 (只改列出的檔、整檔對齊、行為不變、驗證) 照舊適用。kit 維護 session 隨後定案函式拆分的計法 (併入 6.0.0)：只數本體 `{` 與 `}` 之間非空白、非註解的行，門檻是本體達 15 行；排版換行照實際行數；只被一個函式使用、未達門檻的寫回原處。判斷不明的 `feeListViolation` (本體 13 行、重複 2 次、捕捉外層) 與 `dateSectionTitle` (已是 private 方法) 依此合格不改；主對話依新計法重數後，下列各項已依結果調整。
    - **最終驗證 (2026-11-19，主對話)**：
      - 兩台完整 UI 回歸 (7.9 完成、7.10 之前的程式碼)：iPhone 17 223 條通過、0 失敗、52 略過 (iPad 專屬)；iPad Air 11-inch (M4) 前提 2 條通過，完整 UI 249 條通過、1 失敗、25 略過。失敗的是 `RootNavigationContinuityUITests.testTabSelected_開團詳情已套用未收款篩選_往返分頁後篩選保留` (「未收款開關值未變成開啟」，點擊開關沒有生效)，不屬於 7.9 改到的類別，前幾輪都通過，由 6.2 重跑確認。
      - 7.10 之後的程式碼：完整單元測試 2407 條通過、0 失敗；`BLUITestConfigurationUITests` (含 7.9 新增的 3 條) 在 iPhone 17 10 條通過；`spectra coverage` 82 條有標記、5 條排除、0 條 missing。
- [x] 7.10 [after: 7.9] (同檔：7.9 改過 `FeeBackfill.swift` 的 enum 本體) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。Lookups 資料層與回填的 local function：
  - `FeeBackfill.backfill`：`latestOrder`、`feeValues`、`orderSourceConfigurations` 改成 private static 方法，`acceptedPaymentMethods` (本體 14 行、只呼叫一次) 寫回 `orderSourceConfigurations`；`missingNames` 本體一行、兩處引數不同，直接寫回兩處；`platformFeeName`、`paymentFeeName` 改由多個方法共用後，依判斷順序改成 `private static let` 或參數。
  - `FeeItemRecords`：`fetchFeeItems` 的 `decodingError`、`feeItemInfo` 改成 private static 方法，`updateFeeItem` 的 `renameOrderEntries` (本體 13 行、只呼叫一次) 寫回原處；`apply(to:)`、`overwriteRecord` 捕捉外層變數且在同一函式內重複，維持 local function。
  - `OrderSourceRecords`：`orderSourceInfo` 的 `feeItemValue`、`apply(_:to:)` 的 `persistedFee` 直接寫回各處。
  - 驗證：實作者交回前 `swiftc -parse`；主對話建置後跑 `FeeBackfillTests`、`SchemaMigrationTests` 與 Lookups 的服務及 Records 測試，0 失敗。
  - 紀錄 (2026-11-19)：`claude-sonnet-xhigh-impl` (t16) 實作。`FeeBackfill` 的 `latestOrder`、`feeValues`、`orderSourceConfigurations` 改 private static 方法，`platformFeeName`、`paymentFeeName` 由多個 static 方法共用而改 `private static let`；`FeeItemRecords` 的 `feeItemInfo`、`decodingError` 改 private static 方法；寫回原處的依新計法調整後完成。`updateFeeItem` 內新增的訂單記錄陣列改名 `orderRecords` (主對話代定，避免與 else 分支的 `records` 同名)。驗證：完整單元測試 (iPhone 17，iOS 26.5) 2407 條通過、0 失敗、1 略過；`spectra-scenario` 標記合計 238。
- [x] 7.11 [after: 7.9] (同檔：7.9 改過 `OrderFeeEntryResolver.swift` 的 enum 本體) 負責：`codex-sol-xhigh-impl` 實作，主對話建置與測試。Core/Domain、Orders 與種子的 local function：
  - `LedgerOrder.merged`：`orderedUnion` 直接寫回兩處，`mergedNotes` (本體 13 行、只呼叫一次) 寫回原處；`weightedRate` 維持 local function。
  - `OrderFeeEntryResolver.applying` 的 `bringingIn` 改成 private static 方法。
  - `OrderWritesFeature.applyCascade`：`normalizedRename` 改成 private 方法；`trimmedName` 改由兩個方法共用後，依條文改成 private 方法或直接寫。
  - 種子：`BLUITestSeedCategoryFilter`、`BLUITestSeedLargeCategoryFilter` 的 `makeOrders` 內的 `makeOrder`，改成 private 方法；`BLUITestSeedOrders.makePhotoOrders` 內的 `makePhotoData` (本體 13 行、只呼叫一次) 寫回原處。
  - 主對話已先完成的使用者決定 (不重做)：種子的 5 個常數改 instance `let`、`BLUITestSeedData.insertLookups` 拆成 private 方法。
  - 驗證：實作者交回前 `swiftc -parse`；主對話建置後跑 `LedgerOrderMergeTests`、`OrderFeeEntryResolverTests`、`OrderWritesFeature` 的測試與 `BLUITestSeed` 開頭的測試，0 失敗。
  - 紀錄 (2026-11-19)：`codex-sol-xhigh-impl` (t1n) 實作；種子的 5 個常數與 `BLUITestSeedData.insertLookups` 拆成 private 方法由主對話先改 (使用者決定)。`trimmedName` 由兩個方法共用而改 private 方法 (t1n 選定)。驗證：完整單元測試 (iPhone 17，iOS 26.5) 2407 條通過、0 失敗、1 略過；`spectra-scenario` 標記合計 238；UI 測試 target 建置成功。
- [x] 7.12 [after: 7.9] (真依賴：7.9 的修正改到同一批測試) 負責：`codex-luna-max-impl` 實作，主對話建置與測試。單元測試：
  - 改 instance `private let`：`LedgerOrderMergeTests.mergeDate`、`PersistedValueShapeTests.shapeChangedComment`、`OrderEditFeaturePaymentMethodTests.paymentMethodCatalog`、`OrderServiceFeeEntriesTests.feeEntries`、`OrderWritesFeatureRequestsTests.other`、`OrderWritesFeatureStoredOrdersTests.originalEntry`／`rewrittenEntry`、`ProjectionWriteBoundaryGuardsTests.minimumProductionFileCount`。
  - 寫回唯一的使用處：`LookupCatalogTests.cardlessFlags`、`OrderWritesFeatureRequestsTests.original` (改成直接引用 `OrderWritesFeatureTestSupport.original`)、`RootFeatureCascadeTests.makeDelegate`、`OrderServicePropertiesToFetchTests.listedProperties`。
  - 依新計法未達門檻、只被一個測試使用，寫回原處：`ToolReadableWidthGuardTests.modifierText` (本體 14 行)、`SchemaShapeGuardTests.literal` (12 行)、`RootFeatureCampaignLoadingTests.suppressCampaignLoadingLookups` (12 行)。
  - `ToolReadableWidthGuardTests.normalized`：同一次結果用兩次的寫區域 `let`，另一處直接寫。
  - `RootFeatureFeeItemTestSupport`：`combinedEntry`、`entriesBeforeMerge` 改 `static func` (`renamedEntry`、`existingEntry` 成為 `entriesBeforeMerge()` 的區域值)，併入 `BuyLedgerTests/Support/RootFeatureTestSupport.swift` 後刪除原檔，呼叫端改成函式呼叫。
  - 驗證：實作者交回前 `swiftc -parse`；主對話跑完整單元測試 0 失敗。
  - 紀錄 (2026-11-19)：`codex-luna-max-impl` (t9) 實作。整檔對齊時另把 `SchemaShapeGuardTests.defaultsSignature` (本體 14 行、只用一次) 寫回原處 (t9 判定)；`RootFeatureFeeItemTestSupport.swift` 刪除，內容併入 `RootFeatureTestSupport`。驗證：完整單元測試 (iPhone 17，iOS 26.5) 2407 條通過、0 失敗、1 略過；`spectra-scenario` 標記合計 238。
- [x] 7.13 [after: 7.9] (同檔：7.9 改過 `BLUITestConfigurationUITests`、`OrderDetailUITests` 與 `OrdersScreen`) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。UI 測試與 Page Object：
  - `BLUITestConfigurationUITests.referenceDate` 改 instance `let`；`dateSectionTitle` 合格不改。
  - `OrderDetailUITests.profitValue` 直接寫回兩處。
  - `MoreDestinationIdentifiers` 的 4 個陣列搬到各自唯一的使用處 (`RootNavigationScreen`、`XCTestCase+PlatformScope`)，再刪除該檔。
  - `OrderSourceEditScreen.nameField` 改成 `nameText` 內的區域 `let`；`OrdersScreen.currentPathProjection` 寫回唯一的使用處。
  - 驗證：實作者交回前 `swiftc -parse`；主對話建置 UI 測試 target，受影響的 UI 類別併入 6.2 的兩台完整回歸。
  - 紀錄 (2026-11-19)：`claude-haiku-max-impl` (t8) 實作，`MoreDestinationIdentifiers.swift` 刪除。t8 提出的 `OrdersScreen.open(in:)` 由 7.18 處理，`moreLayoutDiagnostics` 併入 7.18 的 `XCTestCase+PlatformScope` 改寫。驗證：UI 測試 target 建置成功，`BLUITestConfigurationUITests` 在 iPhone 17 10 條通過、0 失敗；其餘受影響的 UI 類別由 6.2 的兩台完整回歸執行。
- [x] 7.14 [after: 7.10, 7.11, 7.12, 7.13, 7.15, 7.17, 7.18, 7.19, 7.20] (真依賴：審查要看 7.10 至 7.13、7.15 與 7.17 至 7.20 的修正結果) 負責：「角色」中的兩位審查者唯讀審查 (t17 審正式程式碼、t1p 審測試，逐檔逐條做 style 閘門)，主對話同時審查並寫入文件。
  - 審查範圍：7.10 至 7.13、7.15、7.17 至 7.20 與主對話先改的種子，依安裝版 6.0.1。
  - 文件：`.claude/rules/ios-unit-tests.md` 指名「kit 5.1.0 的判斷順序」改成 6.0.0；`.claude/rules/ios-ui-tests.md` 的 `open(in:)` 規定與 `RootNavigationScreen.goTo*` 的說明依 7.18 改寫；依根目錄 `CLAUDE.md` 的文件同步鐵則逐列比對 `git status --short`。
  - 驗證：審查發現修正後主對話跑完整單元測試 0 失敗；兩台完整 UI 回歸由 6.2 執行。
  - 紀錄 (2026-11-20)：t17 (`opus-xhigh-reviewer`，正式碼 55 檔) 與 t1p (`fable-arch-reviewer`，測試 140 檔) 依安裝版 6.1.0 唯讀審查並逐檔做 style 閘門；主對話比對審查前後的檔案雜湊與 `git status`，兩位都沒有改檔。沒有行為錯誤；必修 208 處 (7.10 至 7.20 引入或改到的 106 處、改到的檔內既有寫法 102 處)，另有 7.20 引入的效能問題 (訂單收尾 `Reduce` 每個 action 都重新指派 `notice`)；判斷不明 15 項送 kit 維護 session。修正見 7.21 (**使用者 2026-11-20 決定全部修**)。文件：`.claude/rules/ios-ui-tests.md` 改成 instance `open()`、`.claude/rules/ios-unit-tests.md` 去掉 kit 版號、`.claude/rules/ios-navigation.md` 的通知段落依 7.19、7.20 改寫 (使用者決定只補「會不會卡住取決於時機」的理由，不記事件)。
- [x] 7.15 [after: 7.9] (真依賴：7.9 的修正改到同一批檔案) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「依新計法另掃的單次 helper」，正式程式碼中只被呼叫一次、本體未達 15 行的 private 方法寫回原處：
  - `OrderFeeEntry` 的 `unroundedAmount`、`rateBaseAmount` 寫回 `amount(on:)`。
  - `LookupNameEditorSheet` 的 `discardChanges`、`cancelEditing` 寫回各自的 `Button` action。
  - `MoreView.accessibilityRow`、`OrdersListQuery.isAllFilteredSelected` 寫回唯一的使用處。
  - `OrdersFeature.applyWriteResult` 寫回 `case .writes`，或拆成 `case .writes(.delegate(let result))` 與 `case .writes: return .none`。
  - `OrderService` 的 `createOrder`、`saveOrder`、`fetchOrderPhotos`、`saveOrderPersistingPhotos`、`removeOrder` 寫回 `liveValue` 各自的 closure；寫回後重複的「依 id 取既有記錄」抽成共用的 private static 方法。
  - 驗證：實作者交回前 `swiftc -parse`；主對話建置後跑 `OrderFeeEntryAmountTests`、`OrderService` 與 `OrdersFeature` 的測試，0 失敗。
  - 紀錄 (2026-11-19)：`claude-sonnet-xhigh-impl` (t16) 實作。`OrdersFeature.applyWriteResult` 拆成 `case .writes(.delegate(let result))` 與 `case .writes: return .none` (t16 選定)；`OrderService` 依整檔對齊另把 `mergeOrders` (本體 9 行、只用一次) 寫回 (t16 判定)，新增共用的 `fetchRecord(id:in:)`。主對話另改 `OrderListSnapshotSourceScanTests`：參數清單寫死 `static func isAllFilteredSelected(`，helper 寫回後拿掉該參數，測試改成只檢查 `dateSections` 的 `dateSections_日期分組_不再次篩選`；檔內 3 個 `private static` helper 改 instance 方法，`source`、`body` 改名 `strippedSource`、`declarationBody` (區域變數同名會遮蔽)。驗證：完整單元測試 (iPhone 17，iOS 26.5) 2407 條通過、0 失敗、1 略過；`spectra-scenario` 標記合計 238。
- [x] 7.16 [after: 7.9] (真依賴：7.9 的修正改到同一批檔案) 負責：「角色」中的架構審查者 (`fable-arch-reviewer` t1p) 唯讀確認，主對話審閱。在 7.17 動手前確認 5 個 Feature 的通知流程：沒有通知需要和 sheet 同時存在；通知 alert 顯示期間的新通知會進佇列；每個通知由哪個 `.sheet`／`.fullScreenCover` 的 `onDismiss` 釋出。產出 7.17 的改寫對照 (State、Action、`core`、View 與受影響的測試)。
  - 紀錄 (2026-11-19)：`fable-arch-reviewer` (t1p) 唯讀確認 (未 build、未實測)。結論：通知不需要和 sheet 同時存在；sheet 開著時到達的 3 種通知可暫存到該 sheet 的 `onDismiss`；確認框之後的通知沒有 `onDismiss` 可等，且 `.claude/rules/ios-navigation.md` 記錄了兩種 alert 接 alert 的失敗。主對話把缺口送 kit 維護 session，kit 改為 6.0.1 保留獨立 notice。另發現主檔四個取消表單時未標記「表單關閉中」的漏洞 (納入 7.19)，以及 5 個直接 `@Presents` alert 的 Feature (納入 7.17，使用者決定)。
- [x] 7.17 [after: 7.16] (真依賴：改寫依 7.16 的流程確認) 負責：`codex-sol-xhigh-impl` 實作，主對話建置與測試。直接以 `@Presents` 持有一個 `AlertState` 的 7 個 Feature 改用只有 alert case 的 `Destination`，建構方法搬進 `Destination.State` 的 `static func ... -> Self`：`FeeItemEditFormFeature`、`OrderSourceEditFormFeature` (design 的 kit 三項之一)，以及 `CampaignEditFeature`、`OrderEditFeature`、`OrderCategoryPickerFeature`、`OrderFilterFeature`、`OrderMergeFeature` (7.16 另外發現，**使用者 2026-11-19 決定一併修**)。
  - `FeeItemEditFormFeature` 的 `submitNew`、`confirmMerge` 依新計法寫回 `submit(state:)`。
  - 各自的 View 改綁 `destination` 的 alert；受影響的 Feature 測試依新的 action 改寫，預期值與 `spectra-scenario` 標記保留。
  - 驗證：實作者交回前 `swiftc -parse`；主對話建置後跑這 7 個 Feature 與其父層的測試 0 失敗。
  - 紀錄 (2026-11-19)：`codex-sol-xhigh-impl` (t1n) 實作，另改了派工單外、直接引用舊 Alert 型別的 `CampaignFeatureTestSupport`、`OrderCategoryPickerFeatureTestSupport`、`OrdersFeatureTestSupport` (不改無法編譯，主對話接受)。主對話修正建置錯誤兩處：`CampaignEditFeature.Destination.Action` 補 `Equatable` (外層 `Action` 宣告了 `Equatable`)；`CampaignFeatureTestSupport` 新增的 `static func discardAlert()` 與既有的 `static var discardAlert` 同名，刪除後者 (呼叫端都用函式)。驗證：完整單元測試 (iPhone 17，iOS 26.5) 2407 條通過、0 失敗、1 略過；`spectra-scenario` 標記合計 238。
- [x] 7.19 [after: 7.16, 7.17] (真依賴：依 7.16 的流程確認；同檔：開團與主檔管理的測試) 負責：`codex-sol-xhigh-impl` 實作，主對話建置與測試。kit 依 7.16 回報的缺口改為 6.0.1 (2026-11-19 發布)：等目前目的地關閉後才顯示的通知，保留與 `destination` 分開的 `@Presents var notice` (單一 `destination` 的唯一例外)；sheet 之後的通知等 `onDismiss` 的 view action，確認框之後的由收尾 `Reduce` 在 `destination` 清空後設定。`FeeItemManagementFeature`、`OrderSourceManagementFeature`、`PaymentMethodManagementFeature`、`LookupManagementFeature`、`CampaignPresentationFeature` 依安裝版 6.0.1 調整：
  - `body`：`.ifLet(\.$notice, action: \.notice)` 改接在 `Reduce(core)` 這一側 (在 `.ifLet(\.$destination, ...)` 之後)，收尾 `Reduce` 排最後；View 的通知綁定依 kit 寫法。
  - 4 個主檔管理 Feature 補上使用者取消表單時標記「表單關閉中」(比照開團的 `markFormClosing`)；`formSheetDismissed` 只在 `destination` 為空時釋出暫存。`PaymentMethodManagementFeature.presentDestination` 依新計法寫回原處。
  - **實測「通知顯示中又到達新通知」** (使用者 2026-11-19 決定在本 change 做，kit 6.0.1 暫不規定、等實測)：在 `LookupManagementUITests` 補一條 UI 測試，必要時新增延遲失敗的測試注入；兩台的結果回報 kit 維護 session。
    - iPhone 實測 (iOS 26.5)：第二則送達後畫面仍是第一則，關閉後第二則不出現，之後確認框正常。kit 據此定為 6.1.0 (使用者在 kit 維護 session 定案)：通知顯示中又到達新通知時，`notice` 維持目前這則，新通知直接丟棄 (需要追蹤時記 log)，不取代也不暫存。
    - 依 6.1.0，5 個 Feature 的通知佇列在 `notice` 不為 `nil` 時丟棄新通知；單元測試 `present_沒有目的地且提示顯示中_直接取代原提示` 這類記錄舊行為的測試依新規則改寫；UI 測試改成預期「仍顯示第一則、關閉後不再出現第二則，之後確認框正常」。
  - 驗證：實作者交回前 `swiftc -parse`；主對話跑主檔管理與開團的單元測試 0 失敗，主檔管理與開團的 UI 測試兩台各 0 失敗。
  - 紀錄 (2026-11-20)：`codex-sol-xhigh-impl` (t1n) 實作兩輪 (6.0.1 的接線與取消表單漏洞；6.1.0 的丟棄規則)。取消表單的 4 條新測試與丟棄規則的改寫測試，t1n 依舊實作分支推論會失敗，沒有實際取得變更前的失敗紀錄。實測「通知顯示中又到達新通知」：iPhone 17 (iOS 26.5) 與 iPad Air 11-inch (M4) (iPadOS 27.2) 都是畫面維持第一則、關閉後第二則不出現、之後確認框正常，結果回報 kit 維護 session 後定為 6.1.0 的丟棄規則 (使用者在 kit 定案)。主對話依此改寫 UI 測試的預期由 7.19b 完成。驗證：完整單元測試 2414 條通過、0 失敗；通知相關的 10 個 UI 類別 iPhone 55 條、iPad 51 條加 4 條略過，0 失敗。
- [x] 7.20 [after: 7.17] (同檔：7.17 改過 `OrdersFeatureEditFieldsTests` 等訂單測試) 負責：`codex-sol-xhigh-impl` 實作 (7.19 之後接手)，主對話建置與測試。依 kit 6.0.1，`OrdersPresentationFeature` 把延後顯示的通知存進同一個 `destination` (`OrdersPresentationQueue.present`)，違反「延後顯示的通知放進 destination」，確認框之後的部分也是專案實測會卡住的寫法 (**使用者 2026-11-19 決定在本 change 修，先補 UI 測試**)：
  - 先補 UI 測試「訂單刪除失敗提示關閉後再刪除_確認框仍可開啟」(比照 `CampaignDetailUITests` 的同名情境)，必要時新增訂單刪除失敗的測試注入；主對話在兩台跑一次，記錄修正前的結果。
    - 修正前結果 (2026-11-20，主對話)：iPhone 17 (iOS 26.5) 通過，通知出現、關閉後再刪除確認框正常，專案規則記錄的卡住在此流程沒有重現；依 6.0.1 仍屬「延後顯示的通知放進 destination」，照樣修正。
  - 再把通知改成獨立的 `@Presents var notice`：sheet (edit、merge、aiSummary) 之後的維持由 `formSheetDismissed` 釋出，確認框之後的由收尾 `Reduce` 在 `destination` 清空後設定；通知顯示中又到達的新通知依 6.1.0 丟棄；`.claude/rules/ios-navigation.md` 的訂單段落跟著改寫。
  - 驗證：實作者交回前 `swiftc -parse`；主對話跑訂單的單元測試 0 失敗，新 UI 測試與訂單的 UI 測試兩台各 0 失敗。
  - 紀錄 (2026-11-20)：`codex-sol-xhigh-impl` (t1n) 分兩階段實作；第二階段另經主對話同意改 `OrdersContainerPlan+Writes.swift`、`OrdersWriteOutcome.swift`、`OrdersContainerPlan+Requests.swift`、`RootFeatureLookupCatalogAdditionsTests.swift`。主對話修正建置錯誤：`OrdersFeature.forwardPresentation` 的 switch 補 `.notice`。修正前結果 iPad Air 11-inch (M4) 同樣通過。驗證：同 7.19。
- [x] 7.18 [after: 7.13] (同檔：7.13 改過 `RootNavigationScreen`、`XCTestCase+PlatformScope` 與 `OrdersScreen`) 負責：`codex-luna-max-impl` 實作，主對話建置與測試。依 design 的 kit 三項之三：
  - 9 個 Screen 的 `static func open(in:)` 改成 init 只保存 `app`、instance 方法 `open(file:line:)`，198 處呼叫跟著改。
  - `XCTestCase+PlatformScope`：`foregroundOrdersListFrame`、`foregroundCampaignListFrame` 合併成一個帶列前綴與空狀態 identifier 參數的共用方法；「依序找第一個可互動錨點」與詳情框的共同段落抽成共用方法；其餘只用一次、未達 15 行的 (`foregroundMoreDetailFrame`、`moreLayoutDiagnostics` 等) 寫回原處或改用共用方法。
  - 驗證：實作者交回前 `swiftc -parse`；主對話建置 UI 測試 target，兩台完整 UI 回歸由 6.2 執行。
  - 紀錄 (2026-11-19)：`codex-luna-max-impl` (t9) 實作。9 個 Screen 改 instance `open(file:line:)`，呼叫 226 處 (含 `LookupManagementScreen` 的 28 處)、69 個測試檔；`XCTestCase+PlatformScope` 合併為 `foregroundListFrame(in:rowPrefix:emptyStateIdentifier:)` 與 `foregroundAnchorFrame(for:in:)`；整檔對齊時把 UI 測試的 `static` 固定資料改成區域 `let` 或 instance `private let` (t9 判定)。`.claude/rules/ios-ui-tests.md` 的改寫建議交 7.14 寫入。驗證：`grep -rn "\.open(in:" apps/ios/BuyLedgerUITests` 為 0；UI 測試 target 建置成功，`BLUITestConfigurationUITests` 在 iPhone 17 10 條通過、0 失敗；完整 UI 回歸由 6.2 執行。
- [x] 7.21 [after: 7.14] (真依賴：修正 7.14 的審查發現) 負責：`codex-sol-xhigh-impl`、`claude-sonnet-xhigh-impl`、`codex-luna-max-impl`、`claude-haiku-max-impl` 分四包實作 (主對話代選，改的檔不重疊)，主對話建置與測試。**使用者 2026-11-20 決定**：7.14 的必修 208 處全部修，另修效能問題；`OrderEditOperations` 併回 `OrderEditFeature.core`；三處為測試放寬存取的接縫 (`OrderService` 的 `consumedOrderFetcher`、`OrdersView.usesRegularList`、`OrdersFeature.State.makeMergeConfirmation`) 收窄並改寫測試。判斷不明的 15 項等 kit 定案，定案前不改。
  - 效能：`OrdersPresentationFeature` 與 `CampaignPresentationFeature` 只在有要釋出的通知時才指派 `notice`。
  - 驗證：實作者交回前 `swiftc -parse`；主對話建置後跑完整單元測試 0 失敗；UI 測試由 6.2 的兩台完整回歸執行。
  - 紀錄 (2026-11-20)：四包實作 (主對話代選分工)：t1n 訂單編輯與呈現 (效能、`OrderEditOperations` 併回 core、`makeMergeConfirmation` 寫回、`mergeSourceIDs` 改 `let`)；t16 主檔管理、開團與更多 (抽出的方法改名 `presentPendingAfterFormSheetDismissal(state:)` 由主對話代定)；t9 App 測試設定、Core、`OrderService` 與訂單清單畫面；t8 UI 測試與 Page Object。t9 為保留 `PersistenceError` 把合併的照片讀取由並行改為依序 (t9 判定，本機讀取)；S1 改用既有寫入失敗注入驗證，「讀取被合併訂單時失敗」不再有直接測試 (t9 報告，主對話接受)；S2 刪除 `OrdersViewLayoutTests`，版面由 `OrdersAdaptiveLayoutUITests` 涵蓋。主對話修正建置與測試錯誤 6 處：`OrderEditFeature` 補 `import SwiftUI`、`OrderMergeFeature.candidateSections` 補 `return`、`RootFeatureTestSupport` 的重複宣告、4 個測試檔的 `OrderDraft(currentDate:)` 改 `OrderDraft(original: nil, currentDate:)`、`OrdersFeatureAISummaryProjectionTests` 補 `import Foundation`、`OrdersFeatureMergeSaveTests.presentation_合併草稿按下取消_詢問是否捨棄` 的 Given 改回「建立後再改草稿」(t1n 改寫時把變更放進預填，表單不算 dirty)。驗證：完整單元測試 2410 條通過、0 失敗、1 略過 (刪除 4 條)；`spectra-scenario` 標記 238；`spectra coverage` 0 條 missing；UI 由 6.2 執行。
- [x] 7.22 [after: 6.2] (真依賴：修正 6.2 之後 `/spectra-verify` 的發現) 負責：主對話實作，`opus-xhigh-reviewer` (t17) 唯讀審查。依 2026-11-20 `/spectra-verify` 的 1 個 Warning 與 3 個建議修正 (使用者先前指示 verify 的發現在本 change 修)：費用項目表單補兩條與 spec 同方向的合併拒絕測試 (既有名稱那筆被引用)，「iOS swipe-to-delete is retained」補費用項目與訂單來源的滑動刪除與編輯驗證，proposal 的 Impact 拿掉沒有改動的 `PaymentMethodRecord.swift`。驗證：完整單元測試 0 失敗；兩台先跑硬體鍵盤前提再跑 `LookupManagementUITests` 0 失敗；`spectra coverage` 沒有缺測試的情境。
  - 紀錄 (2026-11-20，主對話)：
    - Warning (`OrderService.mergeOrders` 交易內兩處讀取失敗時包成 `.storage` 的 `catch` 沒有測試)：**使用者決定在 design 記為排除**，寫進 design「合併時讀取被合併訂單失敗的錯誤轉換不另寫測試」。
    - 建議 1：`FeeItemEditFormFeatureTests` 的兩條原測試是「被改名那筆被引用」，與 spec 兩個情境 (既有名稱那筆被引用) 方向相反。新增 `saveButtonTapped_改名撞到被引用且算法不同的既有名稱_拒絕合併且不出確認框()` (固定金額「平台費」改名為被蝦皮引用的比例「平台手續費」) 與 `saveButtonTapped_改名撞到被引用的既有名稱並改算法_拒絕合併且不出確認框()` (比例「平台費」改名並改固定金額)，兩個 `spectra-scenario` 標記移到新測試；原測試保留 (涵蓋被改名那筆被引用的分支)，第一條的 doc 改寫指明被引用的是被改名的「平台手續費」。
    - 建議 2：滑動刪除只有商品類別有 UI 測試。主對話代定：`LookupManagementUITests` 新增 `testConfirmDelete_確認刪除費用項目_清單移除該名稱` (刪「包材費」) 與 `testConfirmDelete_確認刪除訂單來源_清單移除該名稱` (刪「代購社團」)；經滑動「編輯」開表單的 `FeeItemEditUITests`、`OrderSourceEditUITests` 各一條與付款方式的 `LookupManagementInputFocusUITests.testTapLeftToFocus_既有付款方式接續輸入_新增文字接在尾端` 補標記。付款方式的滑動刪除不另補 (刪除鈕由共用的 `LookupItemList` 對所有種類產生，付款方式管理不是本 change 新增)。
    - 建議 3：proposal 的 Impact 拿掉 `PaymentMethodRecord.swift` (對 HEAD 沒有變更，V17 凍結副本在 `BuyLedgerSchema.swift`)。
    - 審查：`opus-xhigh-reviewer` (t17) 唯讀審查，必修 0、建議 3 (主對話全部採用：被改名那筆改用固定金額「平台費」逐字對應 spec、補上述滑動刪除測試、design 對替身注入時機的描述改精確)。判斷不明 1 項是既有寫法：`FeeItemEditFormFeatureTests` 的 `catalog`、`mergeConfirmation`、`discardConfirmation` 是 private computed property，kit 只規定 instance `private let` 與 `private func`，併入待 kit 定案的清單 (共 16 項)。審查前後未再改動的 3 檔雜湊一致、`git status --short` 不變。
    - 驗證：完整單元測試 (iPhone 17，iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 2412 條通過、0 失敗、1 條略過 (多出的 2 條是新表單測試，log 確認執行)。iPhone 17 與 iPad Air 11-inch (M4) (`87D1F7D3-6EF8-4872-A56B-55EBC3D39160`) 各先跑 `OrderEditKeyboardDismissUITests` 2 條通過，再跑 `LookupManagementUITests` 19 條通過、0 失敗 (兩條新測試在兩台都有執行)。其餘 UI 測試檔只加註解，沿用 6.2 的結果。`spectra coverage`：82 個有測試、5 個排除、0 個遺漏；`spectra-scenario` 標記 243 個。
- [x] 7.23 [after: 7.22] (真依賴：修正 7.22 之後 `/spectra-review` 的發現) 負責：`claude-sonnet-xhigh-impl` 做第一項、`codex-sol-xhigh-impl` 做第三項、主對話做第二項與字串 (主對話代選，改的檔不重疊)，主對話建置與測試。依 2026-11-20 `/spectra-review` 的 3 個建議修正 (使用者先前指示 review 的發現在本 change 修)：
  - 一、`OrderSourceRecords.updateOrderSource` 只改名稱相符的第一筆記錄：資料表沒有唯一性約束，同名的其餘記錄會以舊名稱或舊設定留下。改成名稱相符的每一筆都套用改名與設定 (名稱不變、改名、合併三條分支)；同檔 `addAcceptedPaymentMethod` 同根因，一併改成每一筆都加入。
  - 二、`FeeItemRejection.message` 把比例超出範圍對到寫入失敗的「請再試一次」文字，服務端拒絕時通知會叫使用者重試不合法的值。改用不含百分比數字的專屬文字 `orders.lookup.message.feeItemRateInvalid` (通知在 reducer 組成，拿不到 App 語言來格式化百分比；表單仍經 `localizedMessage(locale:)` 顯示帶範圍的文字)。
  - 三、`FeeItemRecords.updateFeeItem` 改寫訂單時只預先讀 `feeEntries`，`toDomain` 會逐筆延遲載入其餘欄位，且 `apply` 整列寫回。訂單除照片外的讀取清單抽成 `OrderRecord` 上的共用常數，`OrderService.fetchOrders` 與這裡共用；寫回只設費用清單。行為不變。
  - 驗證：第一、二項先寫失敗的測試並由主對話確認轉紅；全部完成後完整單元測試 0 失敗，`OrderServicePropertiesToFetchTests` 改為守共用常數。
  - 紀錄 (2026-11-20，主對話)：
    - 分工 (主對話代選)：第一項 `claude-sonnet-xhigh-impl` (t16)，第三項 `codex-sol-xhigh-impl` (t1n)，第二項與字串主對話。
    - 第一項 (t16 分三階段)：`updateOrderSource` 三條分支都處理名稱相符的每一筆 (一筆都沒有時新建)，合併基準仍取 newName 第一筆；t16 回報 `addAcceptedPaymentMethod` 同樣只處理第一筆，**主對話決定在本任務一併修**。可達狀態下同名記錄的設定一致 (V18 回填與之後的寫入都逐筆套同一結果)，合併基準不固定不構成缺陷 (t17 判定)。採「每一筆都套用」而不是 review 建議的「其餘刪除」(主對話代定：不刪資料)。`FeeItemRecords.updateFeeItem` 只有改名未撞名的分支逐筆，費用項目目前沒有產生同名記錄的路徑 (`addFeeItem` 擋同名，回填排除已有名稱)，不對齊。
    - 第二項：`FeeItemRejection.message` 的比例超出範圍改用新字串 `orders.lookup.message.feeItemRateInvalid` (中「比例超出可設定的範圍」、英「The rate is outside the allowed range.」，主對話撰寫)，doc 改寫為通知與表單共用、表單帶範圍的文字見 `localizedMessage(locale:)`。
    - 第三項 (t1n)：`OrderRecord.propertiesToFetchExcludingPhotos` (extension 內的 `static var` computed) 與 `replaceFeeEntries(with:)`；`OrderService.fetchOrders` 與 `FeeItemRecords.updateFeeItem` 改用，寫回只設費用清單；`OrderServicePropertiesToFetchTests` 改守共用清單，並斷言 `FeeItemRecords` 不再自行列清單、`OrderService` 只剩讀照片的 `[\.photos]`。`.claude/rules/ios-data-layer.md` 對應條目由主對話改寫。
    - RED (iPhone 17)：第一項 3 條、第二項 1 條在斷言上失敗 (第一次執行時 Cascade 測試檔缺 `import SwiftData` 編譯失敗，主對話補上後重跑，不算 RED)；`addAcceptedPaymentMethod` 2 條另一輪在斷言上失敗。實作後 6 條全部轉綠。
    - 第一次完整單元測試 1 條失敗：`addAcceptedPaymentMethod_兩筆同名記錄其中一筆已接受_不重複加入且另一筆補上()` 把交易內讀出的目錄與新 context 讀回的目錄整份比對，兩筆同名記錄的讀取順序不固定；主對話改成兩邊各自以 `count` 加 `contains` 比對。
    - 審查：`opus-xhigh-reviewer` (t17) 唯讀審查，正確性沒有問題；必修 3 項都是未達斷行條件卻拆成多行 (`OrderServicePropertiesToFetchTests` 6 處、新測試 1 處、`OrderService.mergeOrders` 呼叫 1 處，後者屬整檔對齊)，主對話修正。建議 4 項主對話全部採用：`updateOrderSource` 兩段重複抽成 private `overwriteRecords(named:with:in:)` (`insertRecord` 寫回後刪除)、本任務描述改精確、`message` 的 doc 改寫、守門的否定斷言改成不依賴空白。判斷不明 1 項：共用清單寫成 extension 內的 `static var` computed，kit 對 `@Model` 的 `static let` 指示是放在型別本體，本 change 不動 `@Model` 本體 (避免改到 SwiftData 指紋的風險)，程式維持，併入待 kit 定案的清單 (共 17 項)。審查期間 11 檔雜湊一致、`git status --short` 不變。
    - 驗證：完整單元測試 (iPhone 17，iOS 26.5，`CBE3AABB-FFBF-4F91-AFF9-5DD283DDB410`) 2418 條通過、0 失敗、1 條略過 (多出的 6 條是新測試，log 確認執行)；`Code=1560` 0 行。只改服務層與單元測試，不涉及 UI，沿用 6.2 與 7.22 的 UI 結果。
