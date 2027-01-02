## Summary

在 `shared/` 新增 `:data` 模組：以 SQLDelight 定義共用帳本資料庫 `BuyLedger-shared.db` (金額以正規化十進位字串、時間以 epoch 毫秒存放)、照片改存成以 SHA-256 命名的檔案並以檔案路徑跨越 Swift 與 Kotlin 的邊界、三個 repository 重現 Swift `OrderService`／`CampaignService`／`LookupService` 的寫入語意、幣別快取只提供資料原語，並定義兩端共用的資料集 checksum (含欄位清單、逐筆雜湊與控制總額)。本 change 不接進 App，資料庫只在 Kotlin 測試與 Swift 錄製測試中開啟。

## Motivation

Phase 2 的影子期要讓 SwiftData 與共用資料庫同時寫入、定期比對，Phase 3 再把共用資料庫切成主要來源。這兩步成立的前提是：

- 共用資料庫的結構能無損表示 SwiftData V19 的全部資料 (9 個實體、訂單內嵌的商品、費用快照、開團與類別名稱、合併來源、照片)。
- Kotlin repository 對同一個操作寫出的結果與回傳內容都與 Swift Service 相同，否則影子期的比對不符分不清是匯入錯誤還是寫入語意不同。
- 兩端用同一套規則算出資料集 checksum，而且欄位清單寫進規格、有守門測試，兩端同時漏掉同一欄時也會被發現。
- 照片位元組不經 Swift Export 傳遞：官方文件寫明 Kotlin 的 primitive array 在 Swift 是無法建構的 opaque 型別 (架構審查 C4)。

把結構、寫入語意與 checksum 放在接進 App 之前的獨立 change，讓它們能在沒有使用者資料的情況下以測試鎖定；`06` 的匯入與 `07` 的雙寫只負責接線。

資料安全條件：本 change 不改 App 的任何程式碼路徑，iOS 照常只讀寫 SwiftData；共用資料庫只在 Kotlin 測試與 Swift 錄製測試中以暫存檔或記憶體開啟。回退方式：revert 本 change 的 PR，App 行為不受影響 (本 change 不單獨出 build，Phase 2 的 build 在 `07` 之後)。

## Proposed Solution

- `:data` 模組 (依賴 `:core-model` 與 `:domain`，依 `02` 的模組分層表屬第 2 層)：SQLDelight 2.x，schema 的現行版本寫在 `.sq`，之後的版本以 `.sqm` 遷移檔升級，每個版本提交快照並在建置時驗證；表名與欄位名採 CamelCase；金額欄位為 TEXT 的正規化十進位字串，由紀錄對映轉成 `BigDecimal`；時間為 INTEGER 的 epoch 毫秒；編號與主檔名稱 UNIQUE (比 SwiftData 嚴格；開團名稱除外)。語法限制在 SQLite 3.32 以前 (Android API 31 至 33 的系統版本)，由 dialect 設定在建置時檢查。
- 資料庫連線由 `:data` 的 `DatabaseHandle` 單一擁有，可關閉與重開；開啟分成「只開既有」(檔案不在時不建檔) 與「建立」(只給 `:migration`)。
- 遷移相關的兩張表：`MigrationMeta` 定為鍵值表 (`key`、`value`)，`06`、`07`、`08`、`13` 用到的鍵在本 change 先列出；`MigrationIssue` 記錄匯入與比對的異常。清空帳本刪除帳本表與匯入完成標記，保留其餘狀態與異常紀錄，入口只開放給 `:migration` (`06`)。
- 訂單對主檔照 Swift 現況以名稱參照、不設外鍵；訂單的子資料 (商品、費用快照、類別、開團、合併來源、照片) 以外鍵連到訂單並隨訂單刪除。
- 照片存成 `OrderPhotos/<sha256>` 檔案，資料庫只存訂單與照片雜湊的對應與順序。跨平台的照片介面一律以檔案路徑傳遞：寫入時呼叫端把位元組寫到照片目錄下的暫存檔並交出路徑，`PhotoStore` 串流計算雜湊後原子搬移；讀取時回傳檔案路徑。放檔、交易、刪檔在同一個臨界區內序列化；清理只刪超過 7 天且刪前再確認沒有引用的檔，由啟動流程在確認匯入完成後執行；檔案不在時讀取回傳資料毀損錯誤，不回傳部分結果；另提供以雜湊核對後補回檔案的操作，給 `07`、`08` 從 SwiftData 修復照片。
- 三個 repository (`OrderRepository`、`CampaignRepository`、`LookupRepository`) 逐一對應 Swift Service 的每個操作、錯誤情況、回傳內容與排序 (日期相同時依編號)，並把 `Features/Lookups/Domain/` 與 `Features/Orders/Domain/` 的寫入規則搬到 `:domain`。`CurrencyMetadataRepository` 只提供資料原語 (讀最後更新時間、整批取代、讀全部紀錄)，過期判斷與網路留在平台端。
- 寫入語意以新的 `repository-scenarios` fixture 鎖定：Swift 測試對記憶體 SwiftData 依序呼叫 Service 操作，錄製每個操作的結果 (含回傳內容) 與最後的資料集快照；Kotlin 對暫存目錄內的資料庫檔案執行相同操作並比對。主題納入 `04` 的主題對模組對應表 (對 `:data`)。
- 資料集 checksum：規格列出每個實體的鍵、JSON 跳脫規則、時間捨去到整毫秒的規則；計算時另輸出逐筆雜湊清單與依幣別的控制總額；照片有「記錄的雜湊加檔案存在與大小」的日常模式與「重算檔案雜湊」的驗證模式。Kotlin 實作以 `shared/fixtures/dataset/` 的黃金向量驗證，Swift 的測試目標實作在本 change 就以同一組向量驗證，並以守門測試確認序列化的鍵集合等於 SwiftData record 的儲存屬性。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **訂單以外鍵參照主檔**：主檔改名時可以只改一列，但 SwiftData 的訂單以名稱存放，舊資料可能有引用不存在名稱的訂單；設外鍵會讓匯入失敗或必須捏造主檔。維持名稱參照，改名時照 Swift 的做法逐筆更新訂單，讓兩端寫入語意一致。
- **照片繼續存在資料庫 BLOB**：計畫已決定照片改存成 SHA-256 檔案；資料庫檔案維持小，備份與比對也只需要比雜湊。
- **照片以 `ByteArray` 或 `List<Byte>` 跨邊界**：前者 Swift 無法建構，後者逐元素複製並在 Kotlin 端裝箱，數百 KB 的照片會放大數倍記憶體 (架構審查 C4)；改以檔案路徑傳遞，與 `03` 的「Binary content crosses the boundary as file paths」一致。
- **金額存成整數分 (INTEGER)**：費率與部分金額有超過兩位小數的值 (例如 `0.0456`)，以整數分表示會失去精度；正規化字串可無損表示 Swift `Decimal` 的值，且與 fixture 格式相同。
- **遷移狀態放另一個檔案而不是 `MigrationMeta`**：主要來源標記確實放在共用資料庫之外 (`06` 定義的遷移狀態檔)；匯入結果與影子期統計和帳本資料同生命週期，留在資料庫內，清空時保留即可。

## Impact

- Affected specs: `shared-ledger-database` (新)、`ledger-dataset-checksum` (新)、`kmp-migration-governance` (修改：Phase 1 收尾 PR 第二次複查留下的三項建議，補上複查的停止條件與 `07` 併入 `06` 分支的寫法)
- Affected code:
  - Modified: `shared/settings.gradle.kts`、`shared/build-logic/` (`ParityFixtures` 加入 `repository-scenarios`，對照檔外掛支援讀取其他模組的主題與其他 fixture 目錄)、`shared/parity-support/` (可暫停的對照主題、照片雜湊)、`shared/gradle/libs.versions.toml`、`shared/domain/` (寫入規則)、`shared/core-model/` (主檔清單與行事曆提醒的值型別)、`.github/workflows/ci.yml` (實機架構的連結、遷移驗證與快照檢查)、`shared/bridge/build.gradle.kts`、root 與 `apps/ios/` 的 `README.md`、root `CLAUDE.md`、`shared/README.md`、`shared/CLAUDE.md`、`.claude/rules/` (`ios-data-layer.md`、`ios-unit-tests.md`)、`shared/fixtures/parity/README.md`、`apps/ios/BuyLedgerTests/Parity/` (repository 情境錄製、測試目標內的資料集序列化)
  - New: `shared/data/`、`shared/fixtures/parity/repository-scenarios.json`、`shared/fixtures/dataset/` (checksum 黃金向量)、`apps/ios/BuyLedgerTests/Parity/Dataset/`、`apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/`、`apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift`
  - Removed: 無
