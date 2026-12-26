## Context

- KMP 遷移第 8 個 change，Phase 3 唯一的 change。工作分支 `kmp/phase-3-primary-switch`，在閘門成立之前自 `kmp/phase-2-shadow` 的頂端切出，`07` 合併後併入 `features/kmp-3.0.0`；合併後出 2.8.0。
- 進場條件 (`kmp-migration-governance`)：2.7.0 的影子期走完一輪完整代購 (開團、接單、對帳)，並涵蓋新增與更換照片、修改訂單、改狀態、合併與刪除訂單，最後一個操作之後的比對兩邊相同，每次比對都零不符或每個不符都有記錄的原因與修正，不設天數 (使用者決定 (2026-12-25)，理由見 `decisions.md` 的 G5)。資料來源是 `07` 狀態頁的影子期統計 (使用者回報) 與 Crashlytics 的比對摘要。另依「Every rollback target build stays installable」，本 change 的回退目標 2.7.0 要記錄上傳日與到期日。
- `06`、`07` 已提供 (2.7.0 內)：
  - 遷移狀態檔 `BuyLedger-migration-state.json` (`primaryStore`、`everSharedPrimary`、`pendingMoveAside`、`writerBuild`、`landedAt`、`switchedAt`) 與序號檔 `BuyLedger-migration-sequence.json` (兩個寫入序號)，由 `MigrationStateStore` 單一擁有；狀態檔不在時以 `MigrationMeta` 的 `primarySwitchedAt` 與 `landedAt` 推斷。本 change 新增選填欄位 `lastSwitchAttemptSourceChecksum`，`schemaVersion` 維持 1；2.7.0 改寫狀態檔時會保留不認得的欄位。
  - `MigrationEngine`：單一背景工作依序執行長工作 (比對、重建、落地)。`LedgerWriteCoordinator`：依序執行每一筆寫入與取快照，寫入許可決定另一邊的處理方式；寫入佇列裡的工作不等待另一邊。
  - `LedgerReset`：就地清空 (SwiftData 為主要來源時的重跑與重建) 或移開 (只在根畫面之前，先寫狀態檔、後搬檔案)。
  - 匯入完成標記與帳本列同一個交易寫入與刪除，有標記才代表共用資料庫已填入資料。
  - 三個 Service 一律組成 `mirrored`，`previewValue` 已是明確的 `.swiftData(database:)`；`CurrencyMetadataService` 不鏡像。
  - 每日比對 (checksum、逐筆雜湊、控制總額、讀取探針)、`ReverseAlignment` (以共用資料庫為準分批對齊 SwiftData，含護欄與補照片)、回退落地程序、根畫面的 `preparing` 與 `blocked` 狀態與各原因的動作。
- iOS 現況 (2026-12-22 讀碼)：
  - `PersistenceContainer.bootstrap` 以 `static let` 保存 production 容器；SwiftData 開啟失敗時退到空的記憶體容器 (`PersistenceContainer.swift`)，`BuyLedgerDatabaseKey.liveValue` 直接用它，App 是否被擋只看這個狀態 (`AppLaunchConfigurator.swift`)。`apps/ios/CLAUDE.md`「過渡例外」已記下要改由 App 進入點建立並注入。
  - `order-photo-attachments` 的「Order collection reads exclude photo bytes」以 SwiftData 的 `propertiesToFetch` 描述；`OrderServicePropertiesToFetchTests` 守門。
  - `OrderService.saveOrder`、`saveOrders` 對不存在的編號會以 `OrderRecord(order:)` 連照片一起插入。
- 架構審查 (2026-12-22) 與本 change 有關的項目：回退與再升級 (C1、C2)、切換後仍可清空主要來源 (C3)、主要來源由依賴第一次求值決定 (I3)、啟動中狀態不存在與重試規則 (I4)、讀取路徑沒被驗證 (I5)、幣別快取 (I8)、切換後 SwiftData 打不開 (I12)、平行組與 `[after:]` (I15)、回退目標的生命週期與持久化值的形狀 (I17)、`schema-migration-plan` 的時點 (M1)、`saveOrder` 的插入分支帶照片 (M6)、對齊與整批讀取沒有上限或效能驗收 (M7)。原始報告不進 repo，修正寫在下方各節。
- 第二輪架構審查 (2026-12-22) 與本 change 有關的項目：移開共用資料庫的順序與完成標記、切換後裝回 2.6.0 以下的寫入會被靜默刪除、回退沒有用凍結的 2.7.0 演練、缺一個照片檔就永久停止寫回、幣別快取複製的順序、共用資料庫是否在裝置備份內。修正同樣寫在下方各節。

## Goals / Non-Goals

**Goals:**

- 2.8.0 起使用者讀寫的資料來自共用資料庫。
- 裝回 2.7.0 在 Phase 3 期間的任何時點都能得到完整資料 (由 `07` 的落地程序保證)，回退後再升級也不遺失回退期間的寫入。
- 切換、反向寫回、對齊的任何失敗都不讓使用者遺失資料，切換後的主要來源不會被清空或重建；任何兩步之間中斷，下次啟動都能接著完成。
- 回退與再升級用實際上架的 2.7.0 演練過，不只在本 change 的程式碼裡模擬。

**Non-Goals:**

- 不停止反向寫回 (屬 `13`)。
- 不改畫面或 Feature (Phase 4)。
- 不升共用資料庫的 schema，也不新增持久化值的形狀。

## Decisions

### 主要來源由 build 常數與遷移狀態共同決定

- `PrimaryLedgerStore.current` 是 `static let` 常數，只由組裝根讀取，2.8.0 為 `.shared`；沒有 UI 開關、沒有遠端設定。開發期間先維持 `.swiftData`，切換、寫回與對齊都接好之後才改。
- 常數為 `.shared` 的 build 在根畫面之前依下表決定做什麼，由上往下，先成立的先處理：

| 順序 | 情況 | 處置 |
| --- | --- | --- |
| 1 | 狀態檔的 `schemaVersion` 高於 1 | `07` 的 `newerState` 阻擋畫面，不寫任何檔 |
| 2 | 狀態檔讀不到 | `07` 的 `stateFileUnavailable` 阻擋畫面 |
| 3 | 沒有狀態檔，或之前推斷時讀不到 `MigrationMeta` | 開啟共用資料庫，以 `MigrationMeta` 推斷主要來源，再依下面各列判斷；啟動準備已經連續 3 次沒做完時不開啟，不能推斷 |
| 4 | `primaryStore = shared`，共用資料庫不可用，或啟動準備連續 3 次沒做完 | 阻擋 (見「共用資料庫打不開時擋住一般介面」) |
| 5 | `primaryStore = shared` | 共用資料庫為主要來源，不跑切換程序；先補寫 `MigrationMeta` 並清除未完成的落地紀錄 (見下) |
| 6 | `primaryStore = swiftData`，SwiftData 為 degraded | 既有的 PersistenceFailure 畫面 |
| 7 | `primaryStore = swiftData`，而且 `07` 的判斷表有別的處置：啟動準備暫停、`pendingMoveAside`、共用資料庫壞掉、落地紀錄要補寫、SwiftData 沒有訂單而共用資料庫有 | 沿用 `07`，順序不變 |
| 8 | 其餘，含沒有共用資料庫與落地之後 | 匯入連續失敗 3 次或中斷 5 次時進入一般介面並顯示需要處理；共用資料庫的 `quick_check` 不是 `ok` 時先移開 (`07` 的份數上限不變)；份數到了上限或讀不到 SwiftData 的訂單數時不移開，進入一般介面；否則執行切換程序 |

- 「共用資料庫不可用」與 `07` 同一個定義：檔案不在、打不開、`quick_check` 不是 `ok`、沒有匯入完成標記，或訂單數為 0 而 SwiftData 的訂單數不為 0 (SwiftData 打不開時略過最後一項)。沒有完成標記時不補寫切換時間，也不對齊。
- 第 5 列的補寫：`MigrationMeta.primarySwitchedAt` 不存在或早於狀態檔的 `switchedAt` 時 (改寫狀態檔之後中斷) 補寫同一個時間。`landingAttemptCount`、`landingBackupName` 或 `landingStop` 任一鍵存在時 (在 2.7.0 落地到一半又裝回本 build)，SwiftData 可能已被改寫一部分而兩個序號仍然相等，所以先把兩邊標記為未確認，再清除這三個鍵，啟動時立刻對齊。
- SwiftData 沒有訂單時的兩個選項在本 build 的後續：「用共用資料庫的資料還原」先把兩邊標記為未確認，再於一次原子寫入內記錄切換 (`primaryStore = shared`、`everSharedPrimary = true`、`switchedAt`，時間同樣晚於兩邊的 `landedAt`)，記錄之前先複製幣別快取 (失敗不擋還原)，之後與第 5 列相同，啟動時的對齊讓 SwiftData 由共用資料庫填滿；「維持空白並繼續」就地清空共用資料庫後執行切換程序。
- 第 3 列的「推斷時讀不到」：狀態檔遺失而共用資料庫也打不開時，`07` 先推斷為 `shared` 並擋住一般介面。這種狀態檔沒有 `switchedAt`，之後讀得到 `MigrationMeta` 的第一次啟動或重試要先重新推斷，否則從沒切換過的裝置會被當成已切換，SwiftData 之後新增的訂單會在落地或對齊時被刪除。
- 第 8 列先檢查再切換：切換之後才發現毀損時只能由使用者選擇；切換之前 SwiftData 仍是主要來源，移開再重新匯入不會遺失資料。份數到了上限時，狀態頁說明已停止自動處理；使用者按「重新檢查」會記下移開，下次啟動不看份數就移開並切換。SwiftData 沒有訂單而共用資料庫有時，重新檢查也不移開，由使用者在阻擋畫面選擇。
- 常數 `.swiftData` (若之後的 build 把常數切回)：沿用 `07` 的啟動判斷與落地程序，與裝回 2.7.0 相同。
- 三個 Service 的 `mirrored` 方向由 `LedgerWriteCoordinator` 保存：啟動準備結束、一般介面出現之前設定一次，執行期間不變，讀取也走同一邊。不在每次寫入時讀狀態檔，否則檔案變成讀不到時方向會翻回 SwiftData。
- 決策來源：build 常數、不給開關是計畫的決定；與遷移狀態共同決定、常數切回時沿用落地程序由主對話代選；完成標記的前提與判斷順序依第二輪審查建議，順序表由主對話代選。未採用「只靠 build 常數與一次寫入的切換標記」：回退到 2.7.0 再升級時標記還在，會跳過比對並讓回退期間的寫入消失。

### 切換程序在根畫面前完成並有明確的重試規則

- 切換程序是啟動準備 (`LaunchPreparation`) 的一個步驟，在 `07` 的 `preparing` 狀態下執行，全程沒有寫入，一般介面的 `.task` 在完成後才送出：
  1. 匯入未完成時先跑 `06` 的匯入 (SwiftData 仍是主要來源)。匯入的前提不成立 (例如空間不足、移開還沒做完) 或匯入失敗時中止切換，以 SwiftData 為主要來源進入一般介面，不停在準備中畫面；共用資料庫開著時記錄 `primarySwitchAborted`，沒有開啟時由狀態頁與摘要說明原因。
  2. 清空 secondary 佇列，以 `07` 的比對比較兩邊 (checksum、逐筆雜湊、控制總額、讀取探針)。
  3. 相同時依序寫入，每一步都可以重做：
     1. 把 SwiftData 的幣別快取複製到共用資料庫 (見「幣別快取在切換時複製，之後由 Swift 維護」)。
     2. 在一次原子寫入內改狀態檔：`primaryStore = shared`、`everSharedPrimary = true`、`switchedAt`、`writerBuild`。這一次寫入是切換是否完成的唯一分界。`switchedAt` 必須晚於狀態檔與 `MigrationMeta` 的 `landedAt`，裝置時間倒退時取較晚的 `landedAt` 加 1 毫秒，否則狀態檔遺失時會推斷成 SwiftData。
     3. 寫 `MigrationMeta.primarySwitchedAt` (同一個時間) 與 `primarySwitchChecksum`，並清除 `landingAttemptCount`、`landingBackupName` 與 `landingStop`：2.7.0 落地到最後一步之前終止時，這三個鍵可能還在，留著會讓下一次落地沿用舊的次數與冷備份。
  4. 不同：記下差異，經 `LedgerReset.clearLedger` 就地清空共用資料庫並匯入，再比一次；仍不同則維持 SwiftData 為主要來源，記錄 `primarySwitchAborted` 與差異，狀態頁顯示需要處理，狀態檔記下 `lastSwitchAttemptSourceChecksum`。中止之後停止在另一邊重做，只寫 SwiftData，下次冷啟動再試。
  5. 資料相同、只有讀取結果或合計不同時，重建的結果不會改變，所以中止而不重建。資料與讀取都相同、只有過去的寫入疑點時可以切換。
- 狀態檔寫入失敗又無法還原原本的內容時，視為讀不到狀態檔並顯示 `07` 的阻擋畫面；重試時重新讀取檔案，以實際內容繼續。
- 中斷：第 3 步的狀態檔寫入之前中斷，下次啟動整個程序重跑；寫入之後中斷，下次啟動依「主要來源由 build 常數與遷移狀態共同決定」的第 5 列補寫。
- 重試：中止或中斷後，每次冷啟動重試一次；SwiftData 的 checksum 等於 `lastSwitchAttemptSourceChecksum` 時只比對、不重建 (同一份資料重建的結果相同)。匯入連續失敗 3 次或中斷 5 次之後不再自動執行，由使用者在狀態頁重新檢查。
- 準備中畫面一開始就說明請保持 App 開啟，不提供略過。耗時以 2.8.0 的遠端摘要確認。
- 決策來源：依架構審查建議，重試規則與寫入順序由主對話代選；幣別快取先複製再寫狀態檔依第二輪審查建議 (原本排在寫狀態檔之後，中斷後不會補，離線時幣別清單是空的)。

### 持久層由 App 進入點建立並注入

- 根畫面要在第一次繪製前知道兩個來源的狀態 (SwiftData 的 healthy／degraded、共用資料庫能不能用)，`13` 還需要不碰 SwiftData 的啟動路徑；`apps/ios/CLAUDE.md`「過渡例外」已記下 `PersistenceContainer.bootstrap` 要改由 App 進入點建立並注入。
- `BuyLedgerApp` 建立 `LaunchPersistence` (SwiftData 的 bootstrap 結果與檔案位置；共用資料庫仍由 `LaunchPreparation` 開啟)，經依賴注入給 `BuyLedgerDatabaseKey`、引擎與 `AppLaunchConfigurator`；UI 測試依 `-BLUITest` 判斷由 harness 提供。`static let` 容器移除，每個行程仍只解析一次 (`persistence-failure-recovery`「A single production container is resolved once per process」)。
- 驗收照「過渡例外」列的三點：`BuyLedgerApp.init` 與 `AppDelegate` 設定的執行順序、degraded 時的復原與畫面切換、UI 測試 harness 不重複準備同一個依賴。完成後刪除「過渡例外」中這一條。
- 決策來源：依架構審查建議；放在本 change 做是使用者決定 (2026-12-22)，接受主對話代選 (未採用「另開 change 先做」：多一個 change 與一次發版)。

### 反向寫回經引擎依序處理，照片以路徑交給共用資料庫

- `sharedPrimary` 時，寫入許可讓共用資料庫在前：寫入前加一並寫入 `writeIntentSequence`，共用資料庫成功後回傳給呼叫端，寫回 SwiftData 完成後寫入 `secondaryAppliedSequence` (兩個序號在 `06` 的序號檔)。寫回失敗不讓使用者的操作失敗。共用資料庫已提交但讀不懂它回傳的結果時，回報失敗並標記為未確認，要求比對。啟動時兩個序號不等就立刻對齊 (不等隔天)。
- 照片：Swift adapter 把參數裡的照片位元組寫成 `photosDirectory/.staging/` 下的暫存檔，路徑交給共用 repository；寫回 SwiftData 時用 Swift 手上同一份位元組，不從共用資料庫再讀。帶照片的條件與參數相同：參數裡有照片就帶照片寫回，包含 `createOrder`、`saveOrderPersistingPhotos`、`mergeOrders` 與 `saveOrder`、`saveOrders` 對不存在編號的插入分支；沒有照片的寫入沿用「不帶照片的寫入不動已存照片」(`order-photo-attachments`)。
- 寫回只寫進 healthy 的 SwiftData 容器，絕不寫進記憶體容器 (見「切換後 SwiftData 打不開時不擋介面」)。
- 決策來源：由主對話代選；帶照片的插入分支依架構審查建議。

### 切換後的不符以 `07` 的對齊處理，不動共用資料庫

- 觸發：每日比對、啟動時序號不等、寫回結果不符、狀態頁的「立即比對」，全部是引擎的 `.compareStores` 請求；對齊是比對不符之後的後半段，不另設請求。
- 步驟：新的寫入先等待，取共用資料庫的快照與讀取結果，並檢查完照片檔 (包含需要讀內容的時候) 才放行：存檔換掉照片會刪除舊檔，放行之後才檢查會誤判成遺失；接著再讀 SwiftData → 補照片 (見下) → 再比一次 → 仍不同才檢查空間、寫冷備份 `MigrationBackups/alignment-<UTC 時間>/` (與 `landing-` 合計保留最新兩份，原始一份不動)、執行 `07` 的 `ReverseAlignment` (護欄、分批、照片依雜湊、刪除前記 `alignmentRemoved`) → 重新取快照驗證，最多兩次 → 相同則恢復寫回並記錄新增、更新、刪除的筆數 (`alignmentCount`、`alignmentLastAt`、`alignmentLastResult`)；仍不同則停止寫回、記錄、狀態頁顯示需要處理，並顯示回退目前不可用與原因。
- 對齊途中使用者換了照片的訂單先略過，由對齊之後補上的寫入處理。
- 共用資料庫讀不出來時停止寫回，不對齊。
- **照片檔的檢查**：讀出照片時一律核對雜湊，不符就回報讀取失敗，避免之後存檔以毀損的內容蓋掉 SwiftData 完好的那一份。啟動時與每日的比對只檢查檔案是否存在與大小；使用者要求的比對、寫回失敗之後的比對，以及對齊之後的驗證另外讀內容核對雜湊。照片檔不在、讀不出來，或大小與內容不同時，在背景要求一次比對，從 SwiftData 補回；已經列為兩邊都沒有的訂單不再要求，讀取被取消或資料庫失敗時也不要求。只比大小而發現照片不同時，先讀內容再比一次才決定要不要備份。
- **比對回報資料毀損** (共用資料庫引用的照片檔不在、大小或雜湊不符)：沿用 `07` 的補照片，從 SwiftData 找雜湊相同的位元組補回，記 `photoFileRestored`，再重新比對。
  - SwiftData 也沒有時記 `photoFileMissing`，寫回不停止 (寫回用手上的位元組，不需要這個檔)。比對改看其餘紀錄的逐筆雜湊 (`05` 在毀損時仍回報)，其餘相同就不算不符，不寫冷備份，維持寫回。
  - 狀態頁顯示需要處理並列出訂單編號，說明可以刪除後重新建立這筆訂單。問題存在期間，裝回 2.7.0 時落地會停在「照片無法補回」，由使用者選擇「以舊資料繼續」。
- **`ReverseAlignment` 拒絕時** (共用資料庫 0 筆而 SwiftData 不為 0)：停止寫回，狀態頁顯示需要處理，SwiftData 不變；下次啟動依「主要來源由 build 常數與遷移狀態共同決定」的第 4 列由使用者決定。
- 對齊刪除了 SwiftData 的記錄時，狀態頁顯示刪除的筆數與 `alignment-` 冷備份的目錄名，編號列在異常清單。
- 切換後任何不符都不清空、不移開、不重建共用資料庫；`shadow-dual-write` 與 `legacy-store-import` 的重建與重跑以 MODIFIED 限定在 SwiftData 為主要來源的期間。
- 效能驗收：以正式資料盤點筆數的兩倍、且至少 1,000 筆訂單的合成資料量測對齊時間與記憶體高峰，切換後 `fetchOrders` 經橋接的時間與現行 SwiftData 相比不超過兩倍 (超過時先 `/spectra-ingest`)。
- 決策來源：依架構審查建議，門檻由主對話代選；補照片與刪除的提示依第二輪審查建議 (原本缺一個照片檔就算不出 checksum，寫回永久停止又沒有修復路徑)；照片兩邊都沒有時寫回照常、比其餘紀錄，由主對話代選。未採用「在單一 `write` 內以整份快照對齊」：差異大時記憶體沒有上限。未採用「更新同一份冷備份」：會覆寫匯入前的原始備份。

### Phase 3 期間共用資料庫 schema 不升版

- 從 2.7.0 到 `13` 停止寫回之前，共用資料庫不新增 `.sqm` 遷移；需要新欄位的需求延到 `13` 之後。這保證 2.7.0 能開啟 2.8.0 寫過的共用資料庫。
- 依架構審查建議 I17 擴及持久化值的形狀：同一期間兩邊都不新增持久化列舉的 case、不改金額或時間的寫法，2.7.0 讀到不認得的值會讓整個訂單清單讀取失敗 (`OrderRecord.toDomain()`)。`schema-migration-plan` 以 MODIFIED 把「新的資料形狀」的時點改成寫回停止之後 (架構審查 M1)。
- `shared/CLAUDE.md` 與 `apps/ios/CLAUDE.md` 加對應的硬規則。
- 決策來源：主對話代定；擴及值的形狀依架構審查建議 I17。

### 回退目標 2.7.0 的到期與續期

- 切換後唯一的回退目標是 2.7.0。2.6.0 以下不讀遷移狀態檔，裝回後會直接在 SwiftData 記帳而看不出異狀，之後裝 2.7.0 (落地) 或 2.8.0 以上 (對齊) 時，那段期間的寫入會被當成多出來的記錄刪除，只剩冷備份。
- 因此上傳 2.8.0 之後、使用者安裝之前，在 App Store Connect 把 2.6.0 以下仍可安裝的 build 全部設為過期 (TestFlight 的 build 頁面「Expire Build」；Apple 文件寫明設為過期後內部與外部測試者都不能再安裝，2026-12-22 查)。`apps/ios/README.md` 與遷移小節寫明「切換後只能裝回 2.7.0」。Phase 3 的進場條件已確認 2.7.0 可用，2.6.0 不再是任何階段的回退目標，與 `kmp-migration-governance`「Every rollback target build stays installable」不衝突。
- 合併前的閘門 (`tasks.md` 4.6) 記錄 2.7.0 的上傳日與到期日 (上傳後 90 天)，`apps/ios/README.md` 的遷移小節寫明。Phase 3 加 Phase 4 很可能超過 90 天。
- 續期方式是到期前從 `ios-v2.7.0-b<build>` 切短命分支，只改 build 號，以 `upload-testflight.sh --renew=<tag>` 重傳 (`kmp-migration-governance`「Every rollback target build stays installable」)；重傳的 build 號高於 2.8.0 的 build 號時，TestFlight 的安裝順序與版本比較要在續期時確認。
- 決策來源：`01` 的規格；到期前續期是使用者決定 (2026-12-22)，做法依 `01`：build 號寫在專案檔，改號必然是新的 commit，所以從 tag 切分支且只准改 build 號；把 2.6.0 以下設為過期依第二輪審查建議，時點由主對話代選。未採用「在 App 內偵測 2.6.0 寫過的資料」：2.6.0 已上架不能改，2.8.0 只看得到兩邊不同，分不出是哪一邊多寫。

### 以 2.7.0 的 tag 演練回退與再升級

- 2.7.0 上架後不能再改，但它要讀之後每個 build 寫的狀態檔、序號檔與資料庫。以本 change 的程式碼模擬「2.7.0 的組合」驗不到凍結的那一版，所以每次出 build 之前，用 `ios-v2.7.0-b<build>` 的 tag 建出的 App 在模擬器演練一次 (同一個 bundle id 覆蓋安裝，資料留在同一個容器)：
  1. 以 git worktree 取出 2.7.0 的 tag，建置後裝到 iPhone 17 模擬器，建立含照片、多幣別、合併訂單與各種主檔的資料，等匯入完成並比對一次。
  2. 覆蓋安裝候選 build，完成切換後新增帶照片的訂單、改狀態、換照片、刪除訂單與一個主檔，最後一筆寫入後立刻強制結束 App (讓寫回可能遺失)。
  3. 覆蓋安裝回 2.7.0：出現準備中畫面，落地後的訂單、照片、主檔與候選 build 最後的內容相同；狀態檔為 `swiftData`，有 `landing-` 冷備份。
  4. 在 2.7.0 新增一筆訂單並強制結束，再覆蓋安裝候選 build：重新切換，兩段期間的寫入都在。
  5. 失敗出路：在候選 build 已切換的狀態下把共用資料庫檔案移走，覆蓋安裝回 2.7.0，確認阻擋畫面與「以這台裝置上的舊資料繼續」可以走完，再覆蓋安裝候選 build 並完成切換。
  6. 落地途中終止：候選 build 切換並寫入後覆蓋安裝回 2.7.0，在落地途中強制結束，覆蓋安裝候選 build，再覆蓋安裝回 2.7.0，確認自動落地，而且寫了新的 `landing-` 冷備份。
- worktree 沒有不進版控的設定檔，要先複製 `Config.xcconfig` 與 `GoogleService-Info.plist`；啟動時不帶 `-BLUITest`，開始前先刪除模擬器上的 App。tag 還不存在時先以 `07` 的最終提交演練，合併前以 tag 重做。
- 每一步以容器內兩個 store 的唯讀查詢記下訂單數與最後一筆編號，並截圖。`08` 做完整的六步；之後每個出 build 的 change 至少重做第 1 到第 4 步 (由各 change 自己的 task 規定)。
- 決策來源：依第二輪審查建議，步驟由主對話代選。

### 共用資料庫打不開時擋住一般介面

- `primaryStore = shared` 而共用資料庫不可用時 (定義見「主要來源由 build 常數與遷移狀態共同決定」)：顯示 `07` 的 `LaunchBlock` 阻擋畫面，說明是共用資料庫的問題、原始檔案仍在裝置上，記錄 fault 等級的診斷；不自動改回 SwiftData 為主要來源 (避免使用者在不知情下看到較舊的資料)。
- 畫面提供「重試」與「移開並從 SwiftData 重建」。不提示「裝回前一版」：2.7.0 讀同一份狀態檔與資料庫，同樣會停在阻擋畫面。
- 使用者確認「移開並從 SwiftData 重建」後，順序固定為：
  1. 寫一份 SwiftData 的冷備份 (`landing-`) 並驗證。
  2. 在一次原子寫入內改狀態檔：`primaryStore = swiftData`、`landedAt`、`pendingMoveAside` (`06`)。
  3. `LedgerReset.moveAside` 移開整個共用資料庫目錄 (含照片) 並建立新的空資料庫。
  4. 執行切換程序 (匯入、比對、切換)，在準備中畫面完成後才顯示一般介面。
- 任何兩步之間中斷：第 2 步之前，下次啟動回到同一個畫面；第 2 步之後，下次啟動先做完移開再跑切換程序。狀態檔不會在仍指向共用資料庫時面對一個空的新資料庫。
- 確認畫面寫明 SwiftData 的訂單筆數，以及最後一次成功寫回之後的資料會不見。App 鎖啟用時先要求解鎖。不自動走這條路。
- 原因是啟動準備連續 3 次沒做完時，使用者確認之後這次啟動不再開啟共用資料庫：先以 SwiftData 顯示一般介面，下次啟動才移開並執行切換程序 (沿用 `07` 對同一個原因的處理)。再開啟一次很可能又讓 App 終止。
- 狀態檔不能用、SwiftData 也打不開時只提供「重試」：不知道哪一份是最新的，復原 SwiftData 之後再繼續會移開可能完好的共用資料庫。
- 兩邊都打不開時：阻擋畫面以「修復原本的資料庫」取代「移開並從 SwiftData 重建」，開啟 SwiftData 既有的復原畫面 (「改用空白資料庫繼續」，移到 `Recovered-<n>`)，重新啟動後再處理共用資料庫；兩份原檔都保留。
- 決策來源：擋住一般介面由主對話代選；確認後寫冷備份、移開而不刪、再從 SwiftData 重建，畫面寫明最後一次成功寫回之後的資料會不見，是使用者決定 (2026-12-22)；先寫狀態檔、後搬檔案依第二輪審查建議。未採用「只允許裝回較新的 build」：沒有新 build 可裝時使用者會卡在失敗畫面。

### 切換後 SwiftData 打不開時不擋介面

- 切換後 (`sharedPrimary`) SwiftData 的 bootstrap 為 degraded 時：一般介面照常以共用資料庫顯示；寫回、每日比對與對齊停用，絕不寫進記憶體容器；狀態頁標示「回退到 2.7.0 目前不可用」；記錄 fault 等級的診斷。
- `persistence-failure-recovery`「Degraded launch blocks the normal interface」以 MODIFIED 改為只看主要來源的狀態。
- SwiftData 恢復可開啟後 (例如下次啟動)，先對齊再恢復寫回。
- 決策來源：依架構審查建議 I12，寫法由主對話代選。

### UI 測試以建置的主要來源執行

- 常數為 `.shared` 的 build：UI 測試啟動時 harness 在 `06` 的遷移目錄內，把種子資料寫進 SwiftData 測試 store、同步完成匯入並記錄切換，之後才顯示根畫面，App 以共用資料庫為主要來源執行。`-BLUITestMigration` 增加 `notSwitched`，給需要切換前狀態的測試使用。
- 只跑受影響的類別 (清單見 `tasks.md` 4.3)：每一種測試種子經切換後的內容，以及兩個方向的資料行為，由單元測試涵蓋。
- 決策來源：主對話代選；UI 測試只跑必要的類別是使用者決定 (2026-12-24)。

### 幣別快取在切換時複製，之後由 Swift 維護

- 切換程序在改寫狀態檔之前，以 `05` 的 `CurrencyMetadataRepository.replaceAll` 把 SwiftData 的幣別快取與最後更新時間複製到共用資料庫；整批取代，中斷後重跑結果相同。SwiftData 的快取是空的，或共用快取的更新時間較晚時不複製。
- `sharedPrimary` 時 `CurrencyMetadataService` 的讀寫改走共用資料庫的資料原語 (`lastUpdatedAt`、`replaceAll`、`fetchAll`)，過期判斷、網路與 API key 留在 Swift；不寫回 SwiftData (快取不在 checksum 內，2.7.0 落地後自己會刷新)。
- 決策來源：依架構審查建議，由主對話代選。未採用「切換後留空，由 `refreshIfStale` 重新抓取」：切換當下若離線，幣別清單會變成空狀態。

### Phase 3 依固定順序收尾

- 順序：以候選 commit 完成「以 2.7.0 的 tag 演練回退與再升級」 → 本 change 的 PR 同時帶實作與版號 (2.8.0、build 號為最大的 build tag 加 1，先 `git fetch --tags`) → 合併進 feature branch 並刪除 phase branch → 使用者做 Finder 本機備份 → 從 feature branch 上傳並標 `ios-v2.8.0-b<build>` (實際先上傳再備份，見 `decisions.md` 的 V3)，記錄上傳日與到期日 → 在 App Store Connect 把 2.6.0 以下設為過期 → 使用者安裝並在實機確認 → 使用者再做一次 Finder 本機備份，依 `01` 寫進 `apps/ios/README.md` 的取檔步驟確認備份內含切換後的共用資料庫與狀態檔 → 以短命分支 archive 並經自己的 PR 合併。修正走 `kmp/phase-3-fix-<m>`，只加 build 號，重做演練。
- 備份內容的檢查放在本 change：切換後共用資料庫才是使用者的主要資料，若它不在裝置備份內，到 `13` 才發現就太晚。
- 決策來源：`01` 的規格；演練、設為過期與備份內容檢查依第二輪審查建議。

## Implementation Contract

- **切換**：以 V19 測試 store 完成匯入與影子期資料後，模擬 2.8.0 第一次啟動：準備中畫面之後一般介面才載入；比對相同時先寫狀態檔再寫 `primarySwitchedAt`、之後的讀取來自共用資料庫 (以只在共用資料庫的一筆訂單確認)、幣別清單與切換前相同。注入不一致時先重建再切換；重建後仍不一致時不切換並記錄 `primarySwitchAborted`；下次冷啟動在來源 checksum 沒變時只比對不重建。
- **啟動判斷**：以檔案組涵蓋「主要來源由 build 常數與遷移狀態共同決定」表中的八列；狀態檔為 `shared` 而共用資料庫沒有完成標記時顯示失敗畫面，SwiftData 的 checksum 不變、`MigrationMeta` 沒有被補寫。
- **切換的每兩步之間中斷後重啟**：在匯入提交前、幣別快取複製後、狀態檔寫入後、`primarySwitchedAt` 寫入前各終止一次再啟動，最後都是共用資料庫為主要來源、兩邊相同、`primarySwitchedAt` 等於狀態檔的 `switchedAt`、離線時幣別清單與切換前相同。再切換時 (`MigrationMeta` 留有上一次的 `primarySwitchedAt`) 在狀態檔寫入後終止，重啟後同樣補寫成新的時間。
- **回退與再升級**：切換後寫入數筆資料 → 以 2.7.0 的組合啟動並完成落地 → 在 2.7.0 寫入訂單 B 並讓它的 secondary 遺失 → 以 2.8.0 啟動：切換程序重跑，訂單 B 出現在一般介面，SwiftData 不少任何一筆。另以 `ios-v2.7.0-b<build>` 的 tag 建出的 App 完成「以 2.7.0 的 tag 演練回退與再升級」的六步，紀錄每一步的訂單數與截圖。
- **反向寫回**：切換後新增含兩張照片的訂單，SwiftData 的該訂單有相同的兩張照片；以 `saveOrder` 插入一筆帶照片的新訂單，SwiftData 同樣有照片；改狀態 (不帶照片) 後 SwiftData 的照片不變；寫回前終止後重啟立刻對齊；兩邊 checksum 相同。
- **對齊**：注入一次寫回失敗後執行比對，`alignment-` 冷備份存在、原始冷備份未被改動、對齊後兩邊相同、寫回恢復；任何情況下共用資料庫的帳本列數不因對齊減少；對齊刪除一筆 SwiftData 的訂單時留下含編號的 `alignmentRemoved`，狀態頁提示筆數與冷備份目錄；共用資料庫 0 筆而 SwiftData 不為 0 時拒絕對齊，SwiftData 不變。
- **照片缺檔**：刪掉一個被引用的照片檔後比對，檔案由 SwiftData 補回、寫回維持；兩邊都沒有時寫回照常、狀態頁列出那筆訂單編號，刪除該訂單後下一次比對恢復正常。
- **失敗處置**：共用資料庫檔案被截斷時顯示失敗畫面且不顯示 SwiftData 資料，使用者確認後才移開並重建；確認之後在冷備份、狀態檔寫入、改名、建立新資料庫、匯入提交之前各終止一次再啟動，最後都完成切換，SwiftData 的 checksum 全程不變；兩邊都打不開時，先隔離 SwiftData、再移開共用資料庫，兩份原檔都還在；切換後 SwiftData 打不開時一般介面照常、寫回停用、記憶體容器沒有被寫入、狀態頁標示回退不可用。
- **凍結**：`shared/data/src/commonMain/sqldelight/` 與 2.7.0 的 tag 相同；`SchemaShapeGuardTests` 通過；持久化列舉的 case 清單與 2.7.0 相同 (守門測試)。
- **效能**：對齊與 `fetchOrders` 依 design 的門檻量測並記錄。
- **UI 測試**：`tasks.md` 4.3 列出的類別在共用資料庫為主要來源下通過；資料行為由單元測試與每一種測試種子的切換測試涵蓋；snapshot 測試不變。
- **2.8.0**：TestFlight 上有 2.8.0，使用者實機確認資料與 2.7.0 相同、狀態頁顯示已切換。
- **範圍外**：停止寫回、畫面改動、schema 升版。

## Risks / Trade-offs

- [第一次啟動的切換程序讓啟動變慢] → 只在切換或回退後再升級時發生；準備中畫面一開始就說明請保持 App 開啟。
- [反向寫回把照片位元組再寫一次 SwiftData，寫入變慢] → 只在帶照片的寫入發生，在背景佇列執行，不影響使用者操作。
- [對齊時刪除 SwiftData 中共用資料庫沒有的紀錄] → 對齊前寫冷備份，原始冷備份另外保留；每筆刪除先留下編號，筆數與冷備份目錄顯示在狀態頁。
- [把 2.6.0 以下設為過期之後無法復原] → 進場條件已確認 2.7.0 走完一輪完整代購；已經裝在裝置上的舊版不受影響，仍要靠 README 的說明避免在切換後使用。
- [以 tag 演練要多建一次舊版] → 只在出 build 前做一次；換來在真的需要回退之前就知道凍結的版本讀不讀得懂。
- [持久層建立方式在本 change 一起重構，擴大了變更範圍] → 依「過渡例外」列的三點驗收；換來第一次繪製前就能決定根畫面，`13` 也需要。
- [2.7.0 的 TestFlight build 在 Phase 4 期間到期] → 閘門與 README 寫明到期日，到期前依「回退目標 2.7.0 的到期與續期」續期 (使用者決定 (2026-12-22))。
- [UI 測試改經匯入與切換填資料，啟動變慢] → 匯入是記憶體量級的測試資料，增加的時間以受影響類別的執行時間量測並記錄。

## Migration Plan

- 進場前核對閘門；2.8.0 發佈前使用者做 Finder 本機備份。
- 回退：只能裝回 2.7.0 (TestFlight)，不能裝回 2.6.0 以下；2.7.0 的落地程序先寫冷備份，再以共用資料庫對齊 SwiftData，之後以 SwiftData 為主要來源繼續影子期。再升級到 2.8.0 以上時切換程序重跑。
