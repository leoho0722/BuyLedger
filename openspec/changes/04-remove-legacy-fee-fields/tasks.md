自訂費用項目拆分的最後一段 (共四段，見 design「Context」)，由 `custom-fee-items` 改名而來。**前置**：`03-order-quote-fee-entries` 已 archive；開始前主對話以 `git log` 確認，並重新確認 design「Context」列出的前提仍成立。工作分支沿用 `features/custom-fee-items`。本 change 與 `02-fee-items-and-lookups`、`03-order-quote-fee-entries` 一起發版，中間不出 TestFlight。各任務標「原 x.y」的是它在 `custom-fee-items` 2026-11-17 版 tasks 的編號。

**已移出的任務** (2026-11-17 依使用者「拆成四個」的決定移到其他 change，不是取消，也沒有完成；決策見 design「拆成四個依序串接的 change」)：

- 移到 `01-fee-prep-refactor`：原 1.1 至 1.7、2.1。
- 移到 `02-fee-items-and-lookups`：原 2.2 至 2.6、3.1 至 3.4、4.1、4.2，原 8.6 的費用項目與訂單來源種子，以及原 9.1 的主檔管理 UI 測試。
- 移到 `03-order-quote-fee-entries`：原 5.1 至 5.3、6.1、6.2、7.1、7.2，原 9.1 的訂單編輯 UI 測試與既有 UI 測試改寫，以及原 9.2。

平行組與分工 (依 2026-11-17 `hc ls`，實作者與審查者由主對話代選；派工前以 `hc ls` 依角色重新對應，不在時改派並記錄)：

- **角色**
  - 實作者：`claude-haiku-max-impl` (t8)、`claude-sonnet-xhigh-impl` (t16)；Codex 終端 `codex-luna-max-impl` (t9)、`codex-sol-xhigh-impl` (t1n) 可接其中一位不在時的任務。
  - 審查者：`hc ls` 標示為 reviewer 的終端 (11/17 為 t17、t1p)，一位審正確性並逐檔逐條做 style 閘門，一位審架構；沒有時改用 `opus-xhigh-reviewer` 與 `fable-arch-reviewer` 子代理。兩者都沒有參與本 change 的實作。
- **組 A (移除貨到付款旗標)**：1.1 改 `Core/Domain/PaymentMethodInfo.swift`、`PaymentMethodFlags`、付款方式編輯表單、`PaymentMethodEditorSheet`、`OptionPickerSheet`、`OrderEditPickerDestination`、主檔列、回溯重算與 `App/Testing/Seed/`，實作 `claude-sonnet-xhigh-impl`；1.2 只改 `apps/ios/BuyLedgerUITests/`，在 1.1 之後，實作 `claude-haiku-max-impl`，與組 B 檔案互斥，可以平行。
- **組 B (測試呼叫端)**：2.1 改 `apps/ios/BuyLedgerTests/Features/Orders/`，實作 `claude-haiku-max-impl`；2.2 改 `apps/ios/BuyLedgerTests/Features/` 中 `Orders/` 以外的資料夾，實作 `claude-sonnet-xhigh-impl`；兩者都在 1.1 之後、彼此平行；2.3 改 fixture 與 `Support/`，在兩者之後。
- **組 C (V19)**：3.1 改 `Core/Domain/LedgerOrder.swift`、`Core/Persistence/` 與遷移測試，在 2.3 之後，實作 `claude-sonnet-xhigh-impl`。
- **組 D (收尾)**：4.1 文件、4.2 回歸、4.3 審查依序進行。
- **共同規則**
  - 實作者只改檔案，交回前只跑 `swiftc -parse`；建置、測試、snapshot 重錄與勾選 task 都由主對話執行，同一時間只跑一組測試。每次派工前後比對 `git status --short`。
  - 新寫或改到的單元測試依 `<方法>_<情境>_<預期>` 命名；UI 測試依 `.claude/rules/ios-ui-tests.md`「命名與測試結構」；都用 Given／When／Then，預期值寫字面值。收縮任務以既有測試全綠、測試意圖與預期值不變為驗證。
  - 依 design「字串目錄與 identifier 由主對話統一寫入」：實作者移除某個 key 或 identifier 常數的最後一處使用時在回報裡列出，主對話 grep 確認後刪除；這類任務都要跑 `LocalizationCatalogTests` 與 `AccessibilityIdentifierScanTests`。

## 1. 移除貨到付款旗標

- [ ] 1.1 (原 8.1；前置：`03-order-quote-fee-entries` 已讓旗標不影響獲利) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「移除貨到付款旗標」，讓 spec「Payment method editing via the editor sheet」、「Lookup item management operations are preserved across platforms」與「Deterministic data seeding by profile」(種子付款方式不帶貨到付款旗標) 成立：
  - 從 `Core/Domain/PaymentMethodInfo.swift` 移除 `isCashOnDelivery` 這個 stored property，以及兩個 init 對它的設定。
  - 移除 `PaymentMethodFlags` 的旗標、付款方式編輯表單、`PaymentMethodEditorSheet` 與 `OptionPickerSheet` 的開關、`OrderEditPickerDestination` 的轉送、主檔列的徽章、回溯重算的貨到付款部分，以及 `applyingPaymentMethodFlags` 對它的設定。
  - `BLUITestSeedData` 的付款方式種子移除貨到付款旗標。
  - UI 測試用的 `paymentMethodCashOnDeliveryToggle` identifier 常數保留到 1.2 才刪。
  - 更新引用它的測試。
  - `PaymentMethodRecord` 與 `LedgerOrder` 的欄位留到 3.1。

  驗證：實作者交回前 `swiftc -parse`；主對話建置成功，跑付款方式相關的 Lookups、App 測試類別 0 失敗；`SnapshotLookupsTests` 與 `SnapshotSharedTests` 的差異確認只來自移除徽章與開關後重錄；`PaymentMethodInfo`、`PaymentMethodFlags`、`PaymentMethodRecord` 的對映、`PaymentMethodEditorSheet`、`OptionPickerSheet` 中都沒有貨到付款的引用 (`LedgerOrder`、`OrderRecord` 的欄位與其傳遞留到 3.1)。
- [ ] 1.2 [after: 1.1] (原 9.1 的 identifier 清理部分；真依賴：1.1 移除開關後，Page Object 的開關方法才沒有對象) 負責：`claude-haiku-max-impl` 實作，主對話執行 UI 測試。依 design「移除貨到付款旗標」與「字串目錄與 identifier 由主對話統一寫入」，讓 UI 測試不再引用貨到付款開關，並讓 spec「Accessibility identifier is the sole locator for UI tests」的付款方式分類範例 (改用銀行匯款分類) 成立：
  - 刪除 `Screens/Shared/PaymentMethodEditorScreen.swift` 的 `cashOnDeliveryToggle`、`isCashOnDeliveryOn`、`revealCashOnDeliveryToggle` 與 `toggleCashOnDelivery` (2026-11-17 讀檔確認：測試端只有 `OrderDetailUITests` 的貨到付款回溯測試用到它們，`03-order-quote-fee-entries` 的 4.1 會把那個測試改成無卡或銀行匯款旗標)；若 `03` 改寫後仍有引用，先確認那個測試的意圖再改用其他旗標。
  - `Support/LaunchOptions.swift` 的 `paymentMethodCorrection` 說明不再提到貨到付款。
  - `paymentMethodCashOnDeliveryToggle` 常數不再使用後，列在回報裡由主對話刪除。

  驗證：實作者交回前 `swiftc -parse`；`grep -rnE 'CashOnDelivery|cashOnDelivery|貨到付款' apps/ios/BuyLedgerUITests apps/ios/BuyLedgerAccessibilityIDs` 只剩以「貨到付款」為付款方式名稱的種子或資料值；主對話跑 `UITestConventionScanTests`、`AccessibilityIdentifierScanTests` 0 失敗，並在 iPhone 17 (iOS 27.2) 與 iPad Air 11-inch (M4) 跑 `OrderDetailUITests`、`LookupManagementInputFocusUITests`、`OptionPickerInputFocusUITests` 0 失敗，且實際執行數大於 0。

## 2. 測試呼叫端改用費用清單

- [ ] 2.1 [after: 1.1] (原 8.2；真依賴：1.1 已改過部分測試檔，避免同檔衝突) 負責：`claude-haiku-max-impl` 實作，主對話建置與測試。依 design「收縮階段的順序：先改呼叫端，最後移除欄位」，讓 `apps/ios/BuyLedgerTests/Features/Orders/` 下的測試不再傳入舊費率與 `isCashOnDelivery`：直接呼叫 `LedgerOrder(` 的改用 `LedgerOrder.fixture(`，舊費率參數改成 `feeEntries`，測試意圖與預期值不變；fixture 與 `Support/` 的簽名不在這裡改。驗證：實作者交回前 `swiftc -parse`；`grep -rnE '(cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery):' apps/ios/BuyLedgerTests/Features/Orders` 輸出 0 行；主對話跑該資料夾的類別 0 失敗。
- [ ] 2.2 [after: 1.1] (原 8.3；真依賴：同 2.1) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「收縮階段的順序：先改呼叫端，最後移除欄位」，與 2.1 相同的轉換，範圍是 `apps/ios/BuyLedgerTests/Features/` 中 `Orders/` 以外的資料夾。驗證：實作者交回前 `swiftc -parse`；同樣的 grep 在這些資料夾輸出 0 行；主對話跑這些資料夾的類別 0 失敗。
- [ ] 2.3 [after: 2.1, 2.2] (原 8.4；真依賴：fixture 與 `Support/` 的簽名被 2.1、2.2 的呼叫端使用，要最後改) 負責：`claude-haiku-max-impl` 或 `claude-sonnet-xhigh-impl` 中先空出的一位，主對話建置與測試。與 2.1 相同的轉換，範圍是 `apps/ios/BuyLedgerTests/Core/`、`SnapshotTests/`、`Support/`、`App/`；`Fixtures/LedgerOrder+Fixture.swift` 與 `Support/` 的 helper 不再接受舊費率與 `isCashOnDelivery`。驗證：實作者交回前 `swiftc -parse`；同樣的 grep 在 `apps/ios/BuyLedgerTests` 中除了 `Core/Persistence/SchemaMigrationTests.swift` (舊版 shadow 要用舊欄位建立)、`Core/Persistence/FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift` (回填輸入列沿用 V17／V18 欄位名) 與 `Core/Persistence/SchemaShapeGuardTests.swift` (歷史形狀的字面值) 以外輸出 0 行；`FeeBackfillRecordsTestSupport.insertOrder` 目前以 `OrderRecord(order: LedgerOrder.fixture(...))` 傳入舊費率建立資料列，fixture 不再接受舊費率後改成不經 fixture 舊參數的建構方式 (3.1 再改成 V18 shadow)，回填 20 條測試的預期值不變；主對話跑完整單元測試 0 失敗，snapshot 無差異。

## 3. V19：移除舊欄位

- [ ] 3.1 [after: 2.3] (原 8.5；真依賴：所有呼叫端改完才能移除欄位，2.3 已排在 2.1、2.2 之後) 負責：`claude-sonnet-xhigh-impl` 實作，主對話建置與測試。依 design「Schema V19 移除舊欄位並補救未完成的回填」與「收縮階段的順序：先改呼叫端，最後移除欄位」，讓 spec「Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries」與 `01-fee-prep-refactor` 的「Retained schema version shapes are locked by a test」在 V19 成立：
  - 從 `Core/Domain/LedgerOrder.swift` 移除 `cardFeeRate`、`platformFeeRate`、`paymentFeeRate`、`isCashOnDelivery`。
  - 先 invoke `/swiftdata-schema-migration`；依凍結矩陣把 V18 的 `OrderRecord` 與 `PaymentMethodRecord` 凍結為 shadow (`OrderSourceRecord`、`FeeItemRecord` 在 V18 與 V19 同形狀，維持引用 top-level)，守門裡 V15 至 V18 的字面值不得修改；新增 V19 為 target，移除這些欄位；V17 → V18 階段內的讀寫改引用 V18 shadow，`PersistenceContainer` 指向的 schema 改到 V19。
  - 這個階段用 `.custom`：`willMigrate` (仍讀得到舊欄位) 在「沒有任何費用項目記錄」時呼叫 `FeeBackfillRecords.fillMissing(in:)` (`02-fee-items-and-lookups` 的回填純函式已由 `02-ios-dev-kit-namespace-members` 併進它的 private 成員，寫回只補空的)，補救 V17 → V18 回填沒有完成的 store，之後再移除欄位。V19 成為 target 後，由主對話印出 V19 的字面值補進 `SchemaShapeGuardTests`。
  - 更新 production 的呼叫端。
  - `FeeBackfillRecordsTestSupport` 的 `makeInMemoryContainer`、`insertOrder` 改用 V18 schema 與 V18 shadow 的 `OrderRecord`：`FeeBackfillRecordsDerivationTests` (18 條) 與 `FeeBackfillRecordsTests` (2 條) 的資料列都經這兩個成員建立，這裡改完即可，預期值不變。
  - `SchemaMigrationTests` 新增 V17 → V19 案例，重現規格「carried entries survive the removal of the old fields」；另重現規格「An interrupted backfill is completed before the old fields are removed」：以 V18 形狀建「訂單有費率、`feeEntries` 為空、沒有費用項目」與「訂單費率都是 0、沒有費用項目」兩個 store，以完整 plan 開到 V19，結果與從 V17 正常遷移相同；再加一個「有費用項目記錄」的 V18 store，確認不重跑 (規格「A store that already has fee items is not backfilled again」)。
  - 把 `LedgerOrder.feeEntries` 改成沒有預設值的 `let`，讓編譯器接手把關所有建構點；編譯器指出的建構點逐一明確傳入費用清單。

  驗證：實作者交回前 `swiftc -parse`；`SchemaShapeGuardTests.swift` 的 V15 至 V18 區塊沒有 diff；`grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 只剩 `BuyLedgerSchema.swift` 的 shadow 與遷移階段、`Core/Persistence/Database/FeeBackfillRecords.swift`，以及測試的 `SchemaMigrationTests.swift`、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift`、`SchemaShapeGuardTests.swift`；完整單元測試 0 失敗。

## 4. 文件、回歸與審查

- [ ] 4.1 [after: 1.2, 3.1] (原 9.3；真依賴：文件要描述完成後的現況) 負責：`claude-haiku-max-impl` 整理改寫文字，主對話寫入與審閱。依文件同步鐵則逐列比對 `git status --short`：`apps/ios/CLAUDE.md`、`.claude/rules/` 中提到三種費率、貨到付款旗標或 V18 為 target 的內容改寫成現況 (V19 為 target)；`apps/ios/README.md` 若描述付款方式旗標也一併改。主對話另外清點 `Localizable.xcstrings`：前面任務回報的「最後一處使用已移除」的 key (貨到付款的開關、徽章文字；`03-order-quote-fee-entries` 已清掉的費率標籤不必重複)，逐一 grep 確認沒有引用後刪除。中文描述 (例如「貨到付款運費三條規則」) grep 抓不到，要逐段人工比對。驗證：`grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/CLAUDE.md .claude/rules apps/ios/README.md` 輸出 0 行；主對話逐段比對後逐列記錄「有影響，已同步」或「確認無文件影響」。
- [ ] 4.2 [after: 4.1] (原 9.4；真依賴：最終回歸要在所有改動完成後) 負責：主對話。完整回歸：
  - iPhone 17 (iOS 27.2) 跑完整單元測試。
  - iPhone 17 與 iPad Air 11-inch (M4) 跑完整 UI 測試。
  - 依 design「Migration Plan」第 1 步與 spec「Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries」，以 V17 的 store 升級到 V19：主檔出現三個費用項目與組合，既有訂單的費用清單與重算後的獲利符合預期，並以 UI Automation 操作確認。

  驗證：各回歸 0 失敗，升級結果記進本 change 的驗證紀錄。
- [ ] 4.3 [after: 4.2] (原 9.5；真依賴：審查要看最終 diff) 負責：「角色」中的兩位審查者唯讀審查 (一位審正確性並逐檔逐條做 style 閘門，一位審架構)，主對話同時審查並合併取捨。驗證：審查結論與處理方式記進驗證紀錄，修正後重跑受影響的測試 0 失敗；審查前後比對 `git status --short` 與檔案雜湊，確認審查者沒有改檔。
