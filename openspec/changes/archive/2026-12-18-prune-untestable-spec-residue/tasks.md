清理 `prune-untestable-migration-scenarios` 的 Non-Goals 留下的三項規格殘留。規格改動已寫在本 change 的兩份 delta spec，archive 時套用；本檔的任務負責確認沒有其他地方依賴被移除的內容、替 MODIFIED 需求帶進 delta 的情境補上測試標註，以及確認 delta 套用後的結果。

使用者 2026-12-18 要求開本 change，並逐項選定作法：照片需求併入「Order collection reads exclude photo bytes」(原選「改名並改寫」，主對話查到重複後使用者改選)、CloudKit 需求移除、「A later release can still open the preserved store」情境移除。分支由主對話代定：apply 時從 `main` (`556c456b`) 開 `features/prune-untestable-spec-residue`。本 change 規劃完成後已 park (暫存到 `.git/spectra-app/changes/`)，apply 開始時先 `spectra unpark prune-untestable-spec-residue`：1.1 預期命中的 change 目錄與 3.2 要讀的檔案在 unpark 後才回到 `openspec/changes/`，3.1 的 archive 預覽在 park 狀態下也會被 `change_parked` 擋下。

平行組與分工 (不改 production code；測試檔只加註解行)：

- **組 A (確認依賴)**：1.1、1.2 由主對話執行，都不改檔、互不依賴，可同時進行。
- **組 B (測試標註)**：2.1、2.2、2.3 各改一個測試檔、檔案不重疊，彼此可平行，也可與組 A 同時進行。實作者依當下 `hc ls` 挑選，沒有實作終端時派 `haiku-max-implementer` 子代理 (內容明確、只加註解)；實作者只跑 `swiftc -parse`，測試由主對話在組 B 全部完成後執行。
- **組 C (套用結果與審查)**：3.1 在組 A、組 B 之後，理由是覆蓋檢查要讀到組 B 的標註，且 1.1 或 1.2 不通過時要先回頭改 delta；3.2 在 3.1 之後，理由是審查對象為套用預覽確認過的最終內容。3.2 的審查者依當下 `hc ls` 挑選未參與實作的 agent，沒有時派 `opus-xhigh-reviewer` 子代理；主對話同時審查。

標註一律寫成 `// spectra-scenario: <capability> / <scenario>`，放在該測試的 `///` 文件註解上方 (與 `SchemaMigrationTests`、`PersistenceRecoveryTests` 既有標註相同位置)，每條情境一行。

## 1. 確認沒有其他地方依賴被移除的內容

- [x] 1.1 確認除了主規格、archive 與本 change 目錄之外，repo 內沒有任何測試、規則檔、SKILL、README 或其他主規格以名稱引用被移除的需求「Order photo bytes live outside the order row」、「CloudKit sync invalidates per-device removal safety」與情境「Reading an order without its photos loads no payloads」、「Payload relocation is transparent to callers」、「Enabling sync requires re-evaluation」、「A later release can still open the preserved store」，也沒有 `spectra-scenario` 標註指向它們。驗證：`git grep --untracked -n -e 'Order photo bytes live outside' -e 'CloudKit sync invalidates' -e 'Reading an order without its photos' -e 'Payload relocation is transparent' -e 'Enabling sync requires re-evaluation' -e 'A later release can still open'` 的結果只落在 `openspec/specs/order-photo-attachments/spec.md`、`openspec/specs/schema-migration-plan/spec.md`、`openspec/changes/archive/` 與 `openspec/changes/prune-untestable-spec-residue/`。命中其他位置時記錄位置並回報，不在本任務內修改。
- [x] 1.2 確認被移除的作業規則仍寫在規則檔與 README：`.claude/rules/ios-data-layer.md`「Schema 與遷移」的「移除舊版本會抬高 floor」條目有「『已在 target 就安全』是單一裝置的結論，建立在 CloudKit `.disabled` 上；啟用同步前要重新評估」；「訂單寫入」的「照片位元組不隨訂單列常駐」條目寫明 `OrderService.fetchOrders` 與費用項目改名改寫訂單共用 `OrderRecord.propertiesToFetchExcludingPhotos`；`apps/ios/README.md` 寫明 CloudKit 同步介面只預留。驗證：內容審視，三處都找得到；任一處不在時回報，補寫不在本 change 範圍內。

## 2. 替 MODIFIED 需求的情境補測試標註

- [x] 2.1 `apps/ios/BuyLedgerTests/Features/Orders/OrderServiceReadsTests.swift` 的三個既有測試標明各自驗證「Order collection reads exclude photo bytes」的哪條情境：`fetchOrders_讀取清單_不載入照片位元組()` 標 `order-photo-attachments / Collection read carries no photo bytes`，`fetchOrderPhotos_多張照片_保留儲存順序()` 標 `order-photo-attachments / Photos are retrievable by order identifier`，`fetchOrderPhotos_查無訂單_回傳空陣列()` 標 `order-photo-attachments / Requesting photos for an unknown order is not an error`。只加註解行，測試內容與文件註解不變。驗證：實作者回報前 `swiftc -parse` 該檔通過；`git diff HEAD -- apps/ios/BuyLedgerTests/Features/Orders/OrderServiceReadsTests.swift` 只有三行新增的註解；主對話跑 `OrderServiceReadsTests` 0 失敗且執行數大於 0。
- [x] 2.2 `apps/ios/BuyLedgerTests/Guards/OrderServicePropertiesToFetchTests.swift` 的 `propertiesToFetchExcludingPhotos_清單與呼叫端共用_包含除照片外全部欄位()` 標 `order-photo-attachments / Rewriting orders for a renamed fee item reads no photo bytes`：該測試斷言共用清單等於目標 schema 的 `OrderRecord` 全部屬性扣掉 `photos`，並比對原始碼確認 `FeeItemRecords.swift` 內有 `descriptor.propertiesToFetch = OrderRecord.propertiesToFetchExcludingPhotos`，對應情境的 THEN。它只確認該檔內出現這行宣告，分辨不出屬於哪一處讀取；該檔目前只有費用項目改名一處讀取訂單，這個限制記在 proposal「Proposed Solution」。只加一行註解。驗證：實作者回報前 `swiftc -parse` 該檔通過；`git diff HEAD -- apps/ios/BuyLedgerTests/Guards/OrderServicePropertiesToFetchTests.swift` 只有一行新增的註解；主對話跑 `OrderServicePropertiesToFetchTests` 0 失敗且執行數大於 0 (守門測試會讀原始碼，執行期間不改檔)。
- [x] 2.3 `apps/ios/BuyLedgerTests/Core/Persistence/PersistenceRecoveryTests.swift` 的 `makeBootstrapForTesting_資料庫無法遷移_原地保留資料庫()` 標 `schema-migration-plan / Store below the floor has no migration path` 與 `schema-migration-plan / Persistence fallback preserves an unmigratable store` 兩行：該測試以只含一個 `LegacyRecord`、版本號標為 14 (低於 floor V16) 的替身 schema 建立 store，呼叫 `PersistenceContainer.makeBootstrapForTesting(storeURL:)`，斷言狀態不是 `.healthy`、store 檔案逐位元組不變、沒有產生 `Recovered-` 備份。「ModelContainer 初始化拋錯」是間接驗證 (`makeBootstrap` 只在建立磁碟容器拋錯時回報 `.degraded`)，沒有檢查錯誤原因；「改用記憶體容器」與「呈現給使用者」沒有直接斷言，已記在 proposal「Non-Goals」，本任務不補斷言。只加註解行。驗證：實作者回報前 `swiftc -parse` 該檔通過；`git diff HEAD -- apps/ios/BuyLedgerTests/Core/Persistence/PersistenceRecoveryTests.swift` 只有兩行新增的註解；主對話跑 `PersistenceRecoveryTests` 0 失敗且執行數大於 0。

## 3. 規格套用結果與審查

- [x] 3.1 [after: 1.1, 1.2, 2.1, 2.2, 2.3] 確認 delta spec 套用後：「Order collection reads exclude photo bytes」原有三句與三條情境逐字不變，只多一句「The read that rewrites order fee entries when a fee item is renamed SHALL likewise…」與情境「Rewriting orders for a renamed fee item reads no photo bytes」；「Removing pre-floor schema versions is a one-way operation」的本文與另兩條情境逐字不變，只少了「A later release can still open the preserved store」；兩條 REMOVED 需求整條移除。驗證：`spectra validate prune-untestable-spec-residue` 通過；`spectra archive prune-untestable-spec-residue --preview --json` 沒有 blocker，兩個 capability 各列 1 條 MODIFIED 與 1 條 REMOVED；內容審視兩份 delta 的 MODIFIED 區塊與主規格原文，差異只有上述增刪；`spectra coverage prune-untestable-spec-residue --json` 列出 6 條情境全部 annotated、missing 0。
- [x] 3.2 [after: 3.1] 審查 delta spec、proposal 與三個測試檔的標註：移除與併入的理由與 proposal「Motivation」逐條對得上；REMOVED 的 **Migration** 指到的需求與規則檔條目確實存在；MODIFIED 沒有漏抄或改動保留的文字；每行標註的 capability 與情境名稱與 delta 逐字相同，標註的測試確實斷言該情境的 THEN，位置與既有標註一致。驗證：審查者與主對話各自讀 `openspec/changes/prune-untestable-spec-residue/` 全部檔案與三個測試檔的 `git diff HEAD`，比對主規格原文，合併取捨後的處理結果記在本檔尾端，標明每項由誰提出、由誰決定。

## 規劃審查紀錄

使用者要求送 `opus-xhigh-reviewer` 審查規劃，審查者以子代理唯讀審查，主對話同時審查。審查前後比對檔案雜湊，審查者沒有改動任何檔案。處理結果：

- **新句範圍過寬** (主對話與審查者各自提出)：原句要求「每一個不需要照片的訂單讀取」都排除照片，但主檔改名、付款方式編輯、開團、批次儲存的讀取都讀整列。使用者選定收窄到費用項目改名一條讀取，proposal 寫明這是需求範圍縮小。
- **情境 3 的否決依據過強** (審查者提出)：原 proposal 寫「要測『之後能開』必須改 production code」，但在 SwiftData 層用測試專用計畫可以不改 production code 測。使用者得知修正後仍選定移除情境；proposal 改寫依據，Alternatives 補上 SwiftData 層測試與否決理由。
- **2.3 標註的描述** (審查者提出)：測試用的是替身 schema，初始化拋錯是間接驗證，沒有斷言改用記憶體容器。使用者選定照修：proposal 與 2.3 如實改寫，Non-Goals 補上未直接驗到的兩處。
- **新情境的 WHEN 與守門測試的限制** (審查者提出)：改寫用的讀取是先讀全部訂單再篩選，守門測試只比對宣告字串。使用者選定照修：WHEN 改寫，限制記在 proposal 與 2.2。
- **park 狀態** (審查者提出)：使用者選定照修，開頭寫明 apply 時先 unpark。
- **`git diff HEAD` 未限定檔案** (審查者提出)：組 B 平行時會看到其他任務的改動。使用者選定照修，2.1 至 2.3 改為限定該測試檔。

## 實作紀錄

- **2.1 至 2.3 的實作**：三個測試檔的標註由 `haiku-max-implementer` 子代理各自加入 (主對話依規劃指派)，三次 `swiftc -parse` 都通過；主對話核對三個檔的 `git diff HEAD` 只有新增的註解行。
- **2.1 至 2.3 的測試沒有在本機跑完** (主對話執行)：在 iPhone 17 iOS 27.2 模擬器 (`03FF6587`) 跑三個類別，三次都沒有結果。第一次與第三次在建置完成後，卡在啟動測試用 App；第二次因模擬器內 testmanagerd 的 socket 目錄已被清掉而失敗。重開模擬器後，iPhone 17 與 iPad Air (M4) 都無法啟動系統「設定」App，判斷是 Mac 端 CoreSimulatorService 異常；本 change 沒有重啟該服務。
- **2.1 至 2.3 改以下列依據勾選** (主對話提出，使用者同意)，三個類別的執行交由 PR 的 CI：
  - 改動只有註解：三個檔的 `git diff HEAD` 依序是 3、1、2 行新增註解，沒有刪除。
  - 已建置成功：第三次執行完成了整個專案與 `BuyLedgerTests` 的建置，產物內有 `BuyLedgerTests.xctest`；三個測試檔在這次建置之前就已修改，整個 target 編譯通過涵蓋了語法檢查。
  - 守門測試不受註解影響：會掃描 `BuyLedgerTests` 原始碼的有兩個，`TestSuiteIntegrityTests` 跳過註解行，`DependencyConventionScanTests` 比對前先清掉註解與字串；`OrderServicePropertiesToFetchTests` 比對的是 `FeeItemRecords.swift` 等正式原始碼。
  - CI 的 `ios-unit-tests` 跑 `BuyLedgerTests` 中 snapshot 與效能測試以外的全部測試，包含這三個類別；結果記在 PR 的「驗證」章節。

## 實作審查紀錄

3.2 由 `opus-xhigh-reviewer` 子代理唯讀審查 (當下 `hc ls` 沒有 BuyLedger 的審查終端，實作者是 `haiku-max-implementer` 子代理)，主對話同時審查。審查前後比對檔案雜湊，審查者沒有改動任何檔案。審查者與主對話都確認：MODIFIED 區塊相對主規格只有預期的增刪；6 行標註的名稱與 delta 逐字相同，被標註的測試斷言了情境的 THEN，位置與既有標註一致；REMOVED 的 **Migration** 指到的需求與規則檔條目都存在；超過 100 字元的 3 行標註依 ios-dev-kit `formatting.md` 的標記註解規則維持一行，不算違規。沒有必修項目，審查者提出的 5 項建議經主對話查證屬實，使用者選定全部照修：

- **移除理由與程式碼不完全相符** (審查者提出)：遷移時回填費用的讀取 (`FeeBackfillRecords.fillMissing(in:)`) 也排除照片。REMOVED 的 **Reason** 改成 App 執行期只有兩條讀取排除照片，proposal 同步改寫並補上這條遷移讀取。
- **實作紀錄漏了一個掃描測試檔的守門測試** (審查者提出)：補上 `DependencyConventionScanTests`，結論不變。
- **實作紀錄沒寫實作者與語法檢查** (審查者提出)：補上實作者，以及整個 target 編譯通過涵蓋語法檢查。
- **「covered」說得太滿** (審查者提出)：被移除的情境「Reading an order without its photos loads no payloads」原本涵蓋所有不要求照片的讀取，現在只有兩條讀取有對應情境，REMOVED 的 **Reason** 改成 superseded by。
- **開頭「改選」的主詞不明** (審查者提出)：改成「主對話查到重複後使用者改選」。
