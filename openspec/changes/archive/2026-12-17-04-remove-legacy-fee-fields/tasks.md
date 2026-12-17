自訂費用項目拆分的最後一段 (共四段，見 design「Context」)，由 `custom-fee-items` 改名而來。**前置**：`03-order-quote-fee-entries` 已 archive 並提交為 `94445ad2`，01 至 03 已隨 PR #22 合併進 main (`8d13efa9`，2026-12-17)；主對話 2026-12-17 以 `git log` 與 design「Context」列出的型別重新確認前提成立。工作分支沿用 `features/custom-fee-items` (已快轉到 `8d13efa9`)。02、03 已在 main 上，**本 change 完成前不出 TestFlight**，讓 V18 不單獨發版 (見 design「拆成四個依序串接的 change」)。各任務標「原 x.y」的是它在 `custom-fee-items` 2026-11-17 版 tasks 的編號。

**已移出的任務** (2026-11-17 依使用者「拆成四個」的決定移到其他 change，不是取消，也沒有完成；決策見 design「拆成四個依序串接的 change」)：

- 移到 `01-fee-prep-refactor`：原 1.1 至 1.7、2.1。
- 移到 `02-fee-items-and-lookups`：原 2.2 至 2.6、3.1 至 3.4、4.1、4.2，原 8.6 的費用項目與訂單來源種子，以及原 9.1 的主檔管理 UI 測試。
- 移到 `03-order-quote-fee-entries`：原 5.1 至 5.3、6.1、6.2、7.1、7.2，原 9.1 的訂單編輯 UI 測試與既有 UI 測試改寫，以及原 9.2。

**2026-12-17 ingest 的調整** (依據見 design「前三段收尾帶入的調整」與「規劃審查的修正」)：

- 原 3.1 拆成 3.1 (領域層移除舊欄位) 與 3.2 (V19)，4.1 的前置改為 1.2、3.2 (主對話代定)。
- 1.2 的 Page Object 方法已由 `03-order-quote-fee-entries` 刪除，改由主對話刪 identifier 常數並跑會開啟付款方式編輯器的 UI 類別 (主對話代定)。
- 01 至 03 留給本 change 的事項分進 1.1、2.3、3.1、3.2 (主對話代定)。
- 規劃審查：使用者指示送 fable 審查，Herdr 沒有開 fable 終端，使用者選定改用 `fable-arch-reviewer` 子代理。審查提出 6 項必修、6 項建議與 5 項觀察，使用者 2026-12-17 決定必修與建議都修，已寫進 1.1、1.2、2.1 至 2.3、3.1、3.2、4.1、4.2 與規格增修。

平行組與分工 (使用者 2026-12-15 決定自 03 起依難易度與明確度派給 `haiku-max-implementer`、`sonnet-xhigh-implementer` 子代理；各任務的實作者由主對話代選)：

- **角色**
  - 實作者：`sonnet-xhigh-implementer` (1.1、2.2、3.1、3.2)、`haiku-max-implementer` (2.1、2.3、4.1 的改寫草稿)。
  - 審查者：`opus-xhigh-reviewer` 審正確性並逐檔逐條做 style 閘門，`fable-arch-reviewer` 審架構。兩者都沒有參與本 change 的實作；同一個子代理定義的實作者不算獨立審查者。
- **組 A (移除貨到付款旗標)**：1.1 改 `Core/Domain/PaymentMethodInfo.swift`、`PaymentMethodFlags.swift`、`LedgerOrder.swift` 的 `applyingPaymentMethodFlags`、`Core/Persistence/Records/PaymentMethodRecord.swift` 的 `flags` 對映、付款方式編輯表單、新增表單與主檔列、`PaymentMethodEditorSheet`、`OptionPickerSheet`、`OrderEditPickerDestination`、`OrderFilterPreviewFixtures` 的付款方式、回溯重算、`App/Testing/Seed/BLUITestSeedData.swift`，以及引用付款方式旗標的測試；1.2 由主對話在 1.1 之後進行，只改 `BuyLedgerAccessibilityIDs/`。
- **組 B (測試呼叫端)**：2.1 改 `apps/ios/BuyLedgerTests/Features/Orders/`，2.2 改 `apps/ios/BuyLedgerTests/Features/` 中 `Orders/` 以外的資料夾；兩者都在 1.1 之後、彼此平行；2.3 改 `Fixtures/`、`Core/`、`SnapshotTests/`、`Support/`、`App/`，在兩者之後。
- **組 C (移除舊欄位)**：3.1 改 `Core/Domain/`、正式程式碼的呼叫端、種子與預覽資料，以及測試端轉送舊欄位的地方，在 2.3 之後；3.2 改 `Core/Persistence/` 與遷移、回填測試，在 3.1 之後。
- **組 D (收尾)**：4.1 文件、4.2 回歸、4.3 審查依序進行。
- **共同規則**
  - 實作者只改檔案，交回前只跑 `swiftc -parse` (只檢查語法，不做型別檢查)；建置、測試、snapshot 重錄與勾選 task 都由主對話執行，同一時間只跑一組測試。每次派工前後比對 `git status --short`。
  - 主對話建置失敗時，把編譯錯誤原文交回同一位實作者修正 (同一個子代理續派)；同一個錯誤兩輪沒有進展時，主對話停下來判斷並記錄。
  - 守門測試執行時會讀原始碼：主對話跑單元測試期間不派會改檔的任務，派出後等全部交回再跑。
  - 新寫或改到的單元測試依 `<方法>_<情境>_<預期>` 命名；UI 測試依 `.claude/rules/ios-ui-tests.md`「命名與測試結構」；都用 Given／When／Then，預期值寫字面值。收縮任務以既有測試全綠、測試意圖與預期值不變為驗證。
  - 依 design「字串目錄與 identifier 由主對話統一寫入」：實作者移除某個 key 或 identifier 常數的最後一處使用時在回報裡列出，主對話 grep 確認後刪除；這類任務都要跑 `LocalizationCatalogTests` 與 `AccessibilityIdentifierScanTests`。
  - 實作者回報先寫實作再寫測試時，主對話補做變異驗證：暫時改壞對應邏輯，確認新測試轉紅，還原後以檔案雜湊確認一致。

## 1. 移除貨到付款旗標

- [x] 1.1 (原 8.1；前置：`03-order-quote-fee-entries` 已讓旗標不影響獲利) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「移除貨到付款旗標」，讓 spec「Payment method editing via the editor sheet」、「Lookup item management operations are preserved across platforms」、「Deterministic data seeding by profile」(種子付款方式不帶貨到付款旗標) 與「Targeted multi-clause conditions use named rule boundaries」(付款方式只比對兩個旗標) 成立：
  - 從 `Core/Domain/PaymentMethodInfo.swift` 移除 `isCashOnDelivery` 這個 stored property，以及兩個 init 對它的設定。
  - 移除 `PaymentMethodFlags` 的旗標、付款方式編輯表單、新增表單 (`LookupAddFormFeature`、`LookupAddFormSheet`)、`PaymentMethodEditorSheet` 與 `OptionPickerSheet` 的開關、`OrderEditPickerDestination` 的轉送、主檔列的徽章、回溯重算的貨到付款部分，以及 `LedgerOrder.applyingPaymentMethodFlags` 對它的設定 (訂單的 `isCashOnDelivery` 欄位留到 3.1，這裡改成沿用原值)。
  - `PaymentMethodRecord.flags` 的讀寫不再經過 `isCashOnDelivery` (記錄上的欄位留到 3.2，寫入新記錄時維持預設 `false`)。
  - `BLUITestSeedData` 的付款方式種子與 `OrderFilterPreviewFixtures` 的預覽付款方式移除貨到付款旗標。
  - 付款方式管理頁的說明 `orders.lookup.message.paymentMethodGuide` 仍在解釋「貨到付款」標籤，並寫「獲利會自動扣除三種運費」(新公式下已不成立)：刪除這一句，其餘不變；zh-Hant 與 en 由主對話寫入字串目錄。
  - UI 測試用的 `paymentMethodCashOnDeliveryToggle` identifier 常數保留到 1.2 才刪。
  - 更新引用付款方式旗標的測試 (2026-12-17 實測：`BuyLedgerTests/Features` 中 `Orders/` 以外有 92 行 `isCashOnDelivery:`，多數是 `PaymentMethodInfo` 或 `PaymentMethodFlags`)；`Features/` 以外另有 `LedgerOrderRebuildTests` (正規化貨到付款旗標的案例)、`FeeBackfillRecordsTests`、`SchemaMigrationTests` 的付款方式旗標斷言與 `Support/OrderServiceTestSupport.swift`。傳給 `LedgerOrder` 或 `LedgerOrder.fixture` 的 `isCashOnDelivery:` 留給 2.x 與 3.1。
  - `PaymentMethodRecord` 與 `LedgerOrder` 的欄位留到 3.1、3.2。

  驗證：實作者交回前 `swiftc -parse`；主對話建置成功並跑完整單元測試 0 失敗；`SnapshotLookupsTests`、`SnapshotSharedTests` 與 `SnapshotPaymentMethodManagementTests` 的差異確認只來自移除徽章、開關與說明那一句後重錄；`PaymentMethodInfo`、`PaymentMethodFlags`、`PaymentMethodRecord.flags`、`PaymentMethodEditorSheet`、`OptionPickerSheet`、新增表單與字串目錄的 `paymentMethodGuide` 中都沒有貨到付款的引用 (`LedgerOrder`、`OrderRecord`、`PaymentMethodRecord` 的欄位與其傳遞留到 3.1、3.2)。
- [x] 1.2 [after: 1.1] (原 9.1 的 identifier 清理部分；真依賴：1.1 移除開關後，identifier 常數才沒有使用者) 負責：主對話。讓 UI 測試與 identifier 不再有貨到付款開關，並讓 spec「Accessibility identifier is the sole locator for UI tests」的付款方式分類範例 (改用銀行匯款分類) 成立：
  - `PaymentMethodEditorScreen` 的貨到付款開關方法已由 `03-order-quote-fee-entries` 刪除 (2026-12-17 grep 確認 `apps/ios/BuyLedgerUITests` 沒有 `CashOnDelivery` 或「貨到付款」的引用)，本任務只刪除 `BLAccessibilityID.LookupManagement.paymentMethodCashOnDeliveryToggle`。
  - 會開啟付款方式編輯器的 UI 類別 (2026-12-17 依 `OptionPickerScreen.tapAddPaymentMethod` 與 `LookupManagementScreen.beginEditPaymentMethod` 的呼叫端查得)：`OrderDetailUITests`、`LookupManagementInputFocusUITests`、`OrderEditAddOptionUITests`、`OrderEditInputFocusUITests`。
  - 排程：1.2 的建置與掃描守門在派出 2.1、2.2 之前跑完 (守門執行時讀原始碼)；UI 測試不讀原始碼，可以在 2.1、2.2 進行期間跑，但不重新建置。

  驗證：`grep -rnE 'CashOnDelivery|cashOnDelivery|貨到付款' apps/ios/BuyLedgerUITests apps/ios/BuyLedgerAccessibilityIDs` 只剩以「貨到付款」為付款方式名稱的種子或資料值；主對話跑 `UITestConventionScanTests`、`AccessibilityIdentifierScanTests` 0 失敗；兩台先各跑 `OrderEditKeyboardDismissUITests` 通過，再在 iPhone 17 (iOS 27.2) 與 iPad Air 11-inch (M4) 跑上列四個類別 0 失敗，且實際執行數大於 0。

## 2. 測試呼叫端改用費用清單

組 B 共通規則 (依 design「收縮階段的順序：先改呼叫端，最後移除欄位」)：

- 3.1 之前，`LedgerOrder` 的四個舊欄位是沒有預設值的 `let`，直接呼叫 memberwise `LedgerOrder(` 的地方都必須傳它們。2.x 只改以字面值建立新訂單的呼叫 (改用 `LedgerOrder.fixture(`，舊費率改成 `feeEntries`)；逐欄複製既有訂單的轉送 (`cardFeeRate: order.cardFeeRate` 這種 `X: <運算式>.X` 的行)、`LedgerOrder.fixture` 本體與刻意給非預設值的 `LedgerOrderRebuildTests.makeOrder` 保留到 3.1。改成經 fixture 會讓舊欄位歸零，以樣本為輸入的預期值會和正式程式的結果不相等。
- 舊費率轉成 `feeEntries` 時依 design「舊費率參數轉成費用清單的對映」；`OrderFeeEntry.fixture` 的預設 (收款基準、不處理尾數、來源其他) 不能直接套用。
- 斷言舊欄位行為的測試不轉換：在所屬任務改寫成不讀舊欄位，或在紀錄列出刪除理由與被取代的規格情境。
- 驗證用的 grep：`grep -rnE '(cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery):' <範圍> | grep -vE '(cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery): [A-Za-z_.]+\.(cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery),?$'` (排除轉送行)；實作者在回報逐檔列出保留的轉送行。

- [x] 2.1 [after: 1.1] (原 8.2；真依賴：1.1 已改過部分測試檔，避免同檔衝突) 負責：`haiku-max-implementer` 實作，主對話建置與測試。依組 B 共通規則，讓 `apps/ios/BuyLedgerTests/Features/Orders/` 下以字面值建立訂單的測試不再傳入舊費率與 `isCashOnDelivery`，測試意圖與預期值不變；fixture 與 `Support/` 的簽名不在這裡改。斷言舊欄位行為的 `OrderDraftTests.resolveWriteResult_新訂單_寫入費用清單且舊費率為零` 與 `resolveWriteResult_既有訂單比例費用超出範圍_夾限後寫入且舊費率沿用原值` 改寫成只驗費用清單，名稱去掉舊費率的部分。驗證：實作者交回前 `swiftc -parse`；組 B 的 grep 在該資料夾輸出 0 行 (2026-12-17 實測未排除轉送行前是 32 個檔 119 行)；`grep -rn 'cardFeeRate' apps/ios/BuyLedgerTests/Features/Orders/OrderDraftTests.swift` 輸出 0 行；主對話跑該資料夾的類別 0 失敗。
- [x] 2.2 [after: 1.1] (原 8.3；真依賴：同 2.1) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依組 B 共通規則，與 2.1 相同的轉換，範圍是 `apps/ios/BuyLedgerTests/Features/` 中 `Orders/` 以外的資料夾。驗證：實作者交回前 `swiftc -parse`；組 B 的 grep 在這些資料夾輸出 0 行；主對話跑這些資料夾的類別 0 失敗。
- [x] 2.3 [after: 2.1, 2.2] (原 8.4；真依賴：fixture 與 `Support/` 的簽名被 2.1、2.2 的呼叫端使用，要最後改) 負責：`haiku-max-implementer` 實作，主對話建置與測試。依組 B 共通規則，範圍是 `apps/ios/BuyLedgerTests/Fixtures/`、`Core/`、`SnapshotTests/`、`Support/`、`App/`：
  - `Fixtures/LedgerOrder+Fixture.swift` 與 `Support/` 的 helper 不再接受舊費率與 `isCashOnDelivery`；fixture 的 `derivedFeeEntries` (舊費率轉費用清單的對映，與 `FeeBackfillRecords` 的規則重複一份) 刪除，`feeEntries` 改為直接傳入。fixture 本體傳給 memberwise `LedgerOrder(` 的四個舊欄位改寫 0 與 `false`，到 3.1 隨欄位刪除。
  - `LedgerOrderMergeTests` 斷言合併後舊費率的四條測試 (`merged_主副刷卡費率_依實付金額加權平均`、`merged_加權結果為循環小數_等於加權手續費除以實付合計`、`merged_副訂單實付為零_費率沿用主訂單`、`merged_主副實付皆為零_費率沿用主訂單`) 在這裡刪除：fixture 不再接受舊費率後無法表達，它們驗證的規格情境已由 `03-order-quote-fee-entries` 的費用合併規則取代，`merged` 的費率加權由 3.1 移除。
  - `FeeBackfillRecordsTestSupport.insertOrder` 目前以 `OrderRecord(order: LedgerOrder.fixture(...))` 傳入舊費率建立資料列，fixture 不再接受舊費率後改成不經 fixture 舊參數的建構方式 (3.2 再改成 V18 shadow)，回填 20 條測試的預期值不變。

  驗證：實作者交回前 `swiftc -parse`；組 B 的 grep 在 `apps/ios/BuyLedgerTests` 中只剩 `LedgerOrder+Fixture.swift` 本體傳給 memberwise init 的四行、`LedgerOrderRebuildTests` 的 `makeOrder` 與傳入舊參數的 `rebuilt` 案例，以及 `Core/Persistence/` 的 `SchemaMigrationTests.swift` (舊版 shadow 要用舊欄位建立)、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift` (回填輸入列沿用 V17／V18 欄位名) 與 `SchemaShapeGuardTests.swift` (歷史形狀的字面值)；`grep -rn 'derivedFeeEntries' apps/ios/BuyLedgerTests` 輸出 0 行；主對話跑完整單元測試 0 失敗，snapshot 無差異。

## 3. 移除舊欄位

- [x] 3.1 [after: 2.3] (原 8.5 的領域層部分；真依賴：所有測試呼叫端改完才能移除欄位) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「收縮階段的順序：先改呼叫端，最後移除欄位」，讓訂單的領域模型、正式程式碼與測試不再讀寫舊費率與貨到付款旗標，所有建構點都明確給出費用清單：
  - 從 `Core/Domain/LedgerOrder.swift` 移除 `cardFeeRate`、`platformFeeRate`、`paymentFeeRate`、`isCashOnDelivery`，連同 `rebuilt` 的對應參數、`merged` 的費率加權 (`weightedRate`) 與旗標設定。
  - 把 `LedgerOrder.feeEntries` 改成沒有預設值的 `let`。實作者只能跑 `swiftc -parse`，建構點以 `grep -rn 'LedgerOrder(' apps/ios` 逐一找出並明確傳入費用清單 (含 `OrderFilterPreviewFixtures.makeOrder` 與 `OrderDraft+WriteResult`)；主對話建置後把漏掉的編譯錯誤交回實作者。
  - `LedgerOrder+Samples` 刪除 `legacyFeeEntries`，樣本直接寫費用清單，金額與順序不變；`BLUITestSeedOrderValues` 的刷卡費只寫進費用清單。
  - `OrderRecord` 的四個欄位仍在 (3.2 才移除)：`OrderRecord(order:)` 與更新寫入改寫 0 與 `false`，讀回 `LedgerOrder` 時不再讀它們；`FeeBackfillRecords` 照舊讀資料列上的欄位。
  - 測試端隨欄位一起改的地方 (2026-12-17 讀檔確認)：
    - `Support/` 逐欄複製訂單的 helper：`OrdersFeatureTestSupport` 的 `withStatus`、`RootFeatureTestSupport` 的 `rebuiltOrder`、`CampaignIntegrationTestSupport` 的 `rebuilt`、`LedgerOrder+TestSupport` 的 `normalizingItemIdentifiers`。
    - `Features/` 內同型的複製：`DashboardStatsTests.replacingStatus`、`OrdersFeatureEditDeductionTests.withCardlessAmounts`、`OrdersFeaturePaymentMethodParityTests.withPaymentFields`、`OrderEditFeatureInitializationTests.init_既有訂單照片尚未載入_不帶入原照片` 內複製樣本的建構。
    - `LedgerOrder+Fixture.swift` 本體、`LedgerOrderRebuildTests` 的 `makeOrder` 與傳入舊參數的 `rebuilt` 案例、`SchemaMigrationTests.makeOrder` (直接呼叫 `LedgerOrder(`，要補傳費用清單)。

  驗證：實作者交回前 `swiftc -parse`；`grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/BuyLedger` 只剩 `Core/Persistence/` (`BuyLedgerSchema.swift`、`Records/OrderRecord.swift`、`Records/PaymentMethodRecord.swift`、`Database/FeeBackfillRecords.swift`)；同一條 grep 在 `apps/ios/BuyLedgerTests` 只剩 `SchemaMigrationTests.swift`、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift`、`SchemaShapeGuardTests.swift`；`grep -rn 'legacyFeeEntries' apps/ios` 輸出 0 行；主對話建置成功並跑完整單元測試 0 失敗，snapshot 無差異。
- [x] 3.2 [after: 3.1] (原 8.5 的持久層部分；真依賴：領域層不再讀寫舊欄位後，持久層才能移除它們) 負責：`sonnet-xhigh-implementer` 實作，主對話建置與測試。依 design「Schema V19 移除舊欄位並補救未完成的回填」，讓 spec「Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries」、「Data preservation across retained migrations」(範例改到 V19) 與「Retained schema version shapes are locked by a test」(範例表到 V19) 成立：
  - 先 invoke `/swiftdata-schema-migration`；依凍結矩陣把 V18 的 `OrderRecord` 與 `PaymentMethodRecord` 凍結為 shadow (`OrderSourceRecord`、`FeeItemRecord` 在 V18 與 V19 同形狀，維持引用 top-level)，守門裡 V15 至 V18 的字面值不得修改；新增 V19 為 target，移除 `OrderRecord` 的四個欄位與 `PaymentMethodRecord.isCashOnDelivery`；`PersistenceContainer` 指向的 schema 改到 V19。
  - V17 → V18 階段與 `FeeBackfillRecords.fillMissing(in:)` 讀寫的 `OrderRecord`、`PaymentMethodRecord` 改引用 V18 shadow，含 `FetchDescriptor<PaymentMethodRecord>` 與 `PaymentMethodRecord(name:)` 的建立：這些引用在 V19 移除欄位後仍能編譯。`FeeBackfillRecords.swift` 檔頭的 Note 改寫成提醒 `OrderSourceRecord`、`FeeItemRecord` 仍引用 top-level，之後的版本改動這兩個型別時要改引用凍結的 shadow。
  - V18 → V19 用 `.custom`：`willMigrate` (context 是 V18 形狀，仍讀得到舊欄位) 在「沒有任何費用項目記錄」時呼叫 `FeeBackfillRecords.fillMissing(in:)` (寫回只補空的)，之後 `try context.save()` (`fillMissing` 的 doc 寫明由呼叫端存檔)；移除欄位的部分由階段本身完成。V19 成為 target 後，由主對話印出 V19 的字面值補進 `SchemaShapeGuardTests`。
  - 回填測試改用 V18 形狀：`FeeBackfillRecordsTestSupport` 的 `makeInMemoryContainer`、`insertOrder` 改用 V18 schema 與 V18 shadow 的 `OrderRecord`；`readContent` 改讀 V18 shadow 的 `OrderRecord`、`PaymentMethodRecord`，shadow 沒有 `flags`，由兩個布林組出 `PaymentMethodFlags`；`FeeBackfillRecordsTests` 與 `FeeBackfillRecordsDerivationTests` 直接插入的付款方式資料列改用 V18 shadow。`FeeBackfillRecordsDerivationTests` (18 條) 與 `FeeBackfillRecordsTests` (2 條) 的預期值不變。
  - 既有以 V18 為 target 的遷移測試 (`SchemaMigrationTests`)：
    - 四條 V17 → V18 測試 (`stages_V17範例表三筆訂單升至V18_…` 三條與 `stages_V17訂單使用主檔沒有的名稱升至V18_…`) 留在 V18：新增只到 V18 的測試計畫 `MigrationPlanThroughV18`，讀取改用 V18 shadow，`MigratedOrder` 的舊欄位讀 V18 shadow；02 的「Fee rates migrate into fee entries and seeded lookups」與「The old fields are kept at V18」只能在 V18 驗。
    - floor 到 target (`stages_V15帶主檔資料列升至V18_…`)、全新 store (`init_全新store開在V18_…`)、bootstrap 重開 (`makeBootstrapForTesting_V18資料庫重新開啟_…`) 改到 V19，名稱跟著改。
    - 兩條參數化的版本測試加上 V19；`models_各版本訂單與主檔實體_…` 的計畫版本數改為 5，並改成逐實體描述是 shadow 還是 top-level (V18 的訂單與付款方式是 shadow、訂單來源是 top-level)。
  - 新增的遷移測試：
    - V17 → V19，重現規格「The carried entries survive the removal of the old fields」。
    - 「An interrupted backfill is completed before the old fields are removed」：以 V17 store 經「V17 → V18 階段不帶 `didMigrate`」的測試計畫產生中斷後的 V18 store (含 lightweight 補出的 `feeEntries`)，再以完整計畫開到 V19，結果與從 V17 正常遷移相同；資料沿用「訂單使用主檔沒有的名稱」，讓 `willMigrate` 也走到插入 V18 shadow 付款方式那一行。另建「訂單費率都是 0、沒有費用項目」的 store。若測試計畫無法重現中斷狀態，改以 V18 形狀手寫資料列，並在紀錄說明。
    - 「A store that already has fee items is not backfilled again」：fixture 要留下重跑會改動的缺口 (例如訂單有費率但費用清單為空、只有一個費用項目、訂單來源沒有設定)，確認開到 V19 後這些缺口仍在，讓測試在誤重跑時會失敗。

  驗證：實作者交回前 `swiftc -parse`；`SchemaShapeGuardTests.swift` 的 V15 至 V18 區塊沒有 diff；`grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/BuyLedger apps/ios/BuyLedgerTests` 只剩 `BuyLedgerSchema.swift` 的 shadow 與遷移階段、`Core/Persistence/Database/FeeBackfillRecords.swift`，以及測試的 `SchemaMigrationTests.swift`、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift`、`SchemaShapeGuardTests.swift`；`grep -nE 'FetchDescriptor<(OrderRecord|PaymentMethodRecord)>|PaymentMethodRecord\(|OrderRecord\(' apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfillRecords.swift apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsTestSupport.swift apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsTests.swift apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsDerivationTests.swift` 列出的每一處都是 V18 shadow；主對話建置成功並跑完整單元測試 0 失敗。

## 4. 文件、回歸與審查

- [x] 4.1 [after: 1.2, 3.2] (原 9.3；真依賴：文件要描述完成後的現況) 負責：`haiku-max-implementer` 整理改寫文字，主對話寫入與審閱。依文件同步鐵則逐列比對 `git status --short`，已知要改的有：
  - `apps/ios/README.md` 的 Schema 版本化段落：target 改成 `BuyLedgerSchemaV19`；若描述付款方式旗標也一併改。
  - `.claude/rules/ios-data-layer.md`：費用的持久層 struct「目前只在 target」的描述改成現況 (V18 shadow 也內嵌 `PersistedFeeEntry`)；「遷移方式依改動類型選擇」補一條移除欄位的做法，以 3.2 的落地 store 測試結果為依據。
  - `.claude/skills/swiftdata-schema-migration/SKILL.md` 的「前置確認」補同一條移除欄位的做法。
  - `apps/ios/CLAUDE.md`、`.claude/rules/` 中其他提到三種費率、貨到付款旗標或 V18 為 target 的內容改寫成現況。
  - 主對話清點 `Localizable.xcstrings`：前面任務回報的「最後一處使用已移除」的 key (貨到付款的開關、徽章文字；`03-order-quote-fee-entries` 已清掉的費率標籤不必重複)，逐一 grep 確認沒有引用後刪除。中文描述 (例如「貨到付款運費三條規則」) grep 抓不到，要逐段人工比對。

  驗證：`grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/CLAUDE.md .claude/rules apps/ios/README.md .claude/skills/swiftdata-schema-migration` 輸出 0 行 (2026-12-17 已是 0 行，只用來防止回退)；`grep -rn 'BuyLedgerSchemaV18' apps/ios/CLAUDE.md .claude/rules apps/ios/README.md .claude/skills/swiftdata-schema-migration` 只剩把 V18 當保留版本的描述；`LocalizationCatalogTests` 0 失敗；主對話逐段比對後逐列記錄「有影響，已同步」或「確認無文件影響」。
- [x] 4.2 [after: 4.1] (原 9.4；真依賴：最終回歸要在所有改動完成後) 負責：主對話。完整回歸：
  - iPhone 17 (iOS 27.2) 跑完整單元測試。若出現 `Crash: BuyLedger`，先依 `.claude/rules/ios-unit-tests.md`「完整回歸」查舊版 schema 的記憶體容器 (3.2 後回填測試改用 V18 容器)。
  - iPhone 17 與 iPad Air 11-inch (M4) 先各跑 `OrderEditKeyboardDismissUITests` 通過，再跑完整 UI 測試。
  - 依 design「Migration Plan」第 1 步與 spec「Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries」，以 V17 的 store 升級到 V19：主檔出現三個費用項目與組合，既有訂單的費用清單與重算後的獲利符合預期，並以 UI Automation 操作確認。實測用的 store 要是 V17 寫入的，不用曾在 V18 版本開過、沒有費用項目的 store (它也會觸發補救，見 design 的風險)。

  驗證：各回歸除了 issue #19、#20 的既有失敗 (若屆時仍未修，照實記錄) 以外 0 失敗，升級結果記進本 change 的驗證紀錄。
- [x] 4.3 [after: 4.2] (原 9.5；真依賴：審查要看最終 diff) 負責：「角色」中的兩位審查者唯讀審查 (一位審正確性並逐檔逐條做 style 閘門，一位審架構)，主對話同時審查並合併取捨。驗證：審查結論與處理方式記進驗證紀錄，修正後重跑受影響的測試 0 失敗；審查前後比對 `git status --short` 與檔案雜湊，確認審查者沒有改檔。

## 驗證紀錄

### 1.1 (2026-12-17)

- 實作：`sonnet-xhigh-implementer` 子代理改 16 個正式程式檔與 50 個測試檔，66 個 Swift 檔 `swiftc -parse` 通過。主對話另外改了兩處過時註解 (`OrderEditFeature.selectedPaymentMethodFlags`、`BLUITestSeedLargeCategoryFilter.paymentMethods`)，並在字串目錄改寫 `orders.lookup.message.paymentMethodGuide` (刪掉貨到付款那一句，zh-Hant 與 en)、刪除不再使用的 `common.ui.label.markAsCash`、`common.ui.message.whenEnabled`、`orders.list.label.cashDelivery`。`OrderSummary` 中提到訂單貨到付款欄位的註解留到 3.1。
- 決定 (主對話代選)：
  - 管理頁與主檔列的 Preview 刪掉示範貨到付款的那一列 (兩個旗標都關閉時與「信用卡」列相同)，篩選預覽與 UI 種子保留「貨到付款」這個名稱、兩個旗標都關閉。
  - `SnapshotSharedTests` 的 `paymentMethodEditorSheet_編輯既有付款方式_顯示三種旗標` 改名為 `…_顯示兩個旗標`，基準圖跟著改名後重錄。
  - `SchemaMigrationTests.stages_V15帶主檔資料列升至V18_…` 新增一筆貨到付款欄位為開啟的 V15 付款方式，斷言升到 V18 後欄位值保留、`.flags` 為兩個旗標都關閉；3.2 移到 V19 時刪掉這個斷言。
- 刪除的測試 (規格情境「Correcting the cash-on-delivery flag no longer changes profit」已被「The editor has no cash-on-delivery flag」取代，或旗標不存在)：`OrderCalculationTests.applyingPaymentMethodFlags_改為貨到付款_記下旗標且總成本與獲利不變`、`LookupServicePaymentMethodSelectionTests.applyPaymentMethodEdit_資料庫內兩筆信用卡訂單_皆寫入旗標並回傳且獲利不變`、`PaymentMethodFlagsTests.merging_兩邊都有貨到付款_合併後貨到付款開啟`，以及 `PaymentMethodCorrectionFeatureConfirmationTests` 參數化案例中的貨到付款一組。
- 建置成功；iPhone 17 (iOS 27.2) 完整單元測試 2,552 條：2,544 過、1 略過、4 失敗。3 條是預期的 snapshot 差異 (`SnapshotSharedTests` 的兩張編輯器、`SnapshotPaymentMethodManagementTests` 的管理頁)，逐張目視確認差異只有移除的開關與說明、貨到付款徽章、說明文字那一句，重錄後兩個類別 8 條全過；另 1 條 `SnapshotInsightsTests.insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊` 是 issue #19 的既有失敗。`LocalizationCatalogTests`、`AccessibilityIdentifierScanTests` 在同一輪通過。
- 變異驗證 (主對話)：`applyingPaymentMethodFlags` 改回把訂單的貨到付款欄位設成 `false`、編輯表單 `draftFlags` 的銀行匯款改讀原旗標，`LedgerOrderRebuildTests.applyingPaymentMethodFlags_無卡付款_只正規化對帳狀態且貨到付款欄位沿用原值` 與 `PaymentMethodEditFormFeatureTests.isDirty_只切換銀行匯款旗標_算變更` 各自轉紅；還原後以檔案雜湊確認一致。
- grep：`PaymentMethodInfo`、`PaymentMethodFlags`、`PaymentMethodRecord.flags`、`PaymentMethodEditorSheet`、`OptionPickerSheet`、新增表單都沒有貨到付款的引用，`paymentMethodGuide` 的中英文值不再提到貨到付款。

### 1.2 (2026-12-17)

- 主對話刪除 `BLAccessibilityID.LookupManagement.paymentMethodCashOnDeliveryToggle`；`grep -rnE 'CashOnDelivery|cashOnDelivery|貨到付款' apps/ios/BuyLedgerUITests apps/ios/BuyLedgerAccessibilityIDs` 輸出 0 行。
- 派出 2.1、2.2 之前跑 `UITestConventionScanTests`、`AccessibilityIdentifierScanTests`：21 條全過。
- `OrderEditKeyboardDismissUITests` 先在 iPhone 17 (iOS 27.2) 建置並執行 (2 條過)，iPad Air 11-inch (M4) 以同一份測試產物執行 (2 條過)。四個類別 (`OrderDetailUITests`、`LookupManagementInputFocusUITests`、`OrderEditAddOptionUITests`、`OrderEditInputFocusUITests`) 在 2.1、2.2 實作期間以同一份產物執行，不重新建置：iPhone 22 條全過；iPad 22 條中 20 過、1 略過 (`testTapLeftToFocus_費用比例再次點左側_保留已輸入文字` 在 iPad 數字 Popover 下以 `XCTSkipIf` 略過，既有設計)、1 條 `testFocusChargedAmountFromLeft_已有折抵時提高實付_存檔重開保留折抵` 超過 10 分鐘執行上限，單獨重跑通過 (157.6 秒)，判定為環境雜訊。

### 2.1、2.2 (2026-12-17)

- 實作：2.1 由 `haiku-max-implementer`、2.2 由 `sonnet-xhigh-implementer` 平行實作，主對話建置與測試。
- 2.1 交回時列出 5 條斷言舊欄位的測試，主對話決定全部改寫成不讀舊欄位、預期值不變，交回同一位實作者處理：
  - `OrderDetailFeatureTests.costComponents_貨到付款_提供七項金額與色調` 改名為 `costComponents_含三筆費用_提供七項金額與色調`，三個舊費率改成明列的費用清單。
  - `OrderDetailFeatureCostTests.costComponents_任何付款方式的訂單_三種運費都列出(isCashOnDelivery:)` 拿掉參數化，改名為 `costComponents_三種運費皆非零_列出商品成本與三種運費`。
  - `OrderServiceBatchWritesTests.saveOrder_完整欄位更新_保留原有照片`、`OrderWritesFeatureRequestsTests.storedOrdersApplyRequested_主檔交易回傳的訂單_只覆寫現存訂單且不落盤`、`OrdersFeatureEditAmountsTests.presentation_比例費用超出零至一範圍_夾限後儲存`：舊費率改成等價的費用清單或拿掉，名稱不變。
- 主對話補改 `Features/` 剩下的舊欄位參數：`OrdersFeaturePaymentMethodParityTests.withPaymentFields` 移除 `isCashOnDelivery` 參數，改為轉送原訂單的值；`LookupServiceTestSupport.makePaymentOrder` 移除 `isCashOnDelivery` 參數，`LookupServicePaymentMethodSelectionTests.applyPaymentMethodEdit_資料庫含其他付款方式_只重算當下使用原名稱的訂單` 刪掉 `stored.isCashOnDelivery == true` 這行斷言 (套用付款方式不改貨到付款欄位的行為由 1.1 的 `LedgerOrderRebuildTests.applyingPaymentMethodFlags_無卡付款_只正規化對帳狀態且貨到付款欄位沿用原值` 驗證)。
- 組 B 的 grep 在 `apps/ios/BuyLedgerTests/Features` 剩 1 行：`OrderServiceMergeTests.swift` 的 `.rebuilt(id: "BL-MERGED-001", isCashOnDelivery: primary.isCashOnDelivery)`，是轉送，因為和右括號寫在同一行，排除式比不到，3.1 移除 `rebuilt` 的參數時一起刪。其餘多行的轉送 (`OrderEditFeatureInitializationTests`、`OrdersFeatureEditDeductionTests.withCardlessAmounts`、`DashboardStatsTests.replacingStatus`、`withPaymentFields`) 保留到 3.1。`OrderDraftTests.swift` 的 `cardFeeRate` 為 0 行。
- 測試：iPhone 17 (iOS 27.2) 完整單元測試 2,552 條，2,547 過、1 略過、1 失敗；失敗的是既有的 issue #19 (`SnapshotInsightsTests.insightsTrendCard_393點寬最大輔助字級_走勢軸標不重疊`)。主對話補改後跑 `LookupServicePaymentMethodSelectionTests`、`OrdersFeaturePaymentMethodParityTests`，4 條全過。

### 2.3 (2026-12-17)

- 實作：`haiku-max-implementer`，改 15 個檔 (派工前後比對檔案雜湊，與回報一致、範圍外沒有改動)；主對話建置與測試。
- fixture 移除四個舊參數與 `derivedFeeEntries`，`feeEntries` 改為直接傳入 (預設空清單)；`Support/`、`SnapshotTests/` 以 memberwise 字面值建立的訂單改用 fixture；`OrderCalculationTests`、`OrderServiceTestSupport` 的舊費率依對映表改成費用清單；`FeeBackfillRecordsTestSupport.insertOrder` 簽名不變，改成建立資料列後寫入三個舊費率；`LedgerOrderRebuildTests.makeOrder` 改用 memberwise init，四個舊欄位仍給非預設值。
- 刪除的測試 (主對話決定)：
  - `LedgerOrderMergeTests` 的 `merged_主副刷卡費率_依實付金額加權平均`、`merged_加權結果為循環小數_等於加權手續費除以實付合計`、`merged_副訂單實付為零_費率沿用主訂單`、`merged_主副實付皆為零_費率沿用主訂單`：fixture 不再接受舊費率，它們驗證的費率加權已由 03 的費用合併規則取代，`merged` 的加權由 3.1 移除。
  - `OrderCalculationTests.init_貨到付款_三種運費計入總成本`：旗標移除後與 `init_含三種運費_運費計入總成本` 相同，沒有規格註記。
- 組 B 的 grep 在 `apps/ios/BuyLedgerTests` 剩下的行：fixture 本體四行、`LedgerOrderRebuildTests`、`Core/Persistence/` 的遷移與回填測試，以及兩項 tasks.md 未列的殘留，都排在 3.1 處理 (主對話決定)：`OrderCalculationTests.init_舊費率欄位有值但費用清單為空_舊費率不計入費用` (斷言舊欄位不參與計算，暫改 memberwise init 建立；3.1 移除欄位時刪除)、`OrderServiceMergeTests.swift` 的單行轉送 `.rebuilt(…, isCashOnDelivery: primary.isCashOnDelivery)`。`grep -rn 'derivedFeeEntries' apps/ios/BuyLedgerTests` 為 0 行。
- 測試：iPhone 17 (iOS 27.2) 完整單元測試 2,547 條 (比 2.2 後少的 5 條即上列刪除的測試)，2,542 過、1 略過、1 失敗；失敗的是既有的 issue #19，snapshot 沒有其他差異。

### 3.1 (2026-12-17)

- 實作：`sonnet-xhigh-implementer`，改 22 個檔 (正式程式碼 7 個、測試 15 個；派工前後比對檔案雜湊，與回報一致)；主對話建置與測試，建置一次通過，沒有編譯錯誤要交回。
- `LedgerOrder` 移除四個欄位，`feeEntries` 改成沒有預設值的 `let`，`rebuilt` 移除對應參數，`merged` 移除費率加權與旗標設定；`LedgerOrder+Samples` 的 8 筆樣本直接寫出費用清單 (主對話逐項比對，與 `legacyFeeEntries` 原本產生的名稱、算法、基準、尾數、比例、來源與順序相同)；`OrderRecord` 的 `init(order:)`、`apply(_:)` 對四個欄位寫 0 與 `false`，`toDomain` 不再讀它們 (3.2 移除欄位時連同說明註解一起刪)。
- 刪除的測試 (主對話決定)：`OrderCalculationTests.init_舊費率欄位有值但費用清單為空_舊費率不計入費用`，欄位移除後無法表達，沒有規格註記。改名：`LedgerOrderRebuildTests.applyingPaymentMethodFlags_無卡付款_只正規化對帳狀態且貨到付款欄位沿用原值` 去掉貨到付款的 Given 與斷言，改名為 `applyingPaymentMethodFlags_無卡付款_只正規化對帳狀態`。
- 實作者自行選定、主對話接受：`OrderEditFeatureInitializationTests.init_既有訂單照片尚未載入_不帶入原照片` 複製樣本時補 `feeEntries: sample.feeEntries`；兩個 snapshot 測試的區域常數 `cardFeeRate` 等改名為 `cardRate` 等 (只是費用比例的來源，值不變)；`OrderSummary` 另一條描述舊費率欄位的 Note 與 `OrdersFeaturePaymentMethodParityTests` doc 中的「(含貨到付款旗標)」一併改寫。
- 實作者回報、本 change 不處理：`LedgerOrder.sampleOrders` 是 `static let`，商品項目的 `id` 用預設的 `UUID()`，與 kit 範例資料的固定識別值條文不符；屬既有寫法，樣本在正式程式與測試共約 140 處引用，留待後續處理。
- grep：`cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery` 在 `apps/ios/BuyLedger` 只剩 `Core/Persistence/` 的 `BuyLedgerSchema.swift`、`OrderRecord.swift`、`PaymentMethodRecord.swift`、`FeeBackfillRecords.swift`；在 `apps/ios/BuyLedgerTests` 只剩 `SchemaMigrationTests.swift`、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift`、`SchemaShapeGuardTests.swift`；`legacyFeeEntries` 為 0 行。
- 測試：iPhone 17 (iOS 27.2) 完整單元測試 2,546 條，2,541 過、1 略過、1 失敗；失敗的是既有的 issue #19，snapshot 沒有其他差異。

### 3.2 (2026-12-17)

- 實作：`sonnet-xhigh-implementer`，改 9 個檔 (派工前後比對檔案雜湊，與回報一致，`.claude/` 與 `openspec/` 沒有改動)；主對話建置、補守門字面值與測試，建置一次通過。
- V18 的 `OrderRecord`、`PaymentMethodRecord` 凍結為 shadow，`OrderSourceRecord`、`FeeItemRecord` 維持引用 top-level；新增 V19 為 target，移除訂單的四個欄位與付款方式的 `isCashOnDelivery`；V18 → V19 為 `.custom`，`willMigrate` 在沒有任何費用項目記錄時呼叫 `FeeBackfillRecords.fillMissing(in:)` 後存檔；回填讀寫的訂單與付款方式改引用 V18 shadow，檔頭 Note 改寫成提醒另外兩個型別仍引用 top-level。
- 測試調整：四條 V17 → V18 測試以新增的 `MigrationPlanThroughV18` 留在 V18，預期值不變；floor 到 target、全新 store、bootstrap 重開改到 V19 並改名；1.1 補的 `cashOnDeliveryPaymentMethodNames` 斷言刪除，V15 的「貨到付款」付款方式資料列保留 (證明旗標開啟的資料列在欄位移除後仍在，實作者選定、主對話接受)；回填測試改用 V18 的記憶體容器與 shadow，20 條預期值不變。
- 新增 4 條遷移測試：`stages_V17訂單A升至V19_費用清單保留且目標schema已無舊欄位`、`stages_V18回填中斷的store升至V19_補完回填且結果與從V17升級相同`、`stages_V18回填中斷且費率全為零的store升至V19_補上費用項目且訂單沒有費用清單`、`stages_V18已有費用項目的store升至V19_不重跑回填且缺口維持原樣`。回填中斷的 V18 store 以 V17 經「V17 → V18 不帶回填的 `.custom`」測試計畫產生，可以重現，不需手寫資料列。
- 變異驗證 (主對話，改完以備份還原並以 `shasum -c` 確認)：拿掉 `willMigrate` 的費用項目判斷 (一律重跑) 時只有 `stages_V18已有費用項目的store升至V19_…` 轉紅；`willMigrate` 不呼叫回填時兩條「回填中斷」轉紅。
- `SchemaShapeGuardTests`：主對話暫時啟用 `printShapes_遷移計畫的每個版本_印出形狀字面值` 印出 V19 形狀 (印完以備份還原)，新增 `expectedV19` 與 V19 案例；V15 至 V18 的字面值沒有 diff。V19 與 V18 的差異只有訂單的四個欄位與付款方式的 `isCashOnDelivery`，V18 案例通過代表凍結成 shadow 後指紋沒變。
- 實作者提出、本 change 不處理：`SchemaMigrationTests.swift` 增為約 1,885 行，是否拆檔留給 4.3 審查判斷。
- grep：`cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery` 只剩 `BuyLedgerSchema.swift` 的 V15 至 V18 shadow、`FeeBackfillRecords.swift`，以及測試的 `SchemaMigrationTests.swift`、`FeeBackfillRecordsTestSupport.swift`、`FeeBackfillRecordsDerivationTests.swift`、`FeeBackfillRecordsTests.swift`、`SchemaShapeGuardTests.swift`；四個回填相關檔的 `FetchDescriptor`／`OrderRecord(`／`PaymentMethodRecord(` 每一處都是 V18 shadow。
- 測試：先跑 `SchemaShapeGuardTests`、`SchemaMigrationTests`、`FeeBackfillRecordsTests`、`FeeBackfillRecordsDerivationTests`、`OrderServicePropertiesToFetchTests`、`PersistedValueShapeTests`，65 過、1 略過 (`.disabled` 的印字面值測試)，7 條 V19 相關測試確認有執行；補上 V19 字面值後跑 iPhone 17 (iOS 27.2) 完整單元測試 2,550 條，2,545 過、1 略過、1 失敗，失敗的是既有的 issue #19，沒有 `Crash: BuyLedger`。

### 4.1 (2026-12-17)

- 分工：`haiku-max-implementer` 起草四處改寫 (只寫草稿、不改 repo)，主對話審閱、精簡後寫入。
- 文件同步逐列比對 `git status --short` (131 列)：
  - 新的硬規則或 gotcha：有影響，已同步。`.claude/rules/ios-data-layer.md`「遷移方式依改動類型選擇」新增移除欄位走 `.custom`、需要舊欄位的工作放 `willMigrate`、遷移專用 Records 改引用凍結的 shadow，證據指向 `SchemaMigrationTests` 的 V18 → V19 測試，並註明 `.lightweight` 移除欄位沒有實測；`.claude/skills/swiftdata-schema-migration/SKILL.md` 的「前置確認」新增同一條。
  - 技術棧、外部服務、環境設定：確認無文件影響。
  - 目錄結構、feature 模組、build／test 指令：確認無文件影響。新增的只有改名後的 snapshot 基準圖與本 change 的規格增修，沒有新檔案或測試類別。
  - 讓既有描述失效的行為改變：有影響，已同步。`apps/ios/README.md` 的 schema target 改成 `BuyLedgerSchemaV19`，並補上移除欄位走 custom；`ios-data-layer.md` 費用持久層 struct 的描述改成「只出現在 V18 與 target，兩者都直接引用 top-level 定義」。`apps/ios/CLAUDE.md`、根目錄 `README.md` 與其他 `.claude/rules/` 沒有提到舊費率、貨到付款旗標或以 V18 為 target，確認無文件影響。
- `Localizable.xcstrings`：貨到付款的開關、說明與徽章的 key 已在 1.1 刪除；主對話 grep `markAsCash|whenEnabled|cashDelivery|貨到付款`，剩下的 5 個 key 是無卡、銀行匯款與設定頁的說明，仍在使用；另以「三種運費」「扣除運費」與三種手續費率的字樣人工比對，沒有過時的公式描述。catalog 自 3.2 的完整單元測試後沒有改動，該次 `LocalizationCatalogTests` 通過。
- 驗證：`grep -rnE 'cardFeeRate|platformFeeRate|paymentFeeRate|isCashOnDelivery' apps/ios/CLAUDE.md .claude/rules apps/ios/README.md .claude/skills/swiftdata-schema-migration` 為 0 行；`BuyLedgerSchemaV18` 只出現在新增的兩條移除欄位說明，都是把 V18 當成凍結 shadow 的保留版本。

### 4.2 (2026-12-17)

- 範圍：使用者決定兩台模擬器只跑受影響的類別，不跑完整 UI 回歸；V17 → V19 升級實測照主對話提出的做法進行 (使用者同意)。
- 完整單元測試 (iPhone 17，iOS 27.2)：2,550 條，2,545 過、1 略過、1 失敗，失敗的是既有的 issue #19，沒有 `Crash: BuyLedger`。
- `OrderEditKeyboardDismissUITests`：iPhone 17 建置並執行 2 條過，iPad Air 11-inch (M4) 以同一份測試產物執行 2 條過。
- 受影響的 18 個 UI 類別 (主對話依本 change 改到的畫面、種子資料與共用元件選定)：付款方式與主檔管理 `LookupManagementUITests`、`LookupManagementInputFocusUITests`、`FeeItemEditUITests`、`OrderSourceEditUITests`、`OrdersPaymentMethodMenuUITests`；訂單表單與選擇器 `OrderEditPaymentMethodUITests`、`OrderEditFeesUITests`、`OrderEditAddOptionUITests`、`OrderEditCreateUITests`、`OrderEditInputFocusUITests`、`OptionPickerInputFocusUITests`、`OptionPickerCurrencyUITests`；詳情、合併與大量類別種子 `OrderDetailUITests`、`MergeFlowUITests`、`OrderCategoryPickerLargeUITests`、`OrderFilterSheetLargeUITests`；冒煙 `RootNavigationLaunchUITests`、`RootNavigationOrientationUITests`。
  - iPhone 17：97 條，92 過、4 略過、1 失敗。失敗的 `OrderEditInputFocusUITests.testFocusChargedAmountFromLeft_零值輸入_即時取代且失焦保留` 為鍵盤完成鍵「Activation point invalid」，單獨重跑通過 (55.7 秒)，判定為環境雜訊。
  - iPad Air 11-inch (M4)：97 條，95 過、2 略過、0 失敗。
  - 6 條略過都是既有的版面或裝置條件：`OrderCategoryPickerLargeUITests`、`OrdersPaymentMethodMenuUITests` 兩條、`RootNavigationLaunchUITests` 在 iPhone 以 `XCTSkipUnless` 宣告適用版面；`OrderFilterSheetLargeUITests` 在 iPad 以 `XCTSkipUnless` 宣告適用版面；`OrderEditInputFocusUITests.testTapLeftToFocus_費用比例再次點左側_保留已輸入文字` 在 iPad 數字 Popover 下以 `XCTSkipIf` 略過。
- V17 → V19 升級實測 (iPhone 17)：
  - 準備：iPhone 17 上原有的 `BuyLedger.store` 三個檔搬到 scratchpad 備份，不刪除；以 V17 最後一版 (`80d8aa1f`) 的匯出副本建置安裝。副本另補兩個被 gitignore 的設定檔，並在成本四欄加上暫時的 identifier (只影響畫面標記，不動 V17 的 schema)；以只存在副本內的暫時 XCUITest 用正式模式 (不帶 `-BLUITest`) 建立一張訂單，寫入磁碟 store。
  - V17 寫入的訂單：訂單來源 Shopee、付款方式 Visa、商品類別 Snack，商品成本 1,000，來源國當地運費 100、國際運費 200、國內運費 60，收款 2,000，刷卡 1.5%、平台 3.3%、金流 2%。V17 詳情以 UI Automation 讀到：總成本 $1,136 (運費不計入，刷卡 $30 以收款為基準)，獲利 +$864，毛利率 43.2%。
  - 以目前版本 (V19) 覆蓋安裝後，以 UI Automation 確認：
    - 訂單詳情：總成本 $1,482 (1,482.5)、費用合計 $122 (122.5)、獲利 +$518 (517.5)、毛利率 25.9%。成本拆解列出商品金額 $1,000、平台手續費 $66、刷卡手續費 $16 (以 1,100 為基準的 16.5)、金流手續費 $40，以及三種運費 $100、$200、$60，與新公式手算一致；畫面整數為四捨六入五成雙。
    - 費用項目主檔：3 項，刷卡手續費 1.5% (取自最近一張訂單)、平台手續費 0%、金流手續費 0%。
    - 訂單來源 Shopee：訂單來源的費用為平台手續費 3.3%，接受的付款方式 Visa 帶金流手續費 2%；編輯畫面以「取消」關閉，未存檔。
  - 實測用的 store 由 V17 寫入，沒有以 V18 版本開啟過。

### 4.3 (2026-12-17)

- 審查者 (主對話依當下可用的子代理選定，都沒有參與本 change 的實作)：`opus-xhigh-reviewer` 兩位，A 審正式程式、文件與遷移測試 (43 檔)，B 審 Features、Snapshot 與 Support 測試 (78 檔)，各自審正確性並逐檔逐條做 style 閘門；`fable-arch-reviewer` 審架構。主對話同時審查並合併取捨。審查前後比對 `git status --short -uall`、130 個改動檔與 `.claude/`、`openspec/` 共 889 個檔的雜湊，都相同，審查者沒有改檔。
- 第一輪結論與處理：
  - 「移除欄位一律走 `.custom`」比 3.2 的證據寬 (A，important；架構審查同樣提出)：`.claude/rules/ios-data-layer.md`、`.claude/skills/swiftdata-schema-migration/SKILL.md`、`apps/ios/README.md` 改成「遷移時要讀被移除的欄位才走 `.custom`，單純移除沒有實測，先以落地 store 測試判定」。
  - 刪掉引數後留下可收成一行的多行呼叫 (A 與 B；B 另列出機械修改檔中同類 74 處)：主對話決定全部合併，與 `OrderDraftTests` 已收成一行的做法一致：測試檔由實作者合併 106 處、主對話合併 `SchemaMigrationTests` 2 處，正式程式 17 處。
  - `OrderDetailFeatureCostTests` 的 `guard case let .catalog(resource)` (B，important)：改回 `guard case .catalog(let resource)`。
  - `OrderEditFeatureTestSupport.mergedAwayOrder`、`OrderEditFeatureReconciliationTests.orderWithReconciliationStatus` 改用 `.fixture(` 後不再符合字面值常數 (B)，`LedgerOrderMergeTests.makeOrder` 經 `.fixture(` 傳入全部欄位 (A)：三處改回 memberwise `LedgerOrder(`，前兩處補 `feeEntries: []`。
  - 真值表測試的情境標記對不到情境 (B)、floor 到 target 測試的範例沒寫到「貨到付款」列 (A)：使用者決定改 delta spec。`condition-readability` 在真值表前新增 `#### Scenario: Targeted rules agree with the truth table`，`PaymentMethodCorrectionFeatureTests` 的標記改指向它；`schema-migration-plan` floor 範例的 GIVEN 與 THEN 加入「貨到付款」(升級後兩個旗標皆關)。
  - 「付款方式的分類讀列的值」情境沒有 UI 測試 (A，pre_existing)：使用者決定在 04 補。新增 `LookupManagementUITests.testSaveButtonTapped_信用卡開啟銀行匯款旗標_列的分類值為銀行匯款` 與 identifier `paymentMethodBankTransferToggle`，`PaymentMethodEditorScreen` 新增 `toggleBankTransfer`，與 `toggleCardless` 共用私有的點擊與捲動方法。
  - 既有問題，使用者決定一起修：`CampaignFeatureTestSupport.makeReloadConsistencyDatabase` 改以 `BuyLedgerMigrationPlan.schemas.last` 建立 target schema (原本停在 V17，top-level `OrderRecord` 不在容器內，`.remove` 案例的失敗可能不是來自唯讀存檔；改後容器含 target 的所有 model)；SKILL「守門不比對預設值」與 `ios-data-layer.md` 的 makeOrder 兩分支描述改成現況；`BuyLedgerSchema` V15 至 V17 的 `versionIdentifier` 改多行 (SKILL 樣板同步)；`LedgerOrder.mergedValue` 的摘要改成動詞開頭。
  - 架構審查的文件建議全部採用 (主對話決定)：凍結規則改成「每個引用它的保留版本 (含 floor) 先各自凍結」並補查 stage closure 與遷移 Records；`loadIssueModelContainer` 的條件收窄為「舊 store 遷移到中間版本」；「只出現在 V18 與 target」改成不寫死版本；`paths` 加 Backfill；`ios-unit-tests.md` 補 `FeeBackfillRecords*Tests`；SKILL 完成清單補 `grep -rn 'BuyLedgerSchemaV' apps/ios/BuyLedgerTests` 與既有遷移測試往前搬的作法；`FeeBackfillRecords` 的 Note 補 V18 → V19 `willMigrate` 的 `FetchDescriptor<FeeItemRecord>`；`FeeBackfillRecordsTestSupport` 型別說明補「遷移測試共用」；`SchemaMigrationTests` 三個測試計畫的 Note 同步。
- 不在本 change 處理 (主對話決定)：
  - `SchemaMigrationTests.swift` (約 1,885 行) 不拆檔：拆檔要先把種子 store、讀取 helper 與測試計畫搬進 TestSupport，屬 06 至 08 (issue #16)；三位審查者意見一致。
  - 架構審查的 V18 typealias 方案：只是觀察，審查者也不建議現在做。
  - MODIFIED requirement 中內容未變的情境沒有測試標記 (`condition-readability` 四個、`schema-migration-plan` 兩個、`ui-test-element-identity` 八個)：HEAD 時就沒有，因整段帶入 requirement 才在 coverage 浮現。
  - 只改字面值的 `PaymentMethodCorrectionFeatureTests`、`LookupCatalogFeatureAdditionsTests`、`OrderEditOptionsTests` 不整檔對齊 (B 的判定)，兩行既有超寬的 closure 簽章留給 06 至 08。
- 修正分工 (主對話依難易度指派，實作者只改檔、只跑 `swiftc -parse`)：`haiku-max-implementer` 三位 (T1：Lookups 與 Snapshot 測試 19 檔、57 處合併與標記；T2：其餘測試 24 檔、49 處合併與三項小修；P：正式程式 11 檔)，`sonnet-xhigh-implementer` 一位 (U：UI 測試)；規格、規則、SKILL、README、Note 與 `CampaignFeatureTestSupport` 由主對話改。派工前後比對 `git status --short -uall`，新增的改動都在各自的範圍內。主對話把 U 寫在 Then 的 `requireCondition` 改成 `XCTAssertTrue` (Then 只放斷言)。
- 第二輪審查 (`opus-xhigh-reviewer`，未參與實作；只審修正輪)：前後比對 `git status --short -uall`、134 個改動檔與 `.claude/`、`openspec/` 共 889 個檔的雜湊，都相同。T1、P 的合併逐區塊比對只改換行，T2 的值與修正前相同，`PaymentMethodEditorScreen` 抽出共用方法後 `toggleCardless`、`revealCardlessToggle` 與修正前等價。處理 (主對話決定)：
  - 規則與 SKILL 說「各版本引用 shadow 還是 top-level 以 `SchemaShapeGuardTests` 字面值為準」(important)：字面值在兩者形狀相同時一樣 (`PaymentMethodRecord` V15 至 V18 各引用自己的 shadow、`CategoryRecord` V15 至 V19 都引用 top-level，字面值都相同)，兩處改成看 `BuyLedgerSchema.swift` 各版本的 `models`。
  - 新 UI 測試的 `- Throws:` 仍寫比對失敗會丟錯：改掉；Then 改成等待後以 `XCTAssertEqual` 比對實際分類值 (失敗時看得到實際值，與 `QuoteFeesUITests` 的寫法一致)。
  - SKILL 樣板的 `// MARK: - Static Properties` 與拆成多行的 `.lightweight(` (pre_existing)：改成 `// MARK: - Properties` 與單行，與 `BuyLedgerSchema.swift` 一致。
  - 規則「store 全新建立時完整計畫開得起來」在 `CampaignFeatureTestSupport` 改開 target 後已沒有程式佐證：刪掉「或全新建立」。
  - `MigrationPlanThroughV17`、`MigrationPlanThroughV18` 的 Note 說完整計畫會丟 `loadIssueModelContainer`，找不到實測紀錄：主對話暫時把 `stages_V16資料庫升至V17_保留訂單照片與對帳主檔` 與 `stages_V17訂單使用主檔沒有的名稱升至V18_補建訂單來源與付款方式記錄` 改用完整計畫，兩條都丟 `loadIssueModelContainer` (NSCocoaErrorDomain 134100)，Note 成立；改完以備份還原並以 `shasum -c` 確認。
  - 真值表情境的標記只掛在 Payment flags 列的測試：其餘五列各有既有測試 (`OrderMergeFeatureTests.candidates_各種資格組合_只回傳符合資格訂單`、`LookupRenameFormFeatureTests.isDirty_輸入不同名稱_算變更`、`CampaignSummaryDeliveryTests.init_含部分到貨訂單_計入分母但不計入分子`、`OrderListFeatureClearFiltersTests` 清除後 `isActive == false`、`LocalizationCatalogSourceGuardsTests` 的 `.navigationTitle("Orders")` 案例)，不在本 change 補標記：只加標記也算改到檔，會把五個未改的檔拉進整檔對齊。
  - 只改字面值的檔中三行既有超寬 closure 簽章：維持第一輪的判定，不處理。
- 測試：
  - iPhone 17 (iOS 27.2) 完整單元測試 2,550 條，2,545 過、1 略過、1 失敗，失敗的是既有的 issue #19。補標記後重跑 `TestSuiteIntegrityTests`、`DependencyConventionScanTests`、`PaymentMethodCorrectionFeatureTests`，17 條全過。
  - `OrderEditKeyboardDismissUITests`：iPhone 17 建置並執行 2 條過，iPad Air 11-inch (M4) 以同一份產物 2 條過。
  - 受影響的 9 個 UI 類別 (`LookupManagementUITests`、`LookupManagementInputFocusUITests`、`OrderEditAddOptionUITests`、`OrderDetailUITests`、`OrderEditInputFocusUITests`、`OptionPickerInputFocusUITests`、`OptionPickerCurrencyUITests`、`RootNavigationLaunchUITests`、`RootNavigationOrientationUITests`；主對話依改到的付款方式編輯表單、Page Object 與共用元件選定)：兩台各 72 條，71 過、1 略過、0 失敗，新測試兩台都通過。略過的是既有條件：iPhone 的 `RootNavigationLaunchUITests` 側邊欄測試 (`XCTSkipUnless` regular 版面)、iPad 的 `testTapLeftToFocus_費用比例再次點左側_保留已輸入文字` (`XCTSkipIf` 數字 Popover)。
  - 第二輪修正後：新 UI 測試兩台各重跑 1 條通過；`UITestConventionScanTests`、`AccessibilityIdentifierScanTests` 21 條全過。
- 機械掃描 (改動的 Swift 檔、本 change 新增的行)：情境標記以外沒有超過 100 字元的行，沒有單行呼叫超過 3 個引數，沒有 3 個以內引數、合併後不超過 100 字元卻拆行的呼叫。
- `spectra coverage`：真值表情境 (只有 Payment flags 列有標記，見上)、付款方式分類值情境與 floor 範例都已對上測試；剩下的 missing 都是上列內容未變的既有情境。
