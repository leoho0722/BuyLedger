## Why

自訂費用項目拆成四個依序串接的 change，本 change 是最後一段 (前置為 `03-order-quote-fee-entries`)。03 改用新公式後，三種運費一律計入成本，付款方式的貨到付款旗標不再影響任何計算；訂單的三個舊費率欄位也已由費用清單取代，只剩測試、預覽與遷移還在寫入它們。留著不移除，使用者會看到沒有作用的開關，之後的程式也可能誤讀舊欄位。

## What Changes

- **BREAKING** 移除付款方式的貨到付款旗標：付款方式編輯畫面、選擇器內嵌的編輯器與主檔列不再有這個開關或徽章，回溯重算也不再處理它。
- **BREAKING** SwiftData schema 升到 V19，移除訂單的 `cardFeeRate`、`platformFeeRate`、`paymentFeeRate`、`isCashOnDelivery` 與付款方式的 `isCashOnDelivery`。V18 → V19 用自訂階段：store 若還沒有任何費用項目 (V17 → V18 的回填沒做完)，先重跑同一份回填再移除欄位，費率不會遺失。
- 測試、預覽與 UI 測試種子資料不再傳入舊費率與貨到付款旗標；`LedgerOrder.feeEntries` 改成沒有預設值的 `let`，由編譯器確認每個建構點都明確給了費用清單。
- UI 測試移除貨到付款開關的操作方法與 identifier。
- 文件同步、完整回歸 (含以 V17 的 store 實測升級到 V19) 與最終審查。

## Capabilities

### New Capabilities

(無)

### Modified Capabilities

- `lookup-management`: 付款方式編輯畫面不再提供貨到付款旗標，主檔操作失敗範例改用銀行匯款旗標
- `schema-migration-plan`: V18 → V19 移除被取代的舊欄位，並補救沒做完的回填
- `ui-test-launch-harness`: UI 測試種子資料的付款方式不再帶貨到付款旗標
- `ui-test-element-identity`: 以 identifier 讀取付款方式分類的範例改用銀行匯款分類

## Impact

- Affected specs: `lookup-management`、`schema-migration-plan`、`ui-test-launch-harness`、`ui-test-element-identity` (修改)
- Affected code:
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift、apps/ios/BuyLedger/Core/Domain/PaymentMethodInfo.swift、apps/ios/BuyLedger/Core/Domain/PaymentMethodFlags.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift、apps/ios/BuyLedger/Core/Persistence/Database/PersistenceContainer.swift、apps/ios/BuyLedger/Core/Persistence/Records/OrderRecord.swift、apps/ios/BuyLedger/Core/Persistence/Records/PaymentMethodRecord.swift
  - apps/ios/BuyLedger/Features/Lookups/ (付款方式編輯表單、主檔列、回溯重算)、apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/ (`OrderEditPickerDestination`)
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Forms/PaymentMethodEditorSheet.swift、apps/ios/BuyLedger/Shared/DesignSystem/Components/Pickers/OptionPickerSheet.swift
  - apps/ios/BuyLedger/App/Testing/Seed/、apps/ios/BuyLedgerAccessibilityIDs/、apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedgerTests/ (含 apps/ios/BuyLedgerTests/Fixtures/LedgerOrder+Fixture.swift、Support/、SchemaMigrationTests.swift、SchemaShapeGuardTests.swift) 與 apps/ios/BuyLedgerUITests/Screens/Shared/PaymentMethodEditorScreen.swift
  - apps/ios/CLAUDE.md、.claude/rules/、apps/ios/README.md
- 資料：既有 store 升級到 V19 後，舊費率與貨到付款旗標的資料被移除；費用清單在 V18 已承接費率，獲利不變。
