# 帳本資料集的黃金向量

這個目錄的 `dataset-checksum.json` 是兩個平台計算帳本 checksum 的共同基準。每個案例記錄一份帳本內容，以及它的序列化、checksum、逐筆雜湊與金額合計。iOS 讀 SwiftData、共用模組讀 SQLite，兩邊都要算出和檔案完全相同的結果，checksum 才能用來判斷兩個資料庫的內容是否一致。

檔案由測試產生，**不要手改**：案例的輸入寫在 Swift 測試內，只改 JSON 會讓測試失敗。

## 格式

外層的形狀、數值與時間的寫法和 [`../parity/`](../parity/README.md) 相同，差別如下：

- **`input`** 是整個帳本，每個清單的順序就是寫入資料庫的順序。訂單與開團的欄位和 `../parity/` 相同，主檔與行事曆提醒的欄位名和 Swift 型別相同。
- **`expected.serialization`** 是資料集的每一行，不含換行。計算 checksum 時每一行都以換行 (U+000A) 結尾。
- **`expected.records`** 是每一行的 SHA-256 (不含換行)，`key` 是訂單與開團的編號、主檔的名稱，行事曆提醒是 `<開團編號>/<事件識別碼>`。
- **`expected.controlTotals`** 是依幣別的筆數與金額合計，不影響 checksum。
- **名稱與備註沒有字元限制**，可以有中文、控制字元與同一個字的兩種 Unicode 寫法。

欄位、排序與跳脫的規則在 `openspec/` 的 `ledger-dataset-checksum` 規格。

## 輸入的限制

SwiftData 讀回來的值和存進去的不同時，向量無法通過 iOS 的測試，所以案例避開這兩種值：

- **訂單的金額最多 15 位有效數字**：SwiftData 以浮點數保存有小數的金額。商品單價與費用以 JSON 保存，不受影響。
- **1987 年以前的時間只用整秒**：`Date` 以浮點數保存，較早的時間換算成毫秒可能差 1。

U+0000 也不在案例內，共用資料庫不接受這個字元。

## 執行

指令從 repo 根目錄執行，模擬器識別碼以 `mobilebuildmcp simulator list` 查詢。

比對 (平常與 CI)：

```bash
mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <模擬器識別碼> \
  --extra-args -only-testing:BuyLedgerTests/LedgerDatasetChecksumTests
```

重錄 (先重寫檔案，再比對一次)：

```bash
mobilebuildmcp simulator test \
  --project-path apps/ios/BuyLedger.xcodeproj \
  --scheme BuyLedger \
  --simulator-id <模擬器識別碼> \
  --extra-args -only-testing:BuyLedgerTests/LedgerDatasetChecksumTests \
  --json '{"testRunnerEnv":{"BL_RECORD_PARITY_FIXTURES":"1"}}'
```

Kotlin 端在 Android host 與 iOS 模擬器兩種 target 各跑一次：

```bash
cd shared && ./gradlew :data:allTests
```

## 修改規則或案例

- **改了序列化規則**，就在同一個 PR 改規格、兩邊的實作並重錄，在 PR 說明列出原因。已經有使用者的資料庫存著舊規則算出的 checksum 時，要一起處理。
- **新增案例**寫在 `apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift`，再重錄。
- **資料庫新增欄位**時，兩邊的守門測試 (`DatasetSerializationKeysTests` 與 `DatasetSerializationKeysTest`) 會失敗，直到序列化也寫出這個欄位，或寫明不需要的理由。
