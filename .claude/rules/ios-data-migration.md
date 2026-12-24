---
paths:
  - "apps/ios/BuyLedger/Core/Migration/**"
  - "apps/ios/BuyLedger/Core/SharedBridge/**"
  - "apps/ios/BuyLedger/App/Migration/**"
  - "apps/ios/BuyLedger/App/AppLaunchConfigurator.swift"
  - "apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/**"
  - "apps/ios/BuyLedger/Features/*/Data/*Mirror.swift"
  - "apps/ios/BuyLedger/Features/*/Data/*Service.swift"
  - "apps/ios/BuyLedgerTests/Core/Migration/**"
---

# iOS 資料遷移 (SwiftData → 共用資料庫)

- **匯入、比對與重試只讀 SwiftData，不得寫入它的檔案**：SwiftData 仍是主要來源，匯入中途失敗或結果有誤時，帳本必須和匯入前相同；讀取一律經 `buyLedgerDatabase.read`。
  - 只有 `ReverseAlignment` 可以寫入 SwiftData (`MigrationOwnershipScanTests` 守門)，而且只在主內容出現之前執行：這時沒有其他寫入，做完才能確認兩邊相同。
- **沒有匯入完成標記的共用資料庫一律視為不在，不得寫回 SwiftData 或拿來還原**：它可能只寫到一半，當成準則會刪掉 SwiftData 的資料。同樣地，一邊沒有訂單而另一邊有時，由使用者決定，不自動清空任何一邊。
- **改變主要來源、移開或還原共用資料庫時，一律先寫狀態檔再動資料**：先動資料，中斷後下次啟動會把新建立的空資料庫或只寫了一部分的那邊當成完整的來源。新增步驟時，在 `LandingStop`、`ContinuationStop` 或 `MoveAsideStep` 補上中斷的位置。
- **主內容出現之後，共用資料庫只經 `LedgerPreparer.currentAccess()` 開啟** (之前由 `LaunchPreparation` 開啟並計次)：它先看狀態檔與之前開啟時終止的次數；直接開啟會讓一開啟就當掉的檔案每次啟動都當掉，也會在還沒移開時建立出新的空資料庫。
- **`LaunchDecision` 只放純判斷，每個步驟在同一次啟動最多執行一次** (`LaunchFacts.attemptedSteps`)：重複要求同一步，啟動就不會結束。新增阻擋原因時一定要有出口：`LaunchBlockReason.resolutions` 只有較新版本寫入的狀態檔可以是空的。
- **`MigrationEngine`、`MigrationStateStore` 與 `MigrationAssembly` 每個行程只建立一個** (`MigrationOwnershipScanTests` 守門)：引擎有兩個就會同時改同一批檔案，狀態檔有兩份記憶體副本就會互相蓋掉。
- **遷移狀態檔與序號檔只經 `MigrationStateStore` 的方法更新欄位，不整份覆寫**：檔案內不認得的欄位要保留，回退到舊版 App 時才不會刪掉新版寫入的內容。
  - 2.7.0 仍是回退目標時 `schemaVersion` 維持 1，只能新增欄位，不改既有欄位的名稱與意義：版本較新的狀態檔，2.7.0 會拒絕使用。
  - 檔案存在但讀不出內容時不推斷也不改寫：裡面可能記著共用資料庫是主要來源。
- **計算被中斷的匯入時，在開始之前就寫進狀態檔**：匯入讓 App 終止時，之後才寫的次數不會留下，每次啟動都會重做。
- **測試專用的分支不寫在正式路徑**：略過冷備份只能用 `LegacyStoreSource.inMemory`，它只存在於 Debug build。
- **遷移的遠端紀錄只送 `MigrationSummary` 各種摘要的欄位**，不加入名稱、備註、金額、訂單編號與檔案路徑：遙測會離開裝置。
- **App 記錄的問題代碼一律加進 `MigrationFindingCode`，不直接寫字串，也不改名**：狀態頁的說明由 `MigrationIssueKindTests` 逐一檢查這份清單，寫在別處的代碼沒有測試會失敗，狀態頁只會顯示「其他問題」；代碼保存在共用資料庫，改名後舊的紀錄找不到說明。
- **訂單、開團與主檔的寫入都經由 `liveValue` 的鏡像，`.swiftData(database:)` 只能出現在 Service 主檔與 `<Feature>Mirror`** (`MigrationOwnershipScanTests` 守門)：直接使用只寫 SwiftData 的版本，那筆寫入不會在共用資料庫重做，下次比對就會重建共用資料庫。
  - 要不要在共用資料庫重做只由 `LedgerWriteCoordinator` 的許可決定，Service 與 Feature 不自己判斷遷移的階段。
  - 新增或修改寫入操作時，Kotlin repository、`repository-scenarios`、`Shared…Adapter` 與讀取探針在同一個 PR 補上：少了任何一個，重做的結果就和 SwiftData 不同，或者沒有測試會發現。
  - `CurrencyMetadataService` 不重做：它是可以重新下載的快取，不屬於帳本。
