## Summary

自訂費用項目拆成四個 change，本 change 是第一段：在不改變任何行為的前提下，先收斂訂單重建、付款方式旗標與合併草稿，把主檔服務與管理 Feature 拆成各自的分工，並替保留的 schema 版本加上形狀守門，讓後續三段只需要「加東西」。

## Motivation

- **訂單欄位逐處攤開**：production 有 11 處以 memberwise init 逐欄建構 `LedgerOrder` (2026-11-17 在 `60a929a7` 以 `grep -rn 'LedgerOrder(' apps/ios/BuyLedger` 實測，不含 `LedgerOrder+Samples.swift`、UI 測試種子與 Preview fixture)。`02-fee-items-and-lookups` 會新增帶預設值的 `feeEntries`，漏傳的建構點會把費用清單靜默清空，所以要先收斂成一個「未指定就沿用原值」的重建輔助。
- **旗標逐欄傳遞**：付款方式的三個布林逐欄傳遞，production 有 29 個檔案、76 處以 `isCashOnDelivery:` 標籤宣告或傳遞 (同日以 `grep -rnE 'isCashOnDelivery:' apps/ios/BuyLedger` 實測)。之後移除貨到付款旗標時，每一處都要改。
- **合併草稿另一套對映**：`OrderMerge.Draft` 逐欄複製到編輯草稿，等於另一份訂單對映。之後加入費用清單時，這份對映也得同步加。
- **主檔兩處寫入**：`LookupService` 一個檔案包辦四種主檔，共用的 `LookupManagementFeature` 以 `LookupKind` 分流四種主檔。之後訂單來源與費用項目要帶設定、各自有表單與撞名規則，現有結構會讓分流擴散到每一個操作。主檔目錄目前逐種類各讀一次，寫入後由記憶體側逐項更新，之後跨種類的連動 (例如刪除付款方式時要同步訂單來源的接受清單) 都得在記憶體再寫一份。
- **歷史版本沒有形狀守門**：`02-fee-items-and-lookups` 要把 V17 凍結成 shadow，但 V15、V16 的 `OrderRecord` shadow 仍以 `init(order: LedgerOrder)` 讀 domain 型別。`SchemaMigrationTests` 只證明 store 開得起來，凍結時漏抄 `#Index` 或 `@Attribute(originalName:)` 也會全綠。

## Proposed Solution

- 訂單重建收斂成一個重建輔助；三個付款方式旗標以 `PaymentMethodFlags` 整體傳遞；合併改成回傳訂單值，再走 `OrderDraft(original:)` 同一條對映。
- `LookupService` 的讀寫實作依主檔種類搬到三個輔助型別 (無 case enum，只放 static func)，再把讀取改成單次讀出完整目錄，並讓每一筆寫入在同一筆交易結尾回傳完整目錄。
- 付款方式與訂單來源的管理從共用的 `LookupManagementFeature` 拆成各自的 Feature；共用 Feature 只剩商品類別與對帳狀態，以窄型別保證建不出其他種類。
- V15、V16 的 `OrderRecord` shadow 改以原始值建立，`PaymentMethodRecord`、`OrderSourceRecord` 凍結成 V15、V16 的 shadow，並新增逐版比對屬性、索引、屬性選項與指紋字面值的形狀守門。

以上都不改變使用者看得到的行為，以既有測試全綠、snapshot 無差異與兩台模擬器的 UI 測試驗證。

## Impact

- Affected specs: `lookup-management` (管理寫入改由各自的 Feature、單次讀取與寫入回傳完整目錄、共用管理 Feature 只接受兩種主檔)、`order-merge` (合併草稿不再帶沒有讀取者的貨到付款旗標)、`schema-migration-plan` (保留版本的形狀以測試鎖住)
- Affected code:
  - Modified:
    - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift、apps/ios/BuyLedger/Core/Domain/OrderMerge.swift、apps/ios/BuyLedger/Core/Domain/PaymentMethodFlags.swift、apps/ios/BuyLedger/Core/Domain/PaymentMethodInfo.swift
    - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift、apps/ios/BuyLedger/Core/Persistence/Records/PaymentMethodRecord.swift
    - apps/ios/BuyLedger/Features/Orders/Domain/LedgerOrder+OrderMutation.swift、apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/ (OrderEditFeature、Models/OrderDraft+WriteResult.swift、Operations/OrderEditOptionNormalizer.swift)、apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrdersListQuery.swift、apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersMergeFlowOperations.swift
    - apps/ios/BuyLedger/Features/Lookups/Data/LookupService.swift、apps/ios/BuyLedger/Features/Lookups/Domain/、apps/ios/BuyLedger/Features/Lookups/Presentation/ (Root、LookupCatalog、LookupAddForm、PaymentMethodEditForm、PaymentMethodCorrection)
    - apps/ios/BuyLedger/Features/More/Presentation/Root/、apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
    - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData.swift、apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestLookupOverrides.swift
    - apps/ios/BuyLedgerTests/Features/Lookups/、apps/ios/BuyLedgerTests/Features/App/、apps/ios/BuyLedgerTests/Features/More/、apps/ios/BuyLedgerTests/Features/Orders/、apps/ios/BuyLedgerTests/Core/Domain/OrderMergeTests.swift、apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift、apps/ios/BuyLedgerTests/SnapshotTests/SnapshotLookupsTests.swift、apps/ios/BuyLedgerTests/Support/RootFeatureTestSupport.swift
    - .claude/rules/ios-data-layer.md
    - .claude/rules/ios-navigation.md
    - apps/ios/CLAUDE.md
    - apps/ios/README.md
  - New:
    - apps/ios/BuyLedger/Features/Lookups/Data/LookupRecordDispatch.swift、apps/ios/BuyLedger/Features/Lookups/Data/NameLookupRecords.swift、apps/ios/BuyLedger/Features/Lookups/Data/PaymentMethodRecords.swift
    - apps/ios/BuyLedger/Features/Lookups/Presentation/ 下付款方式與訂單來源各自的管理 Feature
    - apps/ios/BuyLedgerTests/Core/Persistence/SchemaShapeGuardTests.swift
  - Removed: 無 (原有的 `LookupManagementFeature` 保留，改為只管商品類別與對帳狀態)
