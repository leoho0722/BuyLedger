# 代選決定紀錄：05-shared-ledger-database

主對話在實作期間代使用者做的決定，做決定的當下就寫入。設計內容見 `design.md`，這裡只寫選擇的理由與沒有採用的做法。

每項的欄位：**決定**、**理由**、**替代／更佳做法**、**證據**。

## 流程

### P1 等 `01` 至 `04` 的收尾 PR 時，先在 repo 之外寫草稿

- 決定：PR #31 的 CI 執行期間，2.1 到 3.1 的程式先寫在暫存目錄的 `shared/` 複本並在那裡測試，PR 合併、分支切出後才搬進 repo。
- 理由：進場條件要求 Phase 1 的 change 都已合併才開工，草稿不進 repo 就不影響這個條件；CI 一次約 30 分鐘，等待期間可以先確認做法可行。
- 替代／更佳做法：等合併後才開始寫。結果相同，只是晚半小時。
- 證據：分支 `kmp/phase-2-shadow` 切自 PR #31 的合併提交 `38b5bbe2`；搬進 repo 後重跑 `./gradlew check`，0 失敗。

## 規格修正

### S1 checksum 不含商品項目的識別值

- 決定：訂單的 `items` 只寫 `name`、`quantity`、`unitPrice`；共用資料庫仍保存寫入當時的 `OrderItem.id`。
- 理由：原本的規格要寫入 `id`，但 `LedgerOrderItem` 的 `Codable` 刻意不寫出它，SwiftData 每次讀出都產生新的識別值；納入的話，同一份資料每次算出的 checksum 都不同，匯入的核對與影子期的比對永遠不會通過。
- 替代／更佳做法：改成讓 SwiftData 保存 `id`。會改變既有資料列的編碼形狀，等於替即將退役的儲存做一次 schema 變更。
- 證據：`LedgerOrderItem.swift` 的 `CodingKeys`；`.claude/rules/ios-data-layer.md`「`LedgerOrderItem` 的自訂 `Codable` 刻意不寫出 `id`」。

### S2 開團名稱不設唯一

- 決定：`Campaign.name` 沒有 `UNIQUE`，其餘主檔維持。
- 理由：原本的規格要求每一種主檔的名稱都唯一，但 `CampaignRecord` 只有 `id` 唯一，舊資料可以有同名的開團；設了唯一鍵，這種資料會讓整次匯入失敗。
- 替代／更佳做法：匯入時替同名的開團改名。會改變使用者的資料。
- 證據：`CampaignRecord.swift`；`CampaignRecordsTest` 的同名案例。

### S3 checksum 的行尾、提醒連結的第三個排序鍵與主鍵寫法

- 決定：每一行 (含最後一行) 以 U+000A 結尾，逐筆雜湊不含它；提醒連結最後以 `reminderTimestamp` 排序，主鍵寫成 `<開團編號>/<事件識別碼>`。
- 理由：規格原本沒有寫行尾，兩端各自決定會差一個位元組；提醒連結沒有唯一鍵，兩筆的開團與事件相同時，順序會跟著儲存的先後改變。
- 替代／更佳做法：沒有。
- 證據：`CampaignRecordsTest` 保存三筆開團與事件都相同的提醒。

## 對照檔與建置

### B1 `repository-scenarios` 與 `dataset/` 的對應，在產生檔案的 task 才加入

- 決定：2.1 只加 `:data` 讀取 `order-mutation`；`dataset/` 在 4.1、`repository-scenarios` 在 5.1 加入 `ParityFixtures`。
- 理由：檢查會擋下「列在對應表但沒有檔案」的項目，先加會讓中間的每次建置都失敗。
- 替代／更佳做法：放空的對照檔占位。空檔案會讓「沒有案例也算失敗」的檢查失去意義。
- 證據：`ParityFixturesTest`。

### B2 第三方套件的歸屬由 `checkModuleLayers` 檢查

- 決定：`build-logic` 加 `LibraryOwners`，寫明 Koin 只能在 `:bridge`、SQLDelight 與驅動只能在 `:data`。
- 理由：design 已要求；另把它和模組分層放在同一個檢查，違規時的訊息與執行時機一致。
- 替代／更佳做法：每個模組自己排除。新增模組時會漏。
- 證據：`LibraryOwnersTest`。

## `:data`

### D1 `DriverFactory` 是抽象類別，不是 `expect`／`actual`

- 決定：`commonMain` 宣告抽象類別，iOS 與 Android 各有一個子類別。
- 理由：Android 的驅動在電腦上的測試不能執行，要換成 JDBC；iOS 的測試也要能換成記憶體的資料庫。`expect class` 在一個 target 只能有一個實作。
- 替代／更佳做法：公開介面。任何模組都能實作，會多出另一個開啟資料庫的途徑；抽象類別配合 `internal` 建構子可以擋下。
- 證據：`TestDriverFactories`。

### D2 資料列的轉換寫在 `RecordValues`，不用 column adapter

- 決定：查詢回傳原始的字串與整數，由 `records/` 轉成值型別。
- 理由：column adapter 只拿得到欄位的值，錯誤說不出是哪一筆；規格要求資料毀損的錯誤帶出訂單編號與欄位。
- 替代／更佳做法：adapter 丟例外、外層再補編號。每個查詢都要包一層，而且清單查詢無從得知是哪一列。
- 證據：`OrderRecordsTest` 的「金額不是數字」與「子資料表的值讀不懂」。

### D3 整個資料庫只有一個 `Mutex`，操作開始後不能取消

- 決定：讀、寫、照片檔與清理共用 `DatabaseHandle` 的一個 `Mutex`；開始執行後以 `NonCancellable` 跑完。
- 理由：照片的「放檔、寫列、刪檔」要和其他寫入互斥，關閉也要等操作結束，兩個鎖會多出先後順序的問題。寫入提交之後才收到取消時，不回傳結果會讓呼叫端以為沒有寫入。
- 替代／更佳做法：讀取可以並行。個人帳本的讀取都在毫秒等級，目前看不出需要；`08` 量測後不夠快再改。
- 證據：`DatabaseHandleTest` 的「等它結束才關閉」與「途中取消仍回傳結果」；兩層 `withContext` 合併的變異會讓後者失敗。

### D4 `MigrationMetaKey` 只宣告 `06` 的鍵

- 決定：其餘 design 列出的鍵由使用它的 change 加入。
- 理由：先宣告沒有人寫入的鍵，看程式碼分不出哪些已經在用。
- 替代／更佳做法：一次宣告全部。
- 證據：design 的鍵清單仍是唯一的登記處。

### D5 清空帳本時保留 `CurrencyMetadata`

- 決定：`clearLedger` 不刪幣別名稱。
- 理由：它是可以重抓的快取，匯入不寫入它；清掉只會讓使用者在沒有網路時看不到幣別名稱。
- 替代／更佳做法：一起刪。
- 證據：`MigrationStateRepositoryTest`。

### D6 iOS 拒絕含 U+0000 的文字

- 決定：iOS 的驅動外包一層，綁定的文字含 U+0000 時丟例外，操作回傳寫入失敗。
- 理由：iOS 的 SQLite 驅動以字串結尾判斷長度，這個字元之後的內容會無聲消失；Android 不會。拒絕寫入至少看得到錯誤。
- 替代／更佳做法：改以 BLOB 綁定。欄位的型別會變，比較與排序也不同；鍵盤打不出這個字元，不值得。
- 更佳做法 (之後)：`06` 盤點正式資料時確認沒有這種文字。
- 證據：`NativeDriverFactoryTest`，改動前讀回的文字被截斷。

### D7 已開啟時再次開啟或建立，回傳 `AlreadyOpen`

- 決定：不自動關閉舊的連線。
- 理由：`06` 移開資料庫的步驟是先關閉、改名、再建立；忘記關閉時，自動處理會讓錯誤延後到資料寫錯地方才出現。
- 替代／更佳做法：自動關閉後重開。
- 證據：`DatabaseHandleTest`。

### D8 Android 的不刪檔處理先做

- 決定：Android 的驅動與探測連線都改用不刪檔的毀損處理，原本列在 `14`。
- 理由：同一個檔案已經要寫探測連線的版本，正式連線沿用同一個設定；留著預設值，`14` 之前任何人在 Android 上開啟都可能刪掉毀損的資料庫。
- 替代／更佳做法：等 `14`。
- 證據：這部分在電腦上只能編譯，執行的驗證仍在 `14` 的模擬器測試。

### D9 產生的資料庫程式放在 `data.schema` 套件

- 決定：SQLDelight 的 `packageName` 是 `com.leoho.buyledger.shared.data.schema`。
- 理由：資料列型別 (`LedgerOrder`、`Campaign`) 和 `:core-model` 的值型別同名，分開套件才看得出是哪一個。
- 替代／更佳做法：替資料表加字尾。表名依計畫要和領域名稱相同。
- 證據：`records/` 以 `as OrderRow` 匯入。

## 照片

### F1 寫入失敗時把暫存檔搬回原處

- 決定：已搬進照片目錄的新照片，在交易失敗時搬回 `.staging/`。
- 理由：呼叫端手上的路徑才能再試一次；design 原本讓它留在照片目錄等清理，使用者重試時會得到「檔案不存在」。
- 替代／更佳做法：先複製、成功後才刪暫存檔。每張照片多寫一次。
- 證據：`PhotoStorageTest`「寫入列失敗_暫存檔留在原處可以再試一次」；拿掉這一步的變異讓 6 個測試失敗。

### F2 清理只在開啟時執行，以 `openExisting` 的參數表示匯入進行中

- 決定：沒有另外的清理函式，也沒有可以開關的狀態。
- 理由：規格只要求開啟時清理；可變的狀態要由呼叫端記得關掉，忘了就永遠不清理。
- 替代／更佳做法：`setImportInProgress(Boolean)`。
- 證據：`PhotoStorageTest` 的四個清理測試。

### F3 搬移之前先把內容寫進儲存裝置

- 決定：iOS 用 `F_FULLFSYNC`，Android 用 `fsync`。
- 理由：搬移和寫入內容是兩件事，斷電時可能只留下檔名，得到大小是 0 的照片。Apple 平台的 `fsync` 只送到裝置的快取。
- 替代／更佳做法：不同步，靠大小比對發現。發現時照片已經救不回來。
- 證據：無法以測試重現斷電；依 Apple 的 `fsync(2)` 說明。

### F4 正式程式不留失敗與暫停的注入點

- 決定：測試以自己傳入的寫入步驟丟例外或等待，不加只給測試使用的建構參數。
- 理由：`PhotoFiles.write` 的寫入步驟本來就由呼叫端提供，足夠模擬中斷與並行。
- 替代／更佳做法：design 原本的寫法，加建構參數。
- 證據：`PhotoStorageTest`「寫入放好照片但還沒提交_等寫入完成才清理」。

## Checksum

決策來源：主對話。

### C1 黃金向量的第一版由另外寫的腳本產生

- 決定：依規格另外寫一支 Python 腳本產生 `dataset-checksum.json`，不進 repo；序列化的每一行由主對話對照鍵表檢查後才提交。
- 理由：由 Kotlin 或 Swift 自己產生的答案，只能證明程式和自己一致；三份各自寫的實作得到相同的結果，才有意義。
- 替代／更佳做法：由 Kotlin 產生再人工檢查。人工檢查看不出雜湊算錯。
- 證據：Kotlin 的實作第一次執行就重現全部 9 個向量，兩種 target 相同。

### C2 照片毀損寫在結果裡，不當成失敗

- 決定：`compute` 照常成功，`DatasetReport.corruptedPhotos` 列出全部毀損的照片，整體與訂單的 checksum 是 `null`。
- 理由：規格要求照片毀損時仍回報其餘紀錄的雜湊，`08` 要用它比對；回傳失敗就帶不出這些內容。`null` 讓呼叫端不可能把不完整的 checksum 拿來比對。
- 替代／更佳做法：另外定義帶有部分結果的失敗型別，呼叫端要處理兩種形狀的同一份內容。
- 證據：`DatasetChecksumTest`「十筆訂單有兩筆的照片檔不在_回報兩筆且其餘紀錄仍有雜湊」。

### C3 向量的輸入沿用既有對照檔的訂單與開團格式

- 決定：`input` 的訂單與開團用 `ParityOrder`、`ParityCampaign` 的欄位，主檔與提醒另外定義；`serialization` 是每行一個元素的陣列，不含換行。
- 理由：兩個平台已有讀寫這種格式的程式；逐行的陣列在 diff 看得出是哪一筆改變。換行由 checksum 涵蓋。
- 替代／更佳做法：整份序列化放成一個字串，改一個字整行都會列為不同。
- 證據：變異「行尾沒有換行」讓 8 個案例失敗。

## 主檔規則

決策來源：主對話。

### D1 `replaceItems` 與 `LookupCatalogKind` 不搬到共用模組

- 決定：只搬寫入規則、引用查詢與改名；整批取代清單的 `replaceItems(of:from:)` 留在 Swift。
- 理由：它只服務設定頁的畫面狀態，repository 用不到；`10` 搬畫面狀態時再決定形狀，現在搬會多出沒有呼叫端的程式。
- 替代／更佳做法：現在一起搬。7 個案例的測試數看起來對得上，但沒有人呼叫。
- 證據：Swift 的 `replaceItems` 只有設定頁的五個 Feature (`Features/Lookups/Presentation/`) 呼叫。

### D2 規則寫成擴充函式，合併時的排序由呼叫端傳入 `NameCollator`

- 決定：規則寫成 `item.violation()`、`orderSource.violation(feeItems, paymentMethods)` 這種擴充函式；會列出名稱的規則以參數接收 `NameCollator`。
- 理由：這些規則沒有狀態，不需要建立物件；排序依平台語系，`:domain` 不能自己決定。
- 替代／更佳做法：做成持有 `NameCollator` 的類別。只有兩個函式需要它，其餘函式會多一個用不到的相依。
- 證據：`OrderSourceConfigurationRulesTest`、`FeeItemRulesTest`。

### D3 主檔名稱一律以 `nameKey` 比對

- 決定：重複、引用與改名都比對 `nameKey`，不逐字比對；只差 Unicode 寫法的改名視為沒有改名。
- 理由：Swift 的 `String ==` 把兩種寫法視為相同，Kotlin 的 `==` 不會；照搬 `==` 會讓共用模組找不到引用。
- 替代／更佳做法：寫入時先把名稱轉成同一種寫法。會改變既有資料的內容，checksum 也會不同。
- 證據：變異「引用名稱逐字比對」「費用重複逐字比對」「只差寫法仍改名」都有測試失敗。
