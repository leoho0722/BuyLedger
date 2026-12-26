## Context

- KMP 遷移第 9 個 change，Phase 4 第一段。工作分支 `kmp/phase-4-shared-presentation`，自 `kmp/phase-3-primary-switch` 的頂端切出；`10` 至 `12` 依序用 `kmp/phase-4-shared-presentation-10`、`-11`、`-12`。每個 change 各開一個 PR 到 `features/kmp-3.0.0`，描述寫明要先合併哪一個。四個 change 共用 `12` 的 build，`09` 至 `11` 不單獨出 build (見「Kotlin 寫入器的觀察期與收尾順序」)。
- 開工與合併的閘門分開：Phase 4 的進場條件 (2.8.0 沒有回退而且走完規格列出的操作、公式對照零不符、使用者確認、回退目標的到期日) 限制的是合併與出 build，實作、測試與審查可以先在分支進行。`08` 之後的修正都要併入本分支。
- 計畫中使用者已決定：共用邏輯與原生 UI、自訂 Store (類 TCA)、LeoKit 設計系統、每個 feature 先換 Store 再套 LeoKit、Swift 只透過不帶泛型的入口取用。其餘決定的來源與未採用的做法集中在 `decisions.md`，本檔只寫定案。
- `swift-export-interop` 的規則 (本 change 直接依賴的部分)：
  - Swift 可見的 API 不拋例外、不帶泛型；串流宣告為 `Flow`，另給 `currentState()`；長工作以明確的 `close()` 結束；金額以正規化字串跨界；二進位內容以檔案路徑跨界。
  - Swift 實作 Kotlin 介面時，不需等待的成員同步，可能在任何執行緒被呼叫，實作不等待也不切換 actor；需要等待的成員宣告為 `suspend`，由 Swift 以 `async` 實作。
  - Kotlin 呼叫 Swift 實作的 `suspend` 成員時，一律經同一個輔助函式。這個函式現在還不存在，由本 change 新增。
  - 只處理一次的輸出留在 Kotlin，由 Swift 以同步呼叫取走；收集取消的同時送出的元素可能遺失。
  - Kotlin 物件不是 `Sendable`，跨併發邊界時以 `KotlinReference` 包裝；其他模組的型別經 `SharedNamespaces.swift` 的命名空間別名使用。
- 共用容器先啟動，SwiftData 才開啟，遷移服務最後建立 (`BuyLedgerApp.init`)。所以依賴 SwiftData 或狀態檔的物件不能在 `initKoin` 時傳入。
- `06` 至 `08` 之後的現況：
  - `MigrationEngine` 依序執行匯入、比對、重建、落地、切換與對齊。`LedgerWriteCoordinator` (`Core/Migration/Mirroring/`) 持有兩個 `SerialWorkQueue`、寫入許可與序號：第一個佇列依序執行主要來源的寫入，第二個在背景把同一筆寫入在另一個資料庫重做。許可有 `primaryOnly`、`holding`、`shadow`；方向是它的 `primaryStore`，啟動準備結束時以 `use(_:)` 設定一次。
  - 三個 Service 的 `liveValue` 由 `OrderMirror`、`CampaignMirror`、`LookupMirror` 組成，`MirroredPair` 以同一個 closure 先後執行兩邊並比較結果。
  - 序號檔存 `writeIntentSequence`、`secondaryAppliedSequence` 與 `unresolvedMismatchSequence`，由 `MigrationStateStore` 單一擁有；每筆寫入在寫主要來源之前先把意圖序號加一並存檔，寫回停止時也一樣，並記為缺口。
  - 比對每天一次。存檔只等讀取共用資料庫的快照、照片檔與讀取探針；SwiftData 的讀取、冷備份與 `ReverseAlignment` 在存檔恢復之後。
  - 讀不出一筆訂單的照片時，`OrderMirror` 的 `fetchOrderPhotos` 要求讀過內容的比對，由 SwiftData 補回。
  - 啟動關卡有 `checking`、`preparing`、`blocked(LaunchBlock)`、`legacyStoreUnavailable`、`ready`。切換中止時 2.8.0 以 SwiftData 繼續。
- iOS 現況：
  - `RootFeature` 持有 `OrdersFeature.State`；`MoreFeature` 以堆疊的 `path` 呈現 `CustomersFeature`，並只為它保有 `orders` 與 `ordersLoadState` 兩個 `Shared` 投影，由 Root 的 `onChange` 寫入。
  - `CustomersFeature` 的畫面出現與重試都送出 `ordersLoadRequested`；點客戶送出 `customerSelected`，由 `MoreFeature` 轉給 Root 導覽到訂單並套用搜尋。
  - `OrdersLoadFeature`、`LookupCatalogFeature` 的 `loadRequested` 在已載入時直接返回，所以既有的重新載入動作在已載入時沒有作用。
  - 訂單的存檔、單筆狀態、收款狀態與批次狀態都以記憶體內的整筆訂單寫入。
  - UI 測試在正式 Service 外層覆寫故障 (`DependencyValues+BLUITestOverrides`)；`-BLUITestMigration` 有 `switched`、`notSwitched`、`disabled`，後兩者以 SwiftData 為主執行。
  - App 還沒有使用 LeoKit；`shared/` 還沒有 `:presentation` 模組，分層表 `ModuleLayers` 已列好它的位置。
  - 工具鏈是 Xcode 27.3、Swift 6.4，支援 `isolated deinit`；TCA 是 1.26.2。

## Goals / Non-Goals

**Goals:**

- Kotlin Store、測試工具與 Swift 宿主的寫法定案，`10` 至 `12` 與 Android 照抄。
- 已搬的畫面可在 TCA 父層內呈現、導覽與回報事件；任何帳本寫入之後 TCA 的帳本狀態都會重新載入。
- 過期的訂單內容不會覆寫另一條路徑剛寫入的修改。
- 所有帳本寫入經同一個 Kotlin 提交佇列，SwiftData 寫回不會被 Kotlin Store 的寫入繞過。
- 3.0.0 沒有任何以 SwiftData 顯示主內容的路徑。
- 客戶清單完成「換 Store」與「套 LeoKit」兩步，行為與 2.8.0 相同 (含同分以名稱排序)。

**Non-Goals:**

- 不搬其他 Feature，不移除 TCA (屬 `10` 至 `12`)。
- 不把寫回佇列、序號追蹤、寫入許可、比對與對齊搬進 Kotlin：`13` 就會移除它們，搬過去約 650 行只用一個階段。
- 不改共用資料庫 schema，不改財務公式。
- 不做衝突時的表單重建、保留輸入與欄位比較 (屬 `12`)。
- 不處理開團與主檔的過期覆寫：由 `11` 在第一個 Kotlin Store 寫入帳本之前處理，見 `decisions.md` 的交接。
- 不做 Android 畫面 (屬 `14`、`15`)，不建 `:capabilities` 模組 (屬 `10`)。

## Decisions

### 提交的切法與過渡狀態

| 提交 | 內容 | 行為 |
| --- | --- | --- |
| 一 | 寫入器、掛勾、三個寫回 adapter、Swift 協調者改接 | 以共用資料庫為主時不變 |
| 一之二 | 訂單帶基底的存檔、狀態更新改在交易內、衝突的處理 | 過期的存檔改為回報衝突 |
| 二 | Store、宿主、合成 Store 與量測、變更通知與重新載入、3.0.0 出口、故障注入、客戶頁換 Store | 切換中止時擋住主內容 |
| 三 | LeoKit 套件、客戶頁套 LeoKit、視覺數值掃描 | 客戶頁外觀改變 |

- 每個提交各自審查。提交二的宿主完成後先做量測，量完選定金額的寫法才換客戶頁，避免寫法改變時重做。
- **提交一的過渡碼**：3.0.0 的出口在提交二才改，提交一期間切換中止時仍會以 SwiftData 顯示主內容。這段期間 `MirroredPair.write` 只留下選擇：以共用資料庫為主時呼叫 Kotlin 的 repository，寫回由掛勾處理；以 SwiftData 為主時呼叫 `LedgerWriteCoordinator.writeLegacyOnly(_:)`，在排他區段內加意圖序號、寫入 SwiftData、記下缺口，不再同時寫共用資料庫。下次啟動會因為有缺口而重新匯入再切換。提交二刪除這段。
  - 不發佈提交一：四個提交在同一個 PR 內。
  - 未採用「提交一保留以 SwiftData 為主的雙重寫入」：在共用資料庫重做時會再經過寫入器與掛勾，一筆寫入會記成兩筆。
- **其他過渡狀態**：
  - 提交一的容器仍是 `initKoin(configuration:)`，只多登記寫回政策；`bindings` 參數由提交二的 5.1 加上。
  - 提交一之二處理衝突時只做「套用目前內容」與「通知」；「取消較舊的重新載入」要等提交二才有對象，由 6.2 補上。提交一之二還沒有任何重新載入，所以不會少處理一種情況。
  - 提交一期間 `saveOrder`、`saveOrders` 仍會新增不存在的訂單，它的寫回見「寫回操作與寫入函式的對照」。

### 寫入器：提交佇列、寫回掛勾與排他區段

從 `11` 起 Kotlin Store 會直接呼叫 repository 寫入，寫回若留在 Swift 的 `…Mirror` 會被繞過；到 `12` 為止 TCA 與 Kotlin 兩條路徑也必須共用同一個順序。所以提交順序與每筆提交前後的掛勾移到 Kotlin，寫回的執行與狀態留在 Swift。

`:data` commonMain (註解省略，實作時依 `shared/CLAUDE.md` 補齊)：

```kotlin
/** 帳本寫入的唯一入口：一次提交一筆，並在提交前後呼叫寫回掛勾 */
public class LedgerWriter internal constructor(
    private val changes: LedgerChanges,
    private val writeBackPolicy: WriteBackPolicy,
    dispatcher: CoroutineDispatcher,
) {
    private val serialDispatcher = dispatcher.limitedParallelism(1)
    private val mutex = Mutex()
    private val writeBack = MutableStateFlow<LegacyWriteBack?>(null)

    /** 只能接一次；已經接過時回傳 false 並維持原本的 */
    public fun attachWriteBack(writeBack: LegacyWriteBack): Boolean =
        this.writeBack.compareAndSet(null, writeBack)

    /** 等進行中的一筆寫入結束後執行 work，期間新的寫入等待；work 的結果由 Swift 的物件自己保存 */
    public suspend fun runExclusive(work: ExclusiveWork): Unit = inOrder {
        callPlatform(onFailure = {}) { work.run() }
    }

    internal suspend fun <T> write(
        commit: suspend () -> PersistenceResult<LedgerCommit<T>>,
    ): PersistenceResult<T> = inOrder {
        val writeBack = writeBack.value
        if (writeBackPolicy == WriteBackPolicy.REQUIRED && writeBack == null) {
            val cause = IllegalStateException("寫回還沒接上")
            return@inOrder PersistenceResult.Failure(PersistenceFailure.SaveFailed(cause))
        }
        val sequence = writeBack?.beginWrite()
        val result = try {
            commit()
        } catch (error: Throwable) {
            PersistenceResult.Failure(PersistenceFailure.SaveFailed(error))
        }
        if (writeBack != null && sequence != null) {
            writeBack.finishWrite(sequence, result.operation, result.resultCode)
        }
        if (result.resultCode == WriteResultCode.WRITTEN) changes.advance()
        when (result) {
            is PersistenceResult.Success -> PersistenceResult.Success(result.value.value)
            is PersistenceResult.Failure -> result
        }
    }

    private suspend fun <T> inOrder(block: suspend () -> T): T = withContext(NonCancellable) {
        withContext(serialDispatcher) { mutex.withLock { block() } }
    }
}

/** 一次交易的結果；有沒有寫入由 repository 明確說明，operation 只交給掛勾 */
internal class LedgerCommit<out T> private constructor(
    val value: T,
    val didWrite: Boolean,
    val operation: WriteBackOperation?,
) {
    companion object {
        /** 資料庫已經改變 */
        fun <T> written(value: T, operation: WriteBackOperation): LedgerCommit<T> =
            LedgerCommit(value, didWrite = true, operation)

        /** 沒有改變任何資料 */
        fun <T> unchanged(value: T): LedgerCommit<T> = LedgerCommit(value, didWrite = false, operation = null)
    }
}

public enum class WriteResultCode { WRITTEN, REJECTED, FAILED }
public enum class WriteBackPolicy { REQUIRED, NOT_USED }

/** 每筆寫入前後在提交佇列內呼叫；Swift 實作，兩個成員都要立刻返回 */
public interface LegacyWriteBack {
    public fun beginWrite(): Long
    public fun finishWrite(sequence: Long, operation: WriteBackOperation?, resultCode: WriteResultCode)
}

public interface ExclusiveWork {
    public suspend fun run()
}

public fun makeLedgerWriter(
    handle: DatabaseHandle,
    writeBackPolicy: WriteBackPolicy,
    dispatcher: CoroutineDispatcher,
): LedgerWriter = LedgerWriter(handle.changes, writeBackPolicy, dispatcher)
```

**一筆寫入的順序**

| 步驟 | 持有寫入器的鎖 | 持有 `DatabaseHandle` 的鎖 |
| --- | --- | --- |
| 1. 取得寫入器的鎖 | 是 | 否 |
| 2. `beginWrite()`：意圖序號加一並存檔 | 是 | 否 |
| 3. `commit()`：在 `DatabaseHandle.write` 或 `writePhotos` 內執行一個交易 | 是 | 是 |
| 4. `finishWrite(…)`：Swift 把寫回排進第二個佇列 | 是 | 否 |
| 5. 有寫入時變更序號加一 | 是 | 否 |
| 6. 放開鎖並回傳結果 | 否 | 否 |

- 鎖的順序固定是寫入器在外、`DatabaseHandle` 在內。步驟 4 與 5 之間沒有暫停點，也沒有會丟出例外的呼叫，所以收到變更通知時寫回一定已經排好。
- 步驟 5 在鎖內執行也不會等訂閱者：設定 `StateFlow` 的值立刻返回，訂閱者的讀取只需要 `DatabaseHandle` 的鎖。
- 提交佇列用公平的 `Mutex`，不用 `Channel` 加常駐的消費者。`limitedParallelism(1)` 讓呼叫依到達順序排隊，鎖在這個派送器上取得與放開，不會等主執行緒。沒有消費者就沒有「消費者因為例外結束，之後的寫入全部卡住」的情況，資料庫關閉後的呼叫也由 `DatabaseHandle` 自然回報 `DatabaseUnavailable`，不需要另外關閉寫入器。
- 兩層 `withContext` 不可以合併：合併後呼叫端取消時會丟掉已經算出的結果，和 `DatabaseHandle` 的 `exclusively` 是同一個理由。
- repository 只能以 `written` 或 `unchanged` 建立結果；開團與主檔的寫入另由 `DatabaseHandle.commit` 以 SQLite 的 `total_changes()` 確認真的有資料列改變，沒有時一律換成 `unchanged`。變更序號與 `WRITTEN` 只看 `didWrite`，不看有沒有寫回操作：`13` 移除寫回時只刪 `operation` 參數，畫面的更新不受影響。

**取消與失敗的結果**

| 情況 | 資料庫 | 寫回 | 呼叫端收到 |
| --- | --- | --- | --- |
| 呼叫端在等待或寫入途中取消 | 照常寫入 | 照常排入 | 寫入的結果；`write` 不會因為取消而丟出例外 |
| 交易失敗或 `commit` 丟出任何例外，包含取消例外 | 復原 | 不重做，只推進序號 | `SaveFailed` 或交易回報的失敗，下一筆照常執行 |
| 業務上不寫入 (撞號、衝突、交易內被拒絕，或沒有任何資料列改變，例如刪除不存在的項目) | 不變 | 不重做，只推進序號 | 對應的結果 |
| 開交易之前就被拒絕 (改名的新名稱是空白、不合規的項目) | 不變 | 不進提交佇列，不加序號 | 對應的結果 |
| 需要寫回而還沒接上 | 不變 | 不加序號 | `SaveFailed`，不可以只寫共用資料庫 |
| `WriteBackPolicy.NOT_USED` 而且沒有接上掛勾 (Android) | 照常寫入 | 不呼叫掛勾、不寫序號 | 寫入的結果 |
| 資料庫已關閉 | 不變 | 不重做，只推進序號 | `DatabaseUnavailable` |

- 寫回操作在交易的 block 內建好，提交之後只包裝已經算好的值，不做可能失敗的換算。這樣 `commit` 丟出例外時一定沒有提交。
- `LookupLedger` 等 iosMain 入口把結果轉成 Swift 型別時可能失敗，這時 repository 已經返回，寫回已經照常排入；Swift 收到 `SharedLedgerError.committedWithUnreadableResult`，先以 `LedgerWriteCoordinator.markUnverified()` 記下兩邊可能不同，再要求比對。只要求比對不夠：App 在比對之前終止時，下次啟動看不出要對齊。

**寫入函式的限制**：`OrderRepository`、`CampaignRepository`、`LookupRepository` 的建構式改收 `LedgerWriter`，寫入函式維持公開 (`:presentation` 的 Store 要呼叫)，內容一律是 `writer.write { … }`。`DatabaseHandle.write` 與 `writePhotos` 已經是 `internal`，`:data` 以外不能繞過。`:data` 以內由對照表測試守住：每個寫入函式恰好呼叫掛勾一次。`LedgerDatasetRepository`、`MigrationStateRepository` 與 `PhotoStore` 給 `:migration` 使用，`CurrencyMetadataRepository` 寫幣別快取，都不經寫入器，因為它們的內容不寫回。

**組裝**：`:bridge` commonMain 的 `dataModule` 登記唯一的 `LedgerWriter`、三個 repository、`OrdersQueryLoader` 與 `LedgerQueries`，iOS 與 Android 用同一份登記。

- 寫回政策以 `getOrNull<WriteBackPolicy>() ?: WriteBackPolicy.NOT_USED` 取得，只有 iOS 的模組登記 `REQUIRED`，Android 什麼都不用登記。iosTest 確認全域容器與測試環境各自的政策。
- iosMain 的 `OrderLedger`、`CampaignLedger`、`LookupLedger` 與 `LedgerInspector` 改收容器裡的 repository，不再各自建立：Swift 的入口與 Kotlin Store 必須用同一組，否則兩邊的寫入不會經過同一個佇列。
- `LedgerWriter`、三個 repository 與 `LedgerQueries` 加進 `CoreModuleVerifyTest` 的 `ExposedTypes`。

**排他區段的限制**

- 進入主內容之後，區段只讀共用資料庫的快照、執行讀取探針的共用資料庫那一半，以及改變許可這類不等待的動作；照片檔的檢查、SwiftData 的讀取、冷備份與對齊都在區段之外。讀過全部照片的內容會超過下面的時間門檻，而存檔剛換掉或刪除的照片由 `:data` 的檢查在結束前複查 (訂單現在仍引用而且仍不符才算毀損)，不需要讓存檔等。例外有兩個：
  - 匯入與切換在關卡變成 `ready` 之前以 SwiftData 為主要來源讀取它的快照，沿用 `08` 的做法；這時沒有使用者的寫入在等。
  - 提交一以 SwiftData 為主時，`writeLegacyOnly(_:)`、比對與匯入都在區段內讀寫 SwiftData；提交二起進入主內容後不再有這種情況，它的審查要確認這三處只在 `ready` 之前執行。
- 區段內不可以呼叫帳本寫入、協調者的控制方法、`waitUntilIdle()`，也不可以要求比對之後等它完成：這些都會等同一把鎖。`LedgerExclusiveWork` 以 `TaskLocal` 標記區段，寫入與控制方法的共用入口以前置條件檢查，誤用時立刻中止並指出原因，不會卡住。
- 標記只在 `run()` 的本體內有效，不可以傳給區段內啟動的工作。協調者的 `takeSnapshot(reading:)`、`resume(settlingThrough:)`、`stop()` 都在區段內讓第二個佇列開始工作，那些工作之後可能要求比對；一般的 `Task` 會繼承標記，正常的比對就會被判成誤用而中止。所以 `SerialWorkQueue.startRunning` 與 `MigrationEngine.send` 改以 `LedgerExclusiveWork.startOutside(priority:_:)` 啟動：它只清掉這個標記，再啟動一般的 `Task`，優先權與其他 `TaskLocal` 照樣繼承。
  - 未採用「改為檢查目前有沒有人持有鎖」：寫回工作執行時，別的區段可能剛好持有鎖，正常的等待也會被判成誤用。
- 已接受的工作一定會執行並交回結果：Kotlin 端不受取消影響，`run()` 丟出錯誤時也會放開鎖。
- 進入主內容之後的區段沿用 `07` 的時間門檻：最佳化建置、1,000 筆訂單時不超過 1 秒。超過時先以 `/spectra-ingest` 縮小區段再繼續。關卡變成 `ready` 之前的區段沒有使用者在等，不套用門檻。

**共用的輔助函式** (`:core-model` commonMain)：

```kotlin
/** 呼叫平台實作的 suspend 成員：自己被取消才往外拋，其餘錯誤轉成指定的結果 */
public suspend fun <T> callPlatform(onFailure: (Throwable) -> T, call: suspend () -> T): T = try {
    coroutineScope { call() }
} catch (error: Throwable) {
    currentCoroutineContext().ensureActive()
    onFailure(error)
}
```

Swift 自行丟出 `CancellationError` 時，Kotlin 收到的是取消例外，但自己沒有被取消；這時算失敗，否則呼叫它的 coroutine 會無聲結束。`:core-model` 因此加上 `kotlinx-coroutines-core`。

### Swift 協調者接上掛勾

**啟動順序** (`09` 不改變；`10` 起 UI 測試的設定先於 `initKoin`，見 `10` 的 design)：

1. `initKoin(configuration:bindings:)`：共用模組登記寫入器，iOS 的模組登記 `WriteBackPolicy.REQUIRED`。`bindings` 從提交二開始才有。
2. 開啟 SwiftData，UI 測試模式在這一步套用測試設定。
3. `MigrationAssembly.makeRuntime()`：建立協調者與引擎，組好三個寫回 adapter，以 `SharedEnvironment.ledgerWriter()` 取得寫入器並呼叫 `attachWriteBack(_:)`。回傳 `false` 時以前置條件中止，因為同一個環境接兩次是組裝錯誤。
4. 注入 `sharedEnvironment`、`ledgerMirroring` 與 `migrationService`，再建立 TCA 的 Store。

步驟 3 之前沒有帳本寫入；真的發生時寫入回報失敗，不會只寫一邊。`MigrationTestLaunch` 只用 `makeOperations()`，需要寫入的測試自己接上掛勾。

**掛勾與區段的 Swift 型別** (`Core/Migration/Mirroring/`)：

```swift
/// 寫入器在每筆提交前後呼叫的掛勾，轉給寫入協調者
final class LedgerWriteBackHook: KotlinBase, SharedData.LegacyWriteBack {
    init(coordinator: LedgerWriteCoordinator, replay: @escaping Replay, recordWrite: @escaping RecordWrite)

    func beginWrite() -> Int64
    func finishWrite(
        sequence: Int64,
        operation: (any SharedData.WriteBackOperation)?,
        resultCode: SharedData.WriteResultCode
    )
}

/// 在排他區段內執行一次的工作
final class LedgerExclusiveWork: KotlinBase, SharedData.ExclusiveWork {
    init(_ work: @escaping @Sendable () async -> Void)
    func run() async throws
}
```

- `finishWrite` 收到 `WRITTEN` 時，把操作包進 `KotlinReference`，交給協調者排進第二個佇列；重做完以 `recordWrite` 累計次數，結果不是 `.same` 時要求比對。其他代碼只推進序號。
- 兩個成員都不等待：序號在 `Mutex` 內更新並存檔，寫回以 `SerialWorkQueue.append` 排入。

**`LedgerWriteCoordinator` 的改變**

```swift
/// 取得這一筆寫入的序號並先存檔；只由掛勾與排他區段內的工作呼叫
func beginWrite() -> Int64

/// 一筆提交結束；沒有寫入時 `replay` 為 `nil`，只推進序號
func finishWrite(_ sequence: Int64, replay: (@Sendable () async -> MirroredWriteOutcome)?)
```

- 移除 `writes` 佇列與 `write(primary:secondary:onUnknownOutcome:)`，初始化多收 `KotlinReference<SharedData.LedgerWriter>`。
- `performInOrder` 改成另起一個 `Task` 呼叫 `runExclusive`，以 `withCheckedContinuation` 交回結果。另起 `Task` 是必要的：在已取消的 `Task` 裡呼叫 Kotlin 的 `suspend` 函式時，本體可能不執行，等待的人就永遠收不到結果。
- `finishWrite` 的規則和現在相同：
  - 許可是 `primaryOnly` 時，有 `replay` 的那一筆記為缺口；`replay` 為 `nil` 的沒有改變任何資料，不算缺口。
  - `replay` 為 `nil` 的那一筆，不論許可是什麼都排進第二個佇列，前一筆還沒處理完時它不可以先算處理完；有 `replay` 的那一筆在其他許可時排入。
- `use(_:)`、`markUnverified()`、`startIfTrusted()`、`takeSnapshot(reading:)`、`resume(settlingThrough:)`、`stop()`、`settle()`、`waitUntilIdle()` 與三個唯讀屬性的簽名與語意不變，所以 `SwitchProcedure`、`LedgerComparison`、`LandingProcedure`、`AlignmentProcedure`、`LegacyLedgerExporter`、`LedgerPreparer`、`LaunchPreparation`、`MigrationOperations`、`MigrationReporter` 都不因為改接而修改；其中 `LedgerPreparer`、`LaunchPreparation` 與 `MigrationOperations` 只在提交二因為 3.0.0 出口而改。`SerialWorkQueue` 與 `MigrationEngine` 在提交一只改啟動工作的方式，不繼承區段的標記。
- `waitUntilIdle()` 先以空的排他區段等提交，再等還在準備或進行的存檔 (`PendingWorkCounter`)，最後等第二個佇列。順序不可以對調：在區段內誤用時要先回報，不可以先等同一個鎖後面的存檔。只留這一個名稱，不另外加清空佇列的方法。

**寫入的呼叫端**：三個 adapter 的 `service` 把每個寫入交給 `SharedWriteRunner`，連同照片暫存檔的建立與刪除，都放進自己的 `Task` 並等它的 `value`；`SharedLedgerError.mapWrite` 不改。TCA 取消 effect 時寫入照樣做完，呼叫端收到真正的結果。讀取維持可以取消。

**保留、改接與移除的檔案**

| 檔案 | 提交一 | 提交二 |
| --- | --- | --- |
| `Mirroring/LedgerWriteCoordinator.swift` | 改接寫入器；暫時加 `writeLegacyOnly(_:)` | 刪除 `writeLegacyOnly(_:)` |
| `Mirroring/LedgerMirroring.swift` | 移除 `recordWrite` 與 `environment`，加 `requestComparison` | 不變 |
| `Mirroring/MirroredPair.swift` | 兩個 `write` 縮成依 `primaryStore` 選擇的一個 | 刪除 `read` 與 `write`，只留 `readProbe` 與比較 |
| `Mirroring/LedgerWriteBackHook.swift`、`LedgerExclusiveWork.swift` | 新增 | 不變 |
| `Mirroring/SerialWorkQueue.swift` | 啟動工作時清掉排他區段的標記 | 不變 |
| `Engine/MigrationEngine.swift` | 同上 | 阻擋時也接受只讀的 `refreshReport` |
| `Engine/` 的 `LedgerComparison` | 不變 | 刪除重讀照片不同的訂單的 `confirmingPhotos` |
| `Mirroring/` 的 `LedgerWriteSnapshot`、`MirrorSequenceTracker`、`WritePermission`、`MirroredOperationError`、`MirroredWriteOutcome`、`ReturnedContent`、`ReturnedContentDifference` | 不變 | 不變 |
| `OrderMirror`、`CampaignMirror`、`LookupMirror` | `service` 的寫入改用縮短後的 `write` | 刪除 `service`，只留 `readProbes` |
| `Features/{Orders,Campaigns,Lookups}/Data/` 的 `OrderWriteBack`、`CampaignWriteBack`、`LookupWriteBack` | 新增 | 不變 |
| `SharedOrderAdapter`、`SharedCampaignAdapter`、`SharedLookupAdapter` | 寫入放進自己的 `Task`；結果讀不懂時標記未確認並要求比對 | `SharedOrderAdapter` 接手讀不出照片時的 `requestPhotoRepair` |
| `OrderService`、`CampaignService`、`LookupService` | `liveValue` 不變 | `liveValue` 直接由 `Shared…Adapter` 產生；`swiftData(database:)` 留給寫回、讀取探針與 Preview |
| `CurrencyMetadataService` | 共用環境改由 `sharedEnvironment` 取得 | `liveValue` 固定使用共用資料庫的快取；`previewValue` 不再轉呼叫 `liveValue`，改以 `SwiftDataCurrencyCache` 建立，和另外三個 Service 的 Preview 相同。`SwiftDataCurrencyCache` 也仍給 `SwitchProcedure` 複製快取 |
| `MigrationAssembly` | 組裝掛勾與三個寫回 adapter；建立讀取探針時把組裝用的環境傳給三個 `…Mirror` | 不變 |
| `App/Migration/MigrationBackgroundTime.swift` | 不變 | 移到 `App/LedgerBackgroundTime.swift` 並改名，等 `waitForCommits()` 與可省略的遷移閒置等待 |
| `Core/SharedBridge/SharedEnvironmentKey.swift` | 新增 `sharedEnvironment` 依賴。值是 optional，Preview 與測試可以沒有；由各 `liveValue` 與 Store 工廠在取用時中止，與 `ledgerMirroring` 相同 | 不變 |
| `MigrationOwnershipScanTests` | `.swiftData(` 的清單加三個寫回 adapter | 擁有者表的 `…Mirror` 只剩 `MigrationAssembly` |

- 三個 `…Mirror` 的建立式加 `environment:` 參數，自己不讀依賴：`MigrationAssembly` 的讀取探針在依賴注入之前就建立，那時還讀不到 `sharedEnvironment`。Service 的 `liveValue` 從 `sharedEnvironment` 取得環境後傳入。
- 背景時間的型別不留在 `App/Migration/`：`13` 之後全新安裝沒有遷移物件，`Effect.Commit` 仍需要背景時間。`MigrationAssembly` 的 `waitUntilIdle` 維持只等協調者與引擎。

`13` 停止寫回時，表中留在 Swift 的部分與 repository 內建立寫回操作的程式碼一起移除，寫入器只剩提交佇列。

### 寫回操作與寫入函式的對照

`WriteBackOperation` 是 sealed interface，分成 `OrderWriteBackOperation`、`CampaignWriteBackOperation`、`LookupWriteBackOperation`，各有 `name` (寫入函式的名稱，寫進問題紀錄)。參數只用既有的 `RawOrder`、`RawCampaign`、`RawReminderLink`、`RawFeeItem`、`RawOrderSource`、`RawPaymentMethod`、字串與列舉。

| 寫入函式 | 寫回操作 | 內容 |
| --- | --- | --- |
| `createOrder` | `Create` | 訂單與 `PhotoFile` 清單 |
| `saveOrder`、`updateStatus`、`updateReceiptStatus` | `SaveOrders` | 提交後的整筆內容，不含照片 |
| `saveOrderPersistingPhotos` | `SavePersistingPhotos` | 提交後的整筆內容與 `PhotoFile` 清單 |
| `removeOrder` | `Remove` | 訂單編號 |
| `mergeOrders` | `Merge` | 新訂單、`PhotoFile` 清單與來源編號 |
| `saveCampaign`、`removeCampaign`、`renameCampaign`、`saveReminderLink`、`removeReminderLink` | 各一個 | 相同的參數；`removeCampaign` 另帶回傳的行事曆事件識別碼 |
| `addItem`、`removeItem`、`renameItem`、`applyPaymentMethodEdit`、`addFeeItem`、`removeFeeItem`、`updateFeeItem`、`updateOrderSource`、`addAcceptedPaymentMethod` | 各一個 | 相同的參數 |

- 寫入函式現在有 20 個 (訂單 6、開團 5、主檔 9)，提交一對應 20 個函式。提交一之二把訂單改成 7 個 (移除 `saveOrders`，加 `updateStatus`、`updateReceiptStatus`)，共 21 個函式、19 種操作 (訂單 5、開團 5、主檔 9)。
- 提交一期間 `saveOrder`、`saveOrders` 仍會新增不存在的訂單，所以 `SaveOrders` 另帶這次新增的訂單的 `PhotoFile` 清單，由 `OrderWriteBack` 照「寫回的照片」的規則讀檔並寫入；已存在的訂單不帶照片，SwiftData 的照片不動。提交一之二移除「不存在就新增」時，同時拿掉這個清單。
- 主檔操作用到的 `LedgerLookupKind`、`LedgerManagedLookupKind`、`LedgerFeeItemCollision`、`LedgerOrderSourceCollision` 由 iosMain 的 `LookupLedger.kt` 移到同套件的 commonMain。
- 帶基底的存檔與兩個狀態更新寫回整筆內容，SwiftData 端不用重做規則。SwiftData 的批次整筆存檔就是現在 `OrderService` 的 `saveOrders`，它從 Service 的介面移除後，改為只給 `OrderWriteBack` 使用的 `OrderService.saveCommittedOrders(_:database:)`，內容與單一交易的寫法不變。
- **寫回 adapter**：把 Kotlin 的值經 `SharedRecordDecoder` 轉回 Swift 領域型別，呼叫 `swiftData(database:)` 的 Service，回傳 `MirroredWriteOutcome`。
  - 成功是 `.same`；失敗或被業務規則拒絕時和「成功」比較，得到 `.different`；`isOutcomeUnknown` 或換算失敗是 `.unknown`。
  - `removeCampaign` 仍比較事件識別碼。主檔的 9 個操作不再比較回傳的完整目錄，由每日比對與 `fetchCatalog`、`countOrders` 探針涵蓋，最多晚一天發現。
- **對照表測試**：commonTest 以記錄用的掛勾執行每個寫入函式，確認恰好一次 `beginWrite`、一次 `finishWrite` 與正確的操作，並且寫入時變更序號前進一次、沒有寫入時不前進；`androidHostTest` 以 Java 反射列出三個 repository 的公開函式，扣掉讀取函式後要和表相同，新增寫入函式沒有登記時測試失敗。反射要略過 synthetic 與名稱含 `$` 的函式 (`internal` 函式在 JVM 上也是公開的，名稱帶模組名)，並去掉名稱中 `-` 之後的部分 (參數含 inline class 時編譯器加上的雜湊)。

### 寫回的照片

- 操作帶共用資料庫照片檔的路徑、大小與雜湊 (`PhotoFile`)，不帶位元組：`12` 起由 Kotlin Store 寫入帶照片的訂單時 Swift 手上沒有位元組。
- `OrderWriteBack` 讀檔之後先核對 `PhotoFile.sha256`，與 `SharedOrderAdapter` 讀照片共用同一個函式。
- 檔案不在、讀不出來或雜湊不符時：這一筆整筆不重做，SwiftData 的照片不動，結果是 `.unknown`。已套用序號不前進，並要求讀過內容的比對，由對齊補回。直接寫回會讓毀損的檔案蓋掉 SwiftData 完好的那一份。
- 新增後立刻換照片或刪除同一筆訂單時，前一筆的檔案可能已經因為沒有訂單使用而刪除，也走這條路徑，使用者的操作不受影響。

### 寫回與排他區段的驗證

- 交錯：`repository-scenarios` 的操作序列交錯從 Swift Service 與 Kotlin 端送出，結束後兩邊的驗證 checksum 相同。
- 並發：兩個同時開始的寫入，一個來自 Service、一個來自 Kotlin 端，寫回順序等於提交順序。
- 前一筆寫回還沒有返回時，新的寫入照常返回，它的寫回排在後面。
- 比對進行中每 50 毫秒寫入一筆，共 20 筆，比對相同且沒有記錄不符。
- 比對期間留在佇列的寫回在恢復後失敗，引擎閒置時要求的下一次比對會做完，不會被判成區段內的誤用。
- 對齊進行中送出的存檔立刻提交，寫回在恢復之後執行，最後兩邊的驗證 checksum 相同。
- 三個時點終止後重新啟動：提交之後而 `finishWrite` 之前、排入寫回之後而執行之前、SwiftData 寫完之後而存檔序號之前。三者都看得出兩邊可能不同，對齊一次後相同。
- 一筆寫回失敗、下一筆成功時，已套用序號不越過失敗的那一筆。
- 寫回丟出取消錯誤之後，下一筆寫入與寫回照常完成。
- 排他區段等待中取消呼叫端，區段仍執行、鎖會放開、呼叫端收到結果。
- 資料庫關閉後寫入，立刻回報 `DatabaseUnavailable`，不等待。

### 訂單寫入帶基底，狀態更新改在交易內

**問題**：重新載入只更新訂單清單，不更新已開啟表單的草稿，也擋不住重新載入套用前的存檔。過期的整筆內容會蓋掉另一條路徑剛寫入的修改，寫回再把它帶進 SwiftData，每天的比對仍然相同，所以看不出來。

**Kotlin (`OrderRepository`)**

```kotlin
public suspend fun saveOrder(input: OrderInput, base: LedgerOrder): PersistenceResult<OrderSaveOutcome>
public suspend fun saveOrderPersistingPhotos(
    input: OrderInput, base: LedgerOrder,
): PersistenceResult<OrderSaveOutcome>
public suspend fun updateStatus(
    orders: List<SeenOrder>, status: OrderStatus,
): PersistenceResult<OrderUpdateOutcome>
public suspend fun updateReceiptStatus(
    order: SeenOrder, receiptStatus: PaymentReceiptStatus,
): PersistenceResult<OrderUpdateOutcome>
public suspend fun mergeOrders(
    newOrder: OrderInput, sources: List<LedgerOrder>,
): PersistenceResult<OrderMergeOutcome>

/** 呼叫端看到的訂單狀態 */
public data class SeenOrder(val orderId: String, val status: OrderStatus)

public sealed interface OrderSaveOutcome {
    public data object Saved : OrderSaveOutcome
    public data class Conflict(val current: LedgerOrder?) : OrderSaveOutcome
}
public sealed interface OrderUpdateOutcome {
    public data class Updated(val orders: List<LedgerOrder>) : OrderUpdateOutcome
    public data class Conflict(val current: List<LedgerOrder>) : OrderUpdateOutcome
}
public sealed interface OrderMergeOutcome {
    public data object Created : OrderMergeOutcome
    public data class IdentifierCollision(val orderId: String) : OrderMergeOutcome
    public data class SourcesChanged(val current: List<LedgerOrder>) : OrderMergeOutcome
}
```

`createOrder` 與 `removeOrder` 不變。移除不帶基底的 `saveOrder(input)` 與 `saveOrders(inputs)`，不再有「不存在就新增」的存檔。

**比對與寫入規則**，都在同一個交易內：

- 帶基底的存檔：讀出目前內容，和基底都轉成 `RawOrder` 後比較全部欄位。相同才寫入；不同或已刪除時不寫入，回報 `Conflict`，`current` 為 `null` 代表已刪除。
- 照片不列入比對：`fetchOrders` 不帶照片，基底沒有照片的內容。`saveOrder` 沿用現在的規則，不動照片。
- 日期：公開的函式要求完全相同。Swift 的 `Date` 是浮點數，換算成毫秒時可能少 1 毫秒，所以三個帶基底的函式各有一個同名、多收 `dateTolerance: Duration` 的 `internal` 版本，公開版本以 `Duration.ZERO` 轉呼叫它，只有 iosMain 的 `OrderLedger` 傳入 1 毫秒。容許值內視為沒有改日期，寫入時沿用資料庫目前的日期，原樣存回後日期才不會變。
  - 容許值不放進公開函式的參數：Kotlin Store 的呼叫端用不到，`12` 移除 Swift 入口時才能只刪 `internal` 版本。
- 商品編號在比對前正規化大小寫：Swift 與 Kotlin 產生的 UUID 字串大小寫不同。
- `updateStatus`、`updateReceiptStatus` 以 `OrderRecords.rewrite` 只改一個欄位，其他欄位保留資料庫目前的內容，並回傳改寫後的訂單。已不存在的編號略過。
  - 資料庫的狀態是「已合併」而 `SeenOrder` 不是時，不寫入並回報 `Conflict`；批次中任一筆如此就整批不寫入。
  - 呼叫端看到的就是「已合併」時允許改掉，和 2.8.0 的詳情相同。
  - `updateStatus` 的目標不可以是「已合併」，收到時回報 `UnstorableValue`，不寫入：只有合併流程可以產生這個狀態。
- `mergeOrders` 先查新編號有沒有撞號，再逐筆比對來源 (略過與新編號相同的來源)。任一來源不同或已刪除時不寫入，`SourcesChanged.current` 是還存在的來源的目前內容。
- 沒有寫入時變更序號不動，照片暫存檔由呼叫端的 `SharedPhotoStaging` 刪除，寫回只推進序號。

**iosMain 與 Swift**

- `OrderLedger` 的對應函式收 `StagedOrder`、`RawOrder` 基底與字串，回傳 `OrderSaveResult`、`OrderUpdateResult`、`OrderMergeResult`，各有對應的 case 與 `Failed(failure)`。
- `OrderService` 的簽名：

```swift
var saveOrder: @Sendable (_ order: LedgerOrder, _ base: LedgerOrder) async throws(OrderError) -> Void
var saveOrderPersistingPhotos: @Sendable (_ order: LedgerOrder, _ base: LedgerOrder) async throws(OrderError) -> Void
var updateStatus: @Sendable (_ orders: [SeenOrder], _ status: OrderStatus) async throws(OrderError) -> [LedgerOrder]
var updateReceiptStatus: @Sendable (_ order: SeenOrder, _ status: PaymentReceiptStatus) async throws(OrderError) -> [LedgerOrder]
var mergeOrders: @Sendable (_ newOrder: LedgerOrder, _ sources: [LedgerOrder]) async throws(OrderError) -> Void
```

- `OrderError` 加 `.conflict(current: LedgerOrder?)`、`.statusConflict(current: [LedgerOrder])` 與 `.mergeSourcesChanged(current: [LedgerOrder])`。
- 基底與要存的內容走同一個 `LegacyRecordConverter`，換算的誤差才會相同。
- `swiftData(database:)` 的版本跟著新簽名，但不比對基底：它只剩寫回、讀取探針與 Preview 使用。

### 衝突時 TCA 的處理

- 基底是 `OrderEditFeature.State.original`，也就是開啟表單時的內容。`resolveWriteResult` 改以 `original` 建立要存的訂單，不再查目前的 `state.orders`；否則基底和內容會來自不同時間。`original` 不是 `nil` 時一律是更新，不會改成新增。
- 合併的基底是 `OrdersFeature` 計算合併草稿時用到的兩筆完整訂單。它們以 `sources: [LedgerOrder]` 依序經 `mergeCandidateCompleted`、`mergeConfirmationDue` 與 `OrderEditFeature.State.Prefill` (取代它的 `mergeSourceIDs`) 存進 `OrderEditFeature.State` 的 `mergeSources`；`mergeSourceIDs` 由它推導，`OrderMergeSavePlan` 直接以它當基底。
  - 途中不可以再用編號從 `state.orders` 查來源：草稿的金額由較早的內容算出，查到的卻可能是重新載入之後的內容，這時基底和資料庫相同，過期的草稿會被當成沒有衝突。
- 收到衝突的處理順序，全部在同一次 reducer 更新：
  1. 把 `current` 套進共用訂單；已刪除的移除。
  2. 取消進行中的重新載入並重新開始一次 (見下一節)。
  3. 送出 `.delegate(.failed(.conflict(isDeleted:)))`，沿用既有的寫入失敗通知。文字說明訂單已在別處更新、這次沒有儲存；已刪除時說明訂單已不存在、這次沒有儲存，並關閉它的詳情。
- 合併衝突先回復樂觀更新，再照上面的順序處理，文字相同。
- **開啟表單前先等寫入的回應**：改了狀態之後立刻按編輯時，`state.orders` 還是舊內容，以它當基底的存檔會和自己剛才的修改衝突。
  - `OrderWritesFeature` 以訂單編號記錄還沒有回應的寫入，成功與失敗都清除。
  - 編輯在開啟時檢查這一筆，合併在計算草稿時檢查主要訂單與候選訂單。還有寫入沒有回應時先記下請求，等回應套用之後才以最新的內容繼續；寫入失敗也照樣繼續。
  - 只保留最後一個請求。回應到達時已經有其他呈現，或訂單已經刪除，就放棄它。
- 不重建表單、不保留輸入、不列出衝突的欄位，也不提供以新編號重建已刪除的訂單。Phase 4 的所有視窗共用同一個根 `Store`，表單開啟時每個視窗都顯示同一張 modal sheet，開著表單時很少會有另一筆修改；`12` 起每個視窗各有自己的畫面狀態，完整的衝突畫面由 `12` 做。

### 資料同步：任何帳本變更都強制刷新 TCA 的帳本狀態

**變更序號**只有一套，由 `DatabaseHandle` 持有：

```kotlin
/** 帳本內容的變更序號：只增加，不說明改了什麼 */
public class LedgerChanges internal constructor() {
    private val mutableSequence = MutableStateFlow(0L)
    public val sequence: StateFlow<Long> = mutableSequence.asStateFlow()
    internal fun advance() { mutableSequence.update { it + 1 } }
}
```

- 加一的時機只有三處：`LedgerWriter` 提交一筆寫入並排入寫回之後；`DatabaseHandle` 開啟、建立、關閉或移開資料庫之後；`LedgerDatasetRepository` 匯入與 `MigrationStateRepository.clearLedgerTables` 清空之後。
- 不放在 `DatabaseHandle.write`：寫回的統計與遷移狀態寫在同一個資料庫，每筆寫入會多觸發一次沒有意義的重新載入。
- 不帶實體類型與來源：漏列一種就會回到資料沒有更新的問題，而重新載入的成本可以接受。
- 給 Swift 的入口是 `SharedEnvironment.ledgerChangeFeed()`，回傳 `:data` iosMain 的 `LedgerChangeFeed`：`changes: Flow<Long>` 與同步的 `currentSequence(): Long`。不直接交出 `LedgerChanges`，因為它公開 `StateFlow`。
- Swift 端是 `Core/SharedBridge/LedgerChangeClient.swift` 的 TCA 依賴，成員是 `changes: () -> AsyncStream<Int64>` 與 `currentSequence: () -> Int64`。`RootLaunchFeature` 在關卡變成 `ready` 時以帶 cancel id 的長效 effect 訂閱，收到後對三個載入子功能送出 `refreshRequested(sequence:)`。

**重新載入的規則**：`OrdersLoadFeature`、`LookupCatalogFeature`、`CampaignLoadFeature` 使用同一個值型別 `LedgerRefreshGate` (`Core/SharedBridge/`)。它只判斷下一步要做什麼，不讀依賴、不執行 effect；規則只在它的測試驗證一次，各 Feature 只測接線。

| 欄位 | 內容 |
| --- | --- |
| `readSequence: Int64?` | 目前內容或進行中的讀取開始之前的變更序號 |
| `needsRefresh: Bool` | 現在不能重新載入，之後要補一次 |
| `isHoldingRefreshes: Bool` | 記憶體的內容比資料庫新，還在等寫入的回應：訂單合併的樂觀更新、開團的自動結單 |

收到 `refreshRequested(sequence:)`，依序判斷：

1. 還沒有載入成功，也沒有在載入：不處理。之後的第一次載入本來就會讀到。
2. `sequence` 不大於 `readSequence`：不處理，讀取是在這個變更之後才開始的。
3. 第一次載入還在進行，或 `isHoldingRefreshes`：設定 `needsRefresh`。
4. 其他：先記下 `currentSequence()` 為 `readSequence`，再以取消前一次的方式讀取。不切換到載入中，也不清掉目前的內容。

收到讀取的結果 (帶讀取之前的序號)，依序判斷：

1. 第一次載入：一律先套用結果或顯示失敗，不會一直停在載入中。設過 `needsRefresh`，或序號小於 `currentSequence()` 時，接著重新載入一次，所以首次載入途中的變更不會遺失。
2. `isHoldingRefreshes`：丟棄並設定 `needsRefresh`。
3. 序號小於 `currentSequence()`：丟棄並重新讀取一次。
4. 成功：套用；第一次載入失敗後的重新載入成功時，同時清除錯誤並設定 `hasLoaded`。失敗：保留目前的內容並記錄，把 `readSequence` 清空，讓下一次變更再試；不顯示錯誤，因為畫面上的內容仍可使用。

- 第一次載入與重新載入共用同一個 cancel id，使用者按重試時會取消進行中的重新載入。
- 載入子功能另有 `restartRefresh(sequence:)` 給容器在套用寫入結果時直接呼叫：規則和上面相同，只略過第 2 條，因為這時要取消的正是已經開始的讀取。它回傳的 effect 會取消前一次讀取。

套用內容之後：

- **詳情跟著更新**：成功套用後，載入子功能送出 `.delegate(.contentApplied)`，容器執行現有的 `applyLoadedOrders()` 或 `applyLoadedCampaigns()`，關閉已經不存在的詳情。現在的 `.onChange(of: \.load.hasLoaded)` 移除：重新載入時 `hasLoaded` 不會改變，只靠它時，訂單由 Kotlin 端刪除後詳情仍開著。
- **自動結單只在第一次成功套用內容時執行**，和 2.8.0 相同，都是每次啟動判斷一次。寫入期間設定 `isHoldingRefreshes`，全部寫完或中途失敗後清除並重新載入一次，所以一次結單多筆時每筆只寫一次。重新載入只套用內容，不判斷結單：否則使用者把已過結單日的開團改回進行中，存檔觸發的重新載入會立刻把它結單。
- **主檔目錄**的重新載入使用自己的回應，不送出 `loadFinished` (它會推進啟動流程)，也不把 `hasLoaded` 改回 `false`。部分種類失敗時只更新讀到的種類，並清空 `readSequence`。

寫入的回應：

- `OrdersFeature` 在同一次 reducer 更新內套用寫入的結果並呼叫 `restartRefresh(sequence:)`，所以不會先套用寫入的結果、再被較舊的讀取蓋掉。開團與主檔由序號比較擋掉過期的結果，不用另外處理。
- 變更序號在寫入的回應之前就前進，重新載入可能先完成，寫入的回應要能套用在已經是最新的內容上：刪除的訂單已經不在清單時，仍送出 `.delegate(.deleted(id))` 關閉詳情並顯示結果；新增的訂單已經有相同編號時改為取代，不插入第二筆。
- 訂單合併：送出樂觀更新時設定 `isHoldingRefreshes`，收到成功或失敗的回應後清除並重新載入一次。失敗時只回復這次動到的訂單 (移除新訂單、把來源換回合併前的內容)，不再以 `previousOrders` 整份覆寫，否則會蓋掉等待期間的其他修改。

**代價**：TCA 自己的寫入也多一次讀取，1,000 筆訂單每次約 76 毫秒 (`08` 以最佳化建置在 iPhone 17 模擬器量到 5 次 0.38 秒)。`12` 搬完訂單後移除。

### 查詢的熱來源

Kotlin Store 不直接呼叫 repository 的讀取，而是訂閱每種查詢唯一的熱來源 (`:data` commonMain)：

```kotlin
/** Store 讀取帳本的介面 */
public interface LedgerQuerySource<out T : Any> {
    public val results: Flow<LedgerQueryResult<T>>
    /** 重新讀取一次，給使用者按重試時使用 */
    public fun reload()
}

/** 帳本每一種查詢的來源；一種查詢一個屬性 */
public class LedgerQueries(public val orders: LedgerQuerySource<List<LedgerOrder>>)

/** 一次讀取分送所有訂閱者，變更後自動重讀 */
public class LedgerQuery<T : Any>(
    private val changes: LedgerChanges,
    scope: CoroutineScope,
    private val load: suspend () -> PersistenceResult<T>,
) : LedgerQuerySource<T> {
    private val reloads = MutableStateFlow(0L)

    private val reads: Flow<LedgerQueryResult<T>> = combine(changes.sequence, reloads) { _, _ -> }
        .conflate()
        .map {
            val sequence = changes.sequence.value
            LedgerQueryResult(sequence, readContent())
        }
        .shareIn(scope, SharingStarted.WhileSubscribed(replayExpirationMillis = 0), replay = 1)

    /** 略過比這一批訂閱者加入時更舊的結果 */
    override val results: Flow<LedgerQueryResult<T>> = …

    override fun reload() { reloads.update { it + 1 } }
}

public class LedgerQueryResult<out T : Any>(public val changeSequence: Long, public val content: PersistenceResult<T>)
```

- `readContent()` 呼叫 `load`，未預期的例外轉成 `FetchFailed`：例外不可以讓共用的來源結束。
- 讀取進行中的多次變更合併成下一次讀取。訂閱者都離開時停止並丟掉保留的結果，下次進入重新讀取，不會先顯示過期的內容。
  - 最後一個訂閱者在讀取途中離開時，`shareIn` 要等那次讀取結束才丟得掉保留的結果。`results` 因此記下這一批訂閱者的人數與第一個加入時的序號，略過更舊的結果；其他人訂閱中時加入的人仍立刻收到最新的一份。
  - 保留的最新結果是讀取失敗時，加入的人不收到它，來源改為再讀一次。
- Store 只依賴 `LedgerQuerySource`，不依賴 `LedgerQuery` 與 repository：測試以替身送出結果，不需要資料庫。寫入也一樣只依賴介面，由第一個會寫入的 `11` 加入。
- Koin 只登記 `LedgerQueries`，不個別登記每種查詢：Koin 以去掉泛型的類別當鍵，兩個 `LedgerQuery` 會互相覆蓋，而且 `verify()` 看不出來。`10`、`11` 新增查詢時在 `LedgerQueries` 加屬性。
- 本 change 只建立訂單的查詢，它的讀取經 `OrdersQueryLoader` (`fun interface`，由 Koin 註冊，預設呼叫 `OrderRepository.fetchOrders`)。這是故障注入的唯一接縫。
- 熱來源使用 App 壽命的 scope (`Dispatchers.Default`)，`SharedEnvironment.close()` 先取消它並等它結束，再關閉資料庫：關閉會讓序號前進，順序相反時會多讀一次。
- 未採用 SQLDelight 的 `asFlow`：它保存綁在連線上的查詢物件並自行重查，不經 `DatabaseHandle` 的獨占區段，讀訂單要查多張表時可能讀到寫入前後混合的內容，失敗也會以例外丟出。
- **要量的事**：從點選「客戶」到第一份內容的時間 (500 筆訂單、iPhone 17 模擬器、最佳化建置，取 20 次的 p95)。2.8.0 沿用 Root 已載入的訂單，這裡要讀一次。100 毫秒以內維持現在的做法；超過時改成保留最後一份結果，訂閱時若它的變更序號等於目前的序號就先顯示。

### Store 的形狀：同步處理意圖、有緩衝的輸出、以畫面為粒度

- 自訂 Store 對應 TCA 的概念：reducer 是純函式，副作用帶識別鍵並以意圖回報結果，輸出是交給父層的跨 feature 事件。依賴由 Koin 在建立時注入，reducer 不直接讀全域。
- 理由：`BLNumberField` 寫入後立即讀回，所以 `send` 返回時狀態必須已經更新；畫面被蓋住時「已儲存」一類的輸出不能遺失；沒有畫面的子 reducer 各自成為 Store 時，協調會落在 Swift。
- 粒度：一個畫面一個 Store。沒有畫面的 TCA 子 Feature (載入、寫入) 併入所屬畫面的 reducer，以純函式組合。跨畫面只有兩種協調：資料經查詢的熱來源，導覽經輸出。
- 依賴只有介面：讀取依賴 `LedgerQuerySource`，寫入依賴寫入介面 (`11` 加入)，平台能力依賴各自的介面，不直接依賴 repository 與 `DatabaseHandle`。
- 導覽路徑與呈現狀態屬於平台的 Coordinator：Phase 4 期間由 TCA 父層承擔。`OrdersPresentationFeature`、`OrdersDetailNavigationFeature`、`CampaignPresentationFeature` 不搬成 Kotlin Store。

**契約骨架** (`:presentation` commonMain，套件 `com.leoho.buyledger.shared.presentation`；註解省略)：

```kotlin
public interface Reducer<S : Any, I : Any, O : Any> {
    /** 由注入的依賴同步算出，不可拋出例外 */
    public fun initialState(): S
    /** 純函式，不可有副作用 */
    public fun reduce(state: S, intent: I): Next<S, I, O>
}

public class Next<out S : Any, out I : Any, out O : Any>(
    public val state: S,
    public val effects: List<Effect<I>> = emptyList(),
    public val outputs: List<O> = emptyList(),
)

/** 識別鍵會寫進 log，不可含名稱、備註與金額 */
public interface EffectKey

public interface ComputeScope {
    /** 副作用的本體在主執行緒，費時的計算放進 block，由計算用的派送器執行 */
    public suspend fun <T> compute(block: suspend () -> T): T
}

public interface EffectScope<in I : Any> : ComputeScope {
    /** 回到主執行緒處理 intent，處理完才返回；副作用已經取消時不處理 */
    public suspend fun emit(intent: I)
}

public sealed interface Effect<out I : Any> {
    /** 一般副作用：close() 與同鍵取消都會停止它 */
    public class Run<out I : Any>(
        public val key: EffectKey,
        public val cancelInFlight: Boolean,
        public val failureIntent: I?,
        public val work: suspend EffectScope<I>.() -> Unit,
    ) : Effect<I>

    public class Cancel(public val key: EffectKey) : Effect<Nothing>

    /** 會寫入資料的副作用：關閉後仍要完成，不能取消，也沒有「取消前一個」 */
    public class Commit<out I : Any>(
        public val key: EffectKey,
        public val failureIntent: I,
        public val work: suspend ComputeScope.() -> CommitResult<I>,
    ) : Effect<I>
}

public sealed interface CommitResult<out I : Any> {
    public val intent: I
    public class Completed<out I : Any>(override val intent: I) : CommitResult<I>
    /** code 只含失敗的種類，不含使用者資料 */
    public class Failed<out I : Any>(override val intent: I, public val code: String) : CommitResult<I>
}

public enum class StoreFaultKind { OFF_MAIN_THREAD, REDUCER_FAILED, EFFECT_FAILED, LATE_COMMIT_FAILED, LOAD_FAILED }

/** 由平台實作；可能在任何執行緒呼叫，不可等待 */
public interface StoreFaultReporter {
    public fun report(kind: StoreFaultKind, detail: String)
}

/** 所有 Store 共用的執行環境 */
public class StoreRuntime(
    internal val mainDispatcher: CoroutineDispatcher,
    private val computeDispatcher: CoroutineDispatcher,
    internal val isMainThread: () -> Boolean,
    internal val faultReporter: StoreFaultReporter,
) {
    /** App 壽命的 scope，只執行 Effect.Commit */
    internal val commitScope = CoroutineScope(SupervisorJob() + mainDispatcher)

    internal suspend fun <T> compute(block: suspend () -> T): T = withContext(computeDispatcher) { block() }

    init {
        require(mainDispatcher.isDispatchNeeded(EmptyCoroutineContext)) {
            "mainDispatcher 會直接執行，副作用會在 send 返回前回報"
        }
    }

    /** 等到所有 Commit 結束，包含它們接著產生的 */
    public suspend fun waitForCommits() {
        while (true) {
            val commits = commitScope.coroutineContext.job.children.toList()
            if (commits.isEmpty()) return
            commits.joinAll()
        }
    }
}
```

```kotlin
public class Store<S : Any, I : Any, O : Any>(
    private val reducer: Reducer<S, I, O>,
    private val runtime: StoreRuntime,
) {
    private val scope = CoroutineScope(SupervisorJob() + runtime.mainDispatcher)
    private val mutableState = MutableStateFlow(reducer.initialState())
    private val mutableOutputSequence = MutableStateFlow(0L)
    private val pendingIntents = ArrayDeque<I>()
    private val outputs = mutableListOf<O>()
    private val runningJobs = mutableMapOf<EffectKey, MutableList<Job>>()
    private val runningCommits = mutableListOf<EffectKey>()
    private var isProcessing = false
    private var isClosed = false

    /** 關閉後停在最後的值，不會結束 */
    public val state: StateFlow<S> = mutableState.asStateFlow()

    /** 送出的輸出總數，只用來通知 */
    public val outputSequence: StateFlow<Long> = mutableOutputSequence.asStateFlow()

    /** 供測試確認 */
    internal val runningEffectKeys: List<EffectKey> get() = runningJobs.flatMap { (key, jobs) -> jobs.map { key } }
    internal val runningCommitKeys: List<EffectKey> get() = runningCommits.toList()
    internal val hasUnfinishedEffects: Boolean get() = scope.coroutineContext.job.children.any()

    public fun send(intent: I) {
        if (!isOnMainThread("send")) {
            scope.launch { send(intent) }
            return
        }
        if (isClosed) return
        pendingIntents += intent
        if (isProcessing) return
        isProcessing = true
        try {
            while (true) process(pendingIntents.removeFirstOrNull() ?: break)
        } finally {
            isProcessing = false
        }
    }

    public fun takeOutputs(): List<O> {
        if (!isOnMainThread("takeOutputs")) return emptyList()
        return outputs.toList().also { outputs.clear() }
    }

    /** 可以重複呼叫；不影響已經開始的 Commit */
    public fun close() {
        if (!isOnMainThread("close")) {
            scope.launch { close() }
            return
        }
        isClosed = true
        scope.cancel()
        outputs.clear()
        runningJobs.clear()
    }

    private fun process(intent: I) {
        val next = try {
            reducer.reduce(mutableState.value, intent)
        } catch (exception: Exception) {
            report(StoreFaultKind.REDUCER_FAILED, "${exception::class.simpleName}")
            return
        }
        mutableState.value = next.state
        if (!isClosed && next.outputs.isNotEmpty()) {
            outputs += next.outputs
            mutableOutputSequence.value += next.outputs.size
        }
        // 處理到一半被關閉時，只有寫入仍要啟動
        next.effects.forEach { effect ->
            when (effect) {
                is Effect.Commit -> start(effect)
                is Effect.Cancel -> cancelRunning(effect.key)
                is Effect.Run -> if (!isClosed) start(effect)
            }
        }
    }

    private fun start(effect: Effect.Run<I>) {
        if (effect.cancelInFlight) cancelRunning(effect.key)
        // 主派送器一定排隊，工作開始前已經登記完成
        runningJobs.getOrPut(effect.key) { mutableListOf() } += scope.launch { perform(effect) }
    }

    private fun start(effect: Effect.Commit<I>) {
        runningCommits += effect.key
        runtime.commitScope.launch { perform(effect) }
    }

    private fun cancelRunning(key: EffectKey) {
        runningJobs.remove(key)?.forEach { it.cancel() }
    }

    private suspend fun perform(effect: Effect.Run<I>) {
        val job = currentCoroutineContext().job
        try {
            effect.work(Emitter(job))
        } catch (exception: Exception) {
            // 自己被取消時照常結束；沒有被取消卻收到取消例外 (Swift 拋出、逾時) 算失敗
            job.ensureActive()
            report(StoreFaultKind.EFFECT_FAILED, "${effect.key}，${exception::class.simpleName}")
            effect.failureIntent?.let(::send)
        } finally {
            runningJobs[effect.key]?.remove(job)
        }
    }

    private suspend fun perform(effect: Effect.Commit<I>) {
        val result = try {
            effect.work(Computer())
        } catch (exception: Exception) {
            // 這個 scope 不會被取消，所以取消例外也算失敗
            if (!isClosed) report(StoreFaultKind.EFFECT_FAILED, "${effect.key}，${exception::class.simpleName}")
            CommitResult.Failed(effect.failureIntent, "${exception::class.simpleName}")
        }
        runningCommits -= effect.key
        when {
            !isClosed -> send(result.intent)
            result is CommitResult.Failed ->
                report(StoreFaultKind.LATE_COMMIT_FAILED, "${effect.key}，${result.code}")
        }
    }

    private fun isOnMainThread(function: String): Boolean {
        if (runtime.isMainThread()) return true
        report(StoreFaultKind.OFF_MAIN_THREAD, function)
        return false
    }

    private fun report(kind: StoreFaultKind, detail: String) {
        runtime.faultReporter.report(kind, "${reducer::class.simpleName}：$detail")
    }

    private inner class Computer : ComputeScope {
        override suspend fun <T> compute(block: suspend () -> T): T = runtime.compute(block)
    }

    private inner class Emitter(private val job: Job) : EffectScope<I> {
        override suspend fun <T> compute(block: suspend () -> T): T = runtime.compute(block)

        override suspend fun emit(intent: I) {
            withContext(runtime.mainDispatcher) { if (job.isActive) send(intent) }
            // 處理這個意圖可能取消了自己
            currentCoroutineContext().ensureActive()
        }
    }
}
```

**一次 `send` 的順序**：確認在主執行緒而且沒有關閉 → 意圖進佇列，正在處理時就返回 → 取出一個意圖執行 reducer → 發佈狀態 → 輸出進佇列並前進 `outputSequence` → 依序取消或排入副作用 → 佇列還有意圖就繼續，沒有就返回。副作用在之後的主佇列工作才開始。

| 項目 | 定案 |
| --- | --- |
| 重入 `send` | 排入佇列，最外層返回前處理完，每個意圖各發佈一次狀態 |
| 副作用啟動 | 主派送器一定排隊 (`Dispatchers.Main`，不可用 `immediate`)，所以都在 `send` 返回之後。建立 `StoreRuntime` 時檢查一次，由 Koin 的驗證測試涵蓋 |
| 非主執行緒呼叫 | 回報 `OFF_MAIN_THREAD`。`send`、`close` 改排到主執行緒；`takeOutputs` 回傳空清單並保留輸出 |
| 輸出 | 依序保留到取走；一個意圖送出多個輸出時只通知一次；關閉時還沒取走的丟棄，所以宿主關閉前要先取完 |
| 同鍵取消 | `cancelInFlight` 先取消再啟動，不等舊的結束；舊的之後回報的意圖一律丟棄。`Cancel` 取消同鍵的全部 `Run` |
| `Run` 的未預期例外 | 回報 `EFFECT_FAILED`，再處理 `failureIntent`；其他副作用不受影響 |
| reducer 丟出例外 | 回報 `REDUCER_FAILED`，狀態不變，繼續處理下一個意圖；「處理中」的標記一定還原 |
| `Error` 類 (記憶體不足、斷言失敗) | 不接，讓 App 或測試失敗 |
| 費時的計算 | 副作用以 `compute` 執行，reducer 與工作本體都在主執行緒。`Store` 不自行切換派送器，所以測試以同一個排程器控制全部工作 |
| 處理途中被關閉 | 關閉前已經收下的意圖仍處理完：輸出丟棄、`Run` 不啟動、`Commit` 照常啟動，排在後面的儲存才不會遺失。最外層的 `send` 返回後狀態不再改變 |
| 關閉之後 | `send` 沒有作用；`currentState()` 是最後的值；`takeOutputs()` 是空清單；兩個串流不再有新值，也不結束 |

**會寫入資料的副作用** (`Effect.Commit`)：

- 在 `StoreRuntime` 的 App 壽命 scope 執行。`close()`、`Cancel` 與同鍵的 `Run` 都不影響它；型別上沒有 `cancelInFlight`，所以寫不出「取消前一個寫入」。
- `send` 之後同一輪就 `close()`，寫入仍然完成。條件是送出的意圖直接回傳 `Commit`：不可以先啟動 `Run` 再由它回報的意圖啟動 `Commit`，因為關閉後 `Run` 回報的意圖會被丟棄。需要的前置檢查寫在 reducer 或 `Commit` 的工作內。
- 關閉後完成的成功不通知這個 Store，其他畫面由變更序號更新。關閉後得到的失敗以 `LATE_COMMIT_FAILED` 交給 `StoreFaultReporter`，不會無聲丟棄。
- 宿主收到寫入完成的輸出之後才關閉會寫入的 Store；上面的保證只給使用者提早離開的情況。
- `waitForCommits()` 經 `SharedEnvironment.waitForCommits()` 提供。`LedgerBackgroundTime` 申請背景時間後先等它，再等遷移的閒置 (提交、寫回與引擎)：寫入完成時寫回已經排好，所以照這個順序各等一次就涵蓋當時的全部工作。等待期間回到前景又啟動新的寫入，再進入背景時，歸還時間之前要再等一輪。
  - 遷移的閒置等待可以省略：`13` 之後全新安裝沒有遷移物件，`Commit` 仍需要背景時間。
  - 時間用完而被終止時，沒有提交的寫入等於沒有發生；已提交而沒有寫回的由下次啟動對齊。
- 本 change 沒有會寫入的正式 Store，只實作契約與測試。第一個使用者在 `11`，畫面關閉後的失敗怎麼告知使用者由 `11` 定案。

### Store 的測試工具

- `StoreTester` 放 `:presentation` 的 commonTest，對應 TCA 的 `TestStore`，窮舉式是唯一的模式。例外要在原地寫理由，沿用 `test-guard-effectiveness`。
- 骨架：

```kotlin
internal class StoreTester<S : Any, I : Any, O : Any>(reducer: Reducer<S, I, O>, val testScope: TestScope) {
    /** 送出意圖並說明狀態變化；不寫 change 代表狀態不變 */
    fun send(intent: I, change: S.() -> S = { this })
    /** 說明副作用回報的下一個意圖與狀態變化；還沒有意圖時先執行目前時間的工作 */
    fun receive(intent: I, change: S.() -> S = { this })
    /** 說明到目前為止的全部輸出 */
    fun expectOutputs(vararg expected: O)
    /** 說明一個錯誤 */
    fun expectFault(kind: StoreFaultKind)
    /** 確認沒有遺漏再關閉；runningEffects 是預期還在執行的 Run，例如持續訂閱資料 */
    fun finish(runningEffects: Set<EffectKey>)
}

internal fun <S : Any, I : Any, O : Any> testStore(
    makeReducer: TestScope.() -> Reducer<S, I, O>,
    runningEffects: Set<EffectKey> = emptySet(),
    body: suspend StoreTester<S, I, O>.() -> Unit,
): TestResult = runTest {
    val tester = StoreTester(makeReducer(), this)
    tester.body()
    tester.finish(runningEffects)
}
```

- 內部以包一層的 reducer 記錄每個處理過的意圖、狀態與輸出，`StoreRuntime` 的兩個派送器都使用 `StandardTestDispatcher(testScope.testScheduler)`。
- `FakeLedgerQuerySource` 也放 commonTest：以 `MutableSharedFlow(replay = 1)` 送出測試給的結果，並記錄 `reload()` 的次數。Store 的測試不需要資料庫。
- `send`、`finish` 之前還有沒說明的意圖、輸出或錯誤時測試失敗。`finish` 另外確認沒有未完成的 `Commit`、執行中的 `Run` 和預期相同、關閉後副作用有回應取消。
- 狀態不同時列出值不同的欄位：以 data class 的 `toString()` 拆出最外層的 `欄位=值`，拆不出來時印出兩份完整內容。Kotlin/Native 沒有屬性反射。
- 四個故意失敗的測試 (未說明的狀態變化、未接收的意圖、未處理的輸出、未完成的 `Commit`) 確認工具真的會失敗。

### 給 Swift 的外觀類別

- 每個 feature 一個 `<Feature>StoreFacade`，放 `:presentation` 的 iosMain，建構式為 `internal`，由同模組的 `make<Feature>StoreFacade(store)` 建立，只包住已經建好的 `Store`。成員固定是 `state: Flow<<Feature>State>`、`outputSequence: Flow<Long>`、`currentState()`、`send(intent)`、`takeOutputs()`、`close()`，只轉呼叫 `Store`。
- **Store 在 commonMain 建立**，iOS 與 Android 用同一條路徑：`:presentation` 的 `makeCustomersStore(runtime, orders, nameCollator)` 建立 `Store` 並送出第一個意圖；`:bridge` commonMain 有一個 `internal` 函式從容器取出這些依賴並呼叫它，iOS 的入口與 Android 的定義都呼叫這個函式。commonTest 以測試容器把每個函式各執行一次，漏登記依賴時測試失敗。
  - 不把各 feature 的 `Store` 登記到 Koin：Koin 以去掉泛型的類別當鍵，每個 `Store<…>` 會互相覆蓋。
- Swift 的入口是 `SharedEnvironment` 的成員，例如 `makeCustomersStore(): CustomersStoreFacade`，不寫全域頂層函式：測試各自建立環境，全域函式只能取到 App 的容器。
- 狀態、意圖與輸出宣告在 `:presentation` commonMain，是 data class 或 sealed interface；頂層狀態一律是 data class。金額為字串，日期為毫秒，不出現 `BigDecimal`、`Instant` 與 `:domain` 的型別。副作用回報用的意圖宣告為 `internal`，Swift 看不到也送不出去。`checkSwiftInterface` 檢查。
- `StoreRuntime` 由 iOS 的模組以 `makeStoreRuntime(faultReporter)` (`:presentation` iosMain) 註冊為啟動時建立的單例：`Dispatchers.Main`、`Dispatchers.Default`、`NSThread.isMainThread`。
- `StoreFaultReporter` 的 Swift 實作是 `Core/Platform/SharedStoreFaultReporter.swift`：先寫 `AppLogger.sharedStore` 的 fault；`LATE_COMMIT_FAILED` 與 `LOAD_FAILED` 不是程式寫錯，只記錄；其他種類再呼叫 `assertionFailure`，偵錯版中止、正式版返回。

### Swift 端以 ViewState 對映 Kotlin 狀態

- 每個 feature 一個 Swift 值型別 `<Feature>ViewState`，由外觀類別的狀態建立。錯誤代碼、列舉、日期毫秒值在對映時轉換；貨幣文字與日期標題由各列與各標題自己的 view 格式化，沒有顯示的列就不花這個成本。列 view 只收列的值，不收宿主。
- view、Preview 與 snapshot 只依賴 `ViewState` 與 `send` 閉包，不引用外觀類別，也不需要 Koin 或資料庫。
- **金額**：型別是 `Decimal?`，`nil` 代表格式錯誤。格式錯誤時顯示「—」、該欄不可編輯、表單不可存檔，並記一筆 fault，只寫欄位名稱、不寫內容。絕不當成 0。
- **換算的時機量測後才定**：同時量三種寫法，選第一個通過門檻的，順序是寫法由少到多：
  1. 立即換算：對映時全部轉成 `Decimal?`。
  2. 沿用 Swift 列：同 1，但 Kotlin 列和上次是同一個物件 (`===`) 時直接沿用上次的 Swift 列。
  3. 延後換算：`ViewState` 存 `DeferredDecimal` (`Core/SharedBridge/`)，對映時只檢查格式，view 讀取時才換算。
  - 結果是第 2 種，另外兩種已刪除。寫法收在 `Shared/SharedStore/SharedRowCache`，`10` 至 `15` 有大量列又逐字篩選的清單直接使用，不各寫一份；一次只有少量列、或每次收到的都是新資料的畫面 (例如客戶頁) 不需要。
- 列的快取由對映持有，宿主的介面不變。同一次建立的列都保留，篩掉的列再出現時不重新對映；重新建立過列時全部丟棄，所以狀態要帶第幾次建立 (`generation`)。

### Swift 宿主、handle 與 TCA 元素

都放 `Shared/SharedStore/`，不引用任何 Feature 的型別，也不引用外觀類別。需要 TCA 的部分 (`SharedStoreElementFeature`、把輸出接成 `.delegate` 的 view、把移除的項目包成 `Effect` 的函式) 另放 `Shared/SharedStore/TCA/`，其餘檔案不 `import` TCA：`12` 移除 TCA 時只刪這個子目錄。匯出的外觀類別不能遵循帶 associated type 的 Swift 協定，所以宿主收一個裝著閉包的 struct，測試以閉包替身建立。

```swift
/// 宿主需要的 Kotlin Store 入口
@MainActor
struct SharedStoreSource<ViewState: Equatable, Intent, Output> {
    /// 和 `previous` 是同一個狀態物件時為 `nil`
    let readIfChanged: (_ previous: AnyObject?) -> (state: AnyObject, viewState: ViewState)?
    let send: (Intent) -> Void
    let takeOutputs: () -> [Output]
    let observeState: (_ onChange: @escaping @MainActor () -> Void) async -> Void
    let observeOutputs: (_ onChange: @escaping @MainActor () -> Void) async -> Void
    let close: () -> Void

    /// 由外觀類別的成員建立；`StoreState` 是 Kotlin 的狀態，只出現在這裡
    init<StoreState: AnyObject>(
        currentState: @escaping () -> StoreState,
        makeViewState: @escaping (StoreState) -> ViewState,
        // 其餘成員同上
    )
}

@Observable
@MainActor
final class SharedStoreHost<ViewState: Equatable, Intent, Output> {
    private(set) var viewState: ViewState
    @ObservationIgnored private var mappedState: AnyObject

    /// 送出意圖，返回前 `viewState` 已是新值
    func send(_ intent: Intent)
    /// getter 讀宿主目前的 `viewState`，setter 送出意圖
    func binding<Value>(
        _ read: @escaping @MainActor (ViewState) -> Value,
        send makeIntent: @escaping @MainActor (Value) -> Intent
    ) -> Binding<Value>
    /// 訂閱狀態與輸出，直到呼叫的 `Task` 取消
    func observe(onOutputs: @escaping @MainActor () -> Void) async
    func takeOutputs() -> [Output]
}

/// 持有唯一一個宿主，由 TCA 元素的 state 保存；同一個實例才相等
@MainActor
final class SharedStoreHandle<ViewState: Equatable, Intent, Output>: Identifiable {
    let host: SharedStoreHost<ViewState, Intent, Output>
    private(set) var isClosed: Bool
    /// 取走等待中的輸出並逐一交給 `onOutput`；每次交出前都確認還沒 `detach()`
    func deliverOutputs(to onOutput: @MainActor (Output) -> Void)
    /// 父層移除元素的當下呼叫；之後的輸出只由 `close()` 取走
    func detach()
    /// 取完還沒交出去的輸出再關閉；第二次呼叫沒有作用，回傳空清單
    func close() -> [Output]
    isolated deinit
}

/// 宿主元素的 reducer：只保存 handle，把輸出變成父層收得到的事件 (放在 `TCA/`)
@Reducer
struct SharedStoreElementFeature<ViewState: Equatable, Intent, Output> {
    @ObservableState struct State: Equatable, Identifiable { let handle: … }
    enum Action { case delegate(Output) }
    var body: some ReducerOf<Self> { EmptyReducer() }
}
```

- **唯一的更新入口 `refresh()`**：讀目前的 Kotlin 狀態 → 和上次對映的是同一個物件就停 → 對映 → 和目前的 `viewState` 相等就停 → 指派。`send` 返回前呼叫一次；狀態流的元素只當成通知，收到後也呼叫它。直接對映收到的元素會讓輸入中的文字倒退，因為元素送到主執行緒之前使用者可能又輸入。
- 宿主以強參考持有上次的 Kotlin 狀態，並標 `@ObservationIgnored`：Swift 還持有時，同一個 Kotlin 物件才會得到同一個 Swift 物件。不用 `==` 比較 Kotlin 狀態，它會逐列深比較。
- `Intent` 是 Kotlin 的意圖；`Output` 是 Swift 自己的值型別，由 `takeOutputs` 的閉包轉換，才能安全地放進 TCA 的 action。
- 容器 view `SharedStoreContainerView` 收 `handle` 與 `onOutput`：以 `.task(id: handle.id)` 呼叫 `observe`，輸出的通知到達或送出意圖之後都呼叫 `handle.deliverOutputs(to: onOutput)`。以 `.id(handle.id)` 綁定內容，換成另一個 Store 時畫面跟著重建。同一個 handle 有兩個 view 時觀察的是同一個宿主，輸出只會送出一次。`TCA/` 的 `SharedStoreElementView` 包住它，把每個輸出送成 `.delegate`。
- reducer 叫 `SharedStoreElementFeature`，不叫宿主，避免和 `@Observable` 的 `SharedStoreHost` 混淆。
- `isolated deinit` 在還沒關閉時關閉，並記一筆 notice。它不算錯誤：同一次更新內建立又移除的元素、測試與 Preview 釋放整個 TCA Store 都會走到這裡。

### Store 的壽命、三種宿主形狀與四種共存通道

**建立**：Store 的壽命等於導覽元素、常駐分頁或呈現項目。各 Feature 的根畫面旁放一個工廠，例如 `Features/Customers/Presentation/Root/CustomersStoreFactory.swift`，以 `MainActor.assumeIsolated` 呼叫 `SharedEnvironment.makeCustomersStore()` 並建立 handle。父層 reducer 以 `@Dependency` 取得工廠，當參數傳進 State 的方法；State 方法確定要放入新元素之後才呼叫。`RootFeature.State.init` 不建立任何 Store。

- 工廠本體與它的 `DependencyKey` 註冊分成兩個宣告，`12` 只刪註冊。
- 不放 `Data/`：那裡只放 Service 主檔與它的內部型別，而工廠回傳的是畫面用的宿主。
- 帶參數的 Store 由工廠的參數傳入。依賴 SwiftData 或遷移狀態的平台實作，全域只有寫回這一個以 attach 接上，其餘都由使用它的 Store 在工廠參數傳入 (例如 `12` 的啟動準備)，不加第二個 attach 入口。

**關閉**：

```swift
/// 某一刻 state 裡的一個共用 Store
struct SharedStoreEntry<Action>: Identifiable {
    let id: ObjectIdentifier
    /// 移除的當下呼叫，畫面從此不再取走輸出
    let detach: @MainActor () -> Void
    /// 取完輸出並關閉，回傳要補送給父層的事件
    let finish: @MainActor () -> [Action]
}

/// 依畫面順序的所有共用 Store，以識別值比較
struct SharedStoreList<Action>: Equatable {
    /// 這一刻有、`current` 已經沒有的項目
    func removed(comparedTo current: Self) -> [SharedStoreEntry<Action>]
}
```

- `RootFeature.State.sharedStores` 列出目前 state 裡所有的 handle。`RootFeature.body` 最外層、也是最後一個修飾是 `.onChange(of: \.sharedStores)`，比對同一次更新的前後；消失的由 `TCA/` 的函式包成一個 `Effect`，在 state 寫回後於 main actor 執行 `finish()`，再依序送出它回傳的事件。
- `TCA/` 的函式建立 `Effect` 時先同步呼叫每個項目的 `detach()`。移除元素與執行 `finish()` 之間隔一次排程，畫面的輸出訂閱剛好在中間醒來時，會取走輸出並送給已經移除的元素；TCA 會回報找不到元素，父層收不到。前一個輸出就移除了元素時，其餘輸出由 handle 保留到 `close()`。
- 補送的事件要是父層自己的 action (例如 `.more(.delegate(.customerSelected(name)))`)，不是已經移除的元素的 action，否則 TCA 會回報找不到元素。
- 每種宿主元素只有一個把輸出轉成父層 action 的函式 (例如 `MoreFeature.action(forCustomers:)`)，父層收到 `.delegate` 與 `finish()` 補送時都呼叫它。兩處各寫一次時，只在關閉途中出現的輸出會走到漏改的那一份。
- `Path.State`、`Destination.State` 的 `sharedStore` 以沒有 `default` 的 `switch` 列出每個 case，新增宿主 case 沒處理時編譯失敗。暫存在佇列、還沒呈現的 destination 也要列入。
- 關閉後 `send` 沒有作用、狀態停在最後的值，退場動畫中的畫面照常顯示。
- 未採用的做法 (宿主 reducer 啟動長效 effect、只靠 `isolated deinit`、每個移除的 action 手動關閉) 與理由見 `decisions.md`。

| 元素 | 建立 | 移除 | 開始使用 |
| --- | --- | --- | --- |
| 更多頁的工具 | `MoreFeature.State.open` | 換工具、清除選取、系統返回 | 客戶頁在本 change，其餘 `10`、`11` |
| 常駐分頁 | 關卡變成 `ready` | 關卡離開 `ready` | `10` |
| 訂單的 destination | `OrdersPresentationFeature.State.present`、佇列取出的合併確認 | dismiss、寫入結果、合併候選完成、直接換成另一個 | `10` (AI 摘要) |
| 開團詳情 | `CampaignFeature.State.showDetail` | 換另一個、清除選取、重新載入後不存在、刪除、系統返回 | `11` |
| 開團的 destination | `CampaignPresentationFeature.State.present` | dismiss、儲存後關閉、直接換成另一個 | `11` |
| 訂單詳情 | `OrdersDetailNavigationFeature.State.showDetail` | 換另一張、篩選或日期更新後不符、寫入結果、重新載入後不存在、系統返回 | `12` |

- **常駐 Store** (`10` 起)：state 是可空的元素，只在 `launch.gate == .ready` 時存在，由 `.onChange(of: \.launch.gate)` 建立或清除，順序在 `sharedStores` 的 `onChange` 之前。重複的 `ready` 不重建。初始就是 `ready` 的測試與 Preview 由 `.view(.task)` 補建立。`ready` 之前共用資料庫還沒開，查詢會失敗，也會和切換搶獨占鎖。
- **不變式**：關卡變成 `ready` 之後，同一次啟動不會離開它。開啟、移開與重建資料庫都只發生在 `ready` 之前，所以堆疊元素與 destination 不需要因為資料庫被換掉而重建。以測試守住：`ready` 之後送出每一種 `MigrationRequest`，關卡都不改變。

**三種宿主形狀**：堆疊 `path` 的元素、常駐分頁的子狀態、`@Presents` destination 的 case。本 change 以客戶頁使用第一種，三種各有一個以閉包替身建立、用真的 TCA `Store` 驗證「移除後關閉一次、輸出送達父層」的測試。

**四種共存通道**：

1. 子到父的輸出：宿主取走後送成元素的 `.delegate`，父層轉成自己的事件。
   - 開啟另一個畫面的輸出 (包括同一個 feature 的詳情與表單) 以 `:presentation` commonMain 的 `Destination` (sealed interface) 表示，包在 `Navigate(destination)`；其餘輸出 (已儲存、要父層代寫) 才是各 feature 自己的 case。本 change 只有 `OrdersOfCustomer(customerName)`，之後的 change 各自加 case；兩個平台與 `12` 的 Coordinator 解讀同一份詞彙。
   - Swift 端先對映成自己的值型別 `AppDestination` (`Shared/SharedStore/`)，再轉成父層既有的委派；TCA 的 action 不放 Kotlin 物件。
2. 父到子的請求：父層只能經宿主送出意圖，不改子層的狀態，也不替它送 action。做法是父層的 effect 在 main actor 呼叫 `handle.host.send(intent)`，每個請求恰好送一次。本 change 沒有這種請求，只定規則；實作與測試由第一個使用者 `11` 的開團清單完成。
   - 未採用「父層 state 放一個帶識別值的待處理請求，由容器 view 看到後轉送」：畫面不在畫面上時 view 不會更新，請求送不到常駐的 Store。
3. 資料同步：見「資料同步」一節。
4. 環境訊號：回到前景、跨日與校時、設定變更由平台能力介面直接送進 Kotlin Store，不經 TCA 轉送，`10` 建立第一批。

### 輸入文字、焦點與選取的分界

| 內容 | 持有者 | 說明 |
| --- | --- | --- |
| 自由文字 (名稱、備註、由 Store 篩選的搜尋文字) | Kotlin 狀態 | 逐字保存原文，每次改動送一個意圖 |
| 金額、比例、數量 | Kotlin 狀態 | 只存值，金額是正規化十進位字串 |
| 數字欄輸入中的原文 (「12.」、清空、還原) | 平台元件 | iOS 是 `BLNumberField` 的 `BLNumberFieldDraft`，依賴焦點與地區格式 |
| 目前聚焦的欄位 | Swift 宿主 | 壽命等於 `SharedStoreHandle`；`@FocusState` 只是鏡像 |
| 選取範圍、游標、組字中的文字 | 平台元件與系統 | 不進 `ViewState`，也不進宿主 |
| Compose 的焦點 | Compose focus API | 不進 Store |

- reducer 不在輸入當下改寫自由文字：讀回的文字和寫入的不同時，游標會跳、注音組字會中斷。去空白、長度與重複檢查留在送出時。數字欄可以夾限，元件以讀回的值記錄。
- 保留 `BLNumberFieldDraft` 的兩條規則：取得焦點時清空不算輸入 0；沒有輸入就離開時維持原值。
- 綁定一律用宿主的 `binding(_:send:)`。不可以用 view 收到的 `ViewState` 副本組綁定：元件寫入後立即讀回，讀到舊值會重排輸入中的文字。
- 焦點的更新在狀態之後：`refresh()` 先指派 `viewState`，再更新聚焦的欄位，新的欄位才已經存在。
- **本 change 只定案分界，不加焦點的型別**：客戶頁沒有輸入欄，合成畫面用 `@FocusState` 就足夠。宿主的 `focusedField`、由狀態推導焦點的 `resolvedFocus(from:current:)` 與給輸入畫面的 `SharedScreenInput` 由 `10` 的第一組 (報價) 加入，那是第一個需要它們的正式畫面；一次性的自動聚焦由 `12` 加入。
- 被刪除的 TCA 測試必須對到三種去向之一，寫進對照表：共用 Store 測試 (狀態、副作用與輸出)、對照 fixture 案例 (與 Swift 逐值比對的計算)、平台測試 (只限本節列為平台持有的行為，以及 `ViewState` 對映、格式化與導覽)。混合的測試拆成兩半。

### 合成 Store 與量測

客戶頁只有幾十列，也沒有連續輸入，不能代表 `12` 的訂單清單 (每次按鍵都重新篩選全部訂單)。`10` 的報價、匯率都是數字鍵盤，也驗不到注音。所以用一個只給 Debug 的合成 Store 同時驗證這兩件事。

- **位置**：Kotlin 在 `shared/bridge/src/iosDebugMain/kotlin/`，入口是 `makeSyntheticOrderListStore(environment, rowCount)`；Swift 的 `ViewState`、對映與畫面在 App target 的 `App/Testing/SyntheticOrderList/`，整個檔案包在 `#if DEBUG`。UI 測試以啟動參數 `-BLUITestSyntheticOrderList` 直接顯示這個畫面。不新增模組。
- **內容**：外觀類別與正式 feature 的形狀相同，底下是真的 `Store`。狀態有搜尋文字、一個自由文字欄、一個金額欄與分成日期區段的列；搜尋文字宣告在 `ViewState` 的第一個屬性，文字不同時相等比較立刻結束。列的欄位比照 `OrderRowView` 實際讀到的內容：編號、客戶名稱與縮寫、三行商品摘要、類別、狀態、實收、獲利。
- **清單狀態的寫法 (`12` 照用)**：列物件只在資料變更時建立一次，公式、金額字串與搜尋文字在副作用以 `compute` 算好；reducer 只篩選與分組既有的列物件。
- **資料**：2,000 列，第一筆在某一天的 0 點，之後每筆間隔 40,000 秒，共 926 個日期區段；客戶是 `customer 0` 到 `customer 119` 循環，每筆 3 個品項。另以 240 列 (111 個區段) 量一次作對照，只記錄。

**按鍵量測** (`BuyLedgerTests/Shared/SharedStore/Performance/SharedStoreHostPerformanceTests.swift`，不在預設的測試計畫與 CI)：真的 `List` 經 `UIHostingController` 放進 `UIWindow`，每 100 毫秒按鍵一次，依序輸入 `customer 1` 的 10 個字再逐字刪除，一輪 20 次、共 5 輪。第一輪是暖機，其餘 80 次計入統計。選定寫法之前，金額的三種換算寫法各量過一次。

| 項目 | 判斷方式 | 模擬器 iPhone 17 | 實機 iPhone 12 |
| --- | --- | --- | --- |
| 送出 (`host.send` 從呼叫到返回) 的 p95 | 門檻 | 不超過 8 毫秒 | 不超過 16 毫秒 |
| 對映次數 | 必須恰好 100 次 | 是 | 是 |
| 結果 | `customer 1` 符合 507 列，其餘輸入都是 2,000 列 | 是 | 是 |
| 按鍵後 100 毫秒內主執行緒的忙碌時間 | 只記錄 p95 與最大值 | 記錄 | 記錄 |

- 門檻只適用於最佳化的建置，參數沿用 `apps/ios/README.md` 的效能測試一節。16 毫秒是 60 Hz 的一格，模擬器取一半當餘裕。
- 忙碌時間不設門檻：模擬器的繪圖成本和實機不同，數字不能判斷合格與否，只用來找原因。

**門檻不過時**，依序處理，每一步在提交二內完成並重量：

1. 選定的「沿用 Swift 列」不過時，再加上「延後換算」(對映時只檢查格式，view 讀取時才換算)。
2. 仍不過時停下，以 `/spectra-ingest` 把不隨搜尋改變的列資料與隨搜尋改變的順序拆成兩段狀態，再換客戶頁。

**實機**：同一個測試、同樣參數。使用者已同意在 iPhone 12 安裝測試版，安裝前先確認測試建置不會動到裝置上的帳本；不擋本 change 的合併，但要在 `10` 的報價畫面換 Store 之前完成，之後的畫面都會照抄這個寫法。實機不過時照上面的順序處理。

**載入大量資料時打字**：5,000 列，每次按鍵的同時在背景重建全部列，共 10 次。記錄送出的 p95 與每次之後的記憶體 (`MemoryFootprintSampler`)。判斷方式：第 10 次之後的用量和第 2 次相差不到一次重建增加的量。持續增加代表對映的迴圈沒有讓出，跨界物件不會釋放；這時在對映的迴圈以 `autoreleasepool` 分批，並把規則寫進 `shared/CLAUDE.md`。

**同一個物件的假設**：以測試確認同一個 Kotlin 狀態經 `currentState()` 取得兩次時是同一個 Swift 物件，經狀態流收到的也是。不成立時只會多對映，對映次數的檢查會失敗。

**注音**：UI 測試在合成畫面的自由文字欄與搜尋欄以逐鍵注音輸入一段文字並選字，確認文字與游標位置正確；數字欄輸入「12.5」並清空，確認草稿的兩條規則。不通過時先以 `/spectra-ingest` 調整 Store 或宿主，不往下換客戶頁。

**客戶頁的量測**另做一次，驗證公式成本：500 筆訂單、80 位客戶，量測「資料到達 → 畫面更新」與 reducer 之外的公式時間，和 2.8.0 的同一操作比較，結果寫進 `shared/README.md`。超過 2.8.0 的兩倍時先讓同一次計算重用已算好的 `OrderSummary`；仍超過就以 `/spectra-ingest` 調整狀態切分。

`12` 做出訂單清單的 Store 後，以它跑同一個測試並刪除合成 Store。

### 測試接縫

- **故障注入**：`shared/bridge/src/iosDebugMain/kotlin/` 提供 `injectOrdersQueryFault(environment, fault)`，以替身取代 `OrdersQueryLoader`。`fault` 對應 `BLUITestLoadFailure` 的 `orders` (每次失敗)、`ordersFirstReadOnly` (第一次失敗)、`ordersDelayed` (延遲後失敗)。
- **Store 的錯誤**：同一個目錄提供 `injectStoreReducerFault(environment)`，讓這個環境的 `StoreRuntime` 回報一次 reducer 錯誤。沒有外觀類別能從 Swift 觸發 Store 的錯誤，兩個環境的回報互不影響要靠它才測得到。Release 產物的檢查同時確認這個入口不存在。
  - 不注入在 repository 或 `OrderLedger`：切換與比對的讀取探針也走那裡，注入後切換會先失敗，畫面變成阻擋而不是載入失敗。
  - `BLUITestHarness.prepareLedgerServicesIfNeeded()` 在任何 Store 建立之前呼叫它。還沒搬的畫面沿用 TCA 依賴的覆寫，兩者由同一個啟動參數決定。
  - 開團、主檔與寫入失敗由 `11`、`12` 加入，匯率由 `10`。
- **Release 檢查**：`embed-kotlin-shared.sh` 在 `DEBUG_BRIDGE` 為 `false` 時，確認產生的 Swift 模組沒有 `BuyLedgerSharedInteropProbe`，`BuyLedgerShared` 也沒有合成 Store 與故障注入的入口，有就讓建置失敗。不看 `CONFIGURATION`：它會被 `KOTLIN_FRAMEWORK_BUILD_TYPE` 改寫。
- **`-BLUITestMigration`**：`switched` (預設) 不變。`notSwitched` 改為「切換中止、顯示阻擋畫面」：使用檔案型的測試資料庫，把可用空間回報為 0，走正式的空間檢查，結果是 `switchAborted(.insufficientSpace)`。`DataMigrationStatusUITests` 裡使用它的測試改為驗證阻擋畫面。`disabled` 移除，使用它的兩個狀態頁測試刪除，因為 3.0.0 沒有「不匯入也能進入主內容」的情況。
- **宿主的單元測試**以閉包建立的 `SharedStoreSource` 替身執行；真的外觀類別只留整合測試：狀態對映、同一物件的假設、停止收集後送出並重新收集恰好收到一次、兩個 view 合計收到一次。
- **需要共用資料庫的 Swift 測試**以 `makeSharedEnvironment(configuration:bindings:requiresWriteBack:)` 各自建立環境。參數預設值不會匯出，現有的呼叫端都要補上；只有驗證寫回的測試傳 `true` 並自己接上掛勾。
- **Android**：`androidHostTest` 對查詢的熱來源、`WriteBackPolicy.NOT_USED` 的寫入器與 `StoreRuntime` 各有測試，確認 Android 的組裝不需要寫回掛勾也能寫入。

### 平台綁定的組裝與名稱排序的比對

- `initKoin(configuration:bindings:)` 與 `makeSharedEnvironment(…)` 都收 `IosPlatformBindings` (`:bridge` iosMain)。本 change 只有 `storeFaultReporter` 一個成員；它不依賴 SwiftData，可以在 `initKoin` 時傳入。寫回掛勾依賴 SwiftData 與狀態檔，所以不在裡面，由 `attachWriteBack(_:)` 接上。`10` 起加入平台能力，條件相同：成員不可以依賴 SwiftData 或遷移狀態，這種實作由使用它的 Store 在工廠參數傳入。
- `SharedEnvironment` 新增的成員：`ledgerWriter()`、`ledgerChangeFeed()`、`makeCustomersStore()`、`suspend waitForCommits()`。`:bridge` 的每個入口都有 `BuyLedgerTests/SharedBridge/` 的 Swift 測試。
- `NameCollator` 沿用 iosMain 的實作，不由 Swift 提供。
- 同分順序 (使用者決定 (2026-12-22)：同分以名稱排序)：`CustomersStoreParityTests` 以 `makeSharedEnvironment` 寫入 `customer-rows.json` 的訂單，讀出客戶列，順序與 fixture 相同。

### 3.0.0 build 沿用 `08` 的切換程序，未切換時擋住介面

- 理由：Kotlin Store 只讀共用資料庫，TCA 的 Service 也是。裝置還以 SwiftData 為主時，沒有可以顯示的正確資料。
- 切換的條件、比對範圍、先寫狀態檔再寫遷移紀錄、每次冷啟動重試一次、來源 checksum 沒變時不重建，都沿用 `08`。
- `LaunchDecision` 在 `buildPrimaryStore` 為共用資料庫時不再回傳 `.enter(.swiftData)`。七處改經同一個函式：共用資料庫的 build 回傳 `.block(.switchAborted(<原因>))` 或下表的既有阻擋；SwiftData 的 build 維持 `.enter(.swiftData)`，只剩測試用來模擬 2.7.0 的落地，保留到 `13`。
  - SwiftData 打不開的那一處不回傳 `switchAborted`，改回傳專用的 `LaunchDecision.requireLegacyStoreRecovery`；`LaunchPreparation.Outcome` 加對應的 case，由 `MigrationOperations.finishLaunch` 呼叫既有的 `requireLegacyStoreRecovery(_:)`。關卡必須是 `legacyStoreUnavailable`，復原檔案的畫面只在這個關卡出現。
- `LaunchBlockReason` 加 `switchAborted(MigrationAttentionReason)`。它的動作只有「重試」，畫面另有資料遷移狀態頁的入口，說明資料遷移還沒完成、資料仍在這台裝置、原因，以及可以裝回 2.8.0 繼續使用。沒有任何帳本畫面。
  - 每個原因的句子另外寫，不沿用狀態頁的句子：狀態頁現在的文字會要求完全關閉 App，或說明 App 仍使用原本的資料庫，在這裡都不成立。

| 現在的出口 | 3.0.0 的結果 | 使用者看得到的動作 |
| --- | --- | --- |
| 寫不出狀態檔，但確定以 SwiftData 為主 | `stateFileUnavailable` | 重試：重新讀檔再判斷；以這台裝置上的資料繼續：沿用 `08`，之後接著切換 |
| SwiftData 打不開 | `legacyStoreUnavailable` (不變) | 既有的復原畫面 |
| 開啟共用資料庫時連續三次中斷 | `switchAborted(.repeatedInterruptions)` | 重試：SwiftData 有訂單時不開啟舊檔就改名保留，再匯入並切換；SwiftData 沒有訂單或數不出來時改為開啟舊檔一次，由 `legacyStoreEmpty` 讓使用者選擇 |
| 移開沒有做完 | `switchAborted(.moveAsideUnfinished)` | 重試：再移開一次 |
| 打不開或版本較新，這次不能再自動移開 | `switchAborted(.tooManyMovedAsideCopies)`；已經移開過仍打不開時是 `switchAborted(.sharedDatabaseUnreadable)` | 重試：放行一次移開，再匯入並切換 |
| 切換中止，或匯入失敗、沒有完成的次數到上限 | `switchAborted(<中止的原因>)`；次數到上限時是 `.repeatedFailures` 或 `.repeatedInterruptions` | 重試：略過兩個次數上限一次、清掉上次嘗試的來源 checksum，再切換 |
| 切換前發現毀損而不能移開 | `switchAborted(.tooManyMovedAsideCopies)`；數不出 SwiftData 的訂單時是 `switchAborted(.legacyStoreUnavailable)` | 重試：放行一次移開或重新計算筆數 |
| 使用者在連續中斷後選擇以這台裝置上的資料繼續 (`LaunchPreparation` 直接進入的一處) | 同一次啟動內改名保留、匯入並切換，成功後進入主內容 | 已經做過選擇；失敗時顯示上面對應的原因與重試 |
| 使用者在其他阻擋畫面選擇以這台裝置上的資料繼續 (`continueWithLegacyStore`) | 改名保留、匯入並切換，成功後進入主內容 | 同上 |

- **重試**：只有使用者按下重試時，匯入失敗與沒有完成的次數上限、保留份數的上限才略過一次 (`LaunchFacts.isRetrying`)；冷啟動的自動重試仍受限。
  - **中斷次數做完才歸零**：`LaunchPreparation.run(isRetrying:)` 現在一開始就歸零，改為得到結果才歸零，途中又終止時下次仍受限。計次的條件現在是「沒有暫停」，改為「沒有暫停，或正在重試」，重試時開啟資料庫之前也會先計入一次。落地與切換開始時照舊歸零，因為它們另外計次。
  - **以共用資料庫為主，或沒有可用的狀態檔**：`nextForSharedPrimary` 與 `nextWithoutState` 在 `isRetrying` 時略過 `isLedgerSuspended` 一次，直接開啟共用資料庫。沒有這一條時，歸零改到最後會讓這兩種情況按重試永遠回到同一個畫面。
  - **資料不同而中止**：`SwitchProcedure` 在來源 checksum 和上次相同時不重建。使用者按重試時先以 `recordSwitchAttempt(sourceChecksum: nil)` 清掉它，這一次可以完整重建；自動重試不清，來源沒變時只會得到同樣的結果。
- **不讀舊檔的移開**：連續中斷代表開啟舊檔可能讓 App 終止，所以 `LedgerReset` 加一個不讀舊檔的移開方式 `moveAsideWithoutOpening(targetName)`：只改名並建立新的資料庫，記下既有的 `MIGRATION_META_LOST` 問題，不抄遷移紀錄。`LedgerPreparer` 在整個移開做完 (改名、建立新的資料庫、清除狀態檔的未完成移開) 之後才把中斷次數歸零。
  - 途中又終止時，下次啟動的次數仍在上限，所以舊的與新建的共用資料庫都不開啟，顯示同一個阻擋畫面。使用者再按重試時，狀態檔還記著未完成的移開，這時不看 SwiftData 的筆數，以同一個目標名稱、不讀舊檔的方式接著做完。
  - 未採用「下次啟動自動接著做」：這一步自己讓 App 終止時，每次啟動都會終止，使用者看不到任何畫面。次數還沒到上限的移開仍由下次啟動自動接著做，和 `08` 相同。
- **資料的處理原則**：移開一律保留原檔，超過份數上限時由使用者的重試多留一份；SwiftData 的內容不變；不新增任何會刪除或覆寫帳本的自動處理。
- **從阻擋畫面打開的狀態頁**：
  - 顯示和阻擋畫面相同的原因與讀得到的筆數。`finishLaunch` 收到 `switchAborted(reason)` 時把模式設為 `.needsAttention(reason)`；引擎在阻擋時也接受 `refreshReport`，它只讀出筆數與紀錄，不改變任何一邊的帳本；共用資料庫還沒開啟時會開啟它，並照樣計入次數。現在阻擋時拒絕這個要求，狀態頁會是空的。
  - 「重新檢查」改送帶著目前原因的 `resolveBlock(.retry, reason:)`，和阻擋畫面的「重試」是同一個流程，在同一次啟動內做完。重試開始後關卡變成 `preparing`，狀態頁隨阻擋畫面關閉，由準備畫面顯示進度。
  - 「立即比對」停用；引擎在阻擋期間收到比對要求時也不執行。
  - 啟用 App 鎖定時，開啟狀態頁之前先解鎖，沿用阻擋畫面現有的解鎖流程：狀態頁有筆數與問題紀錄。
- `LaunchPreparation.Entry` 的 `switchAbortReason` 移除，讀取它的 `MigrationOperations` 一起改；切換中止的原因改由阻擋畫面帶出。
- 這一節改變既有資料的處理，合併前要使用者確認，見 `decisions.md`。

### 試點：客戶清單的輸出、量測與收尾

**Kotlin** (`:presentation`)：

```kotlin
public data class CustomersState(val content: CustomersContent)

public sealed interface CustomersContent {
    public data object Loading : CustomersContent
    public data object Failed : CustomersContent
    public data class Loaded(val customers: List<CustomerItem>) : CustomersContent
}

/** totalSpent 是正規化字串，lastOrderEpochMillis 是毫秒 */
public data class CustomerItem(
    val name: String, val tier: CustomerTier,
    val orderCount: Int, val totalSpent: String, val lastOrderEpochMillis: Long,
)

public sealed interface CustomersIntent {
    public data object RetryRequested : CustomersIntent
    public data class CustomerTapped(val name: String) : CustomersIntent
}
internal data object Started : CustomersIntent
internal data class OrdersReceived(val orders: List<LedgerOrder>) : CustomersIntent
internal data class CustomersLoaded(val customers: List<CustomerItem>) : CustomersIntent
internal data object CustomersLoadFailed : CustomersIntent

public sealed interface CustomersOutput {
    public data class Navigate(val destination: Destination) : CustomersOutput
}

/** 開啟另一個畫面的目的地，兩個平台解讀同一份 */
public sealed interface Destination {
    public data class OrdersOfCustomer(val customerName: String) : Destination
}

/** 建立後立刻開始讀取 */
public fun makeCustomersStore(
    runtime: StoreRuntime, orders: LedgerQuerySource<List<LedgerOrder>>, nameCollator: NameCollator,
): Store<CustomersState, CustomersIntent, CustomersOutput>
```

- `Started` 訂閱訂單的查詢，由 `makeCustomersStore` 在建立後立刻送出，不等畫面出現，所以推入動畫開始時已經在讀取，Android 也不會漏掉這一步。訂閱與彙總是兩個副作用：訂閱只送出 `OrdersReceived`，再由它啟動彙總。`RetryRequested` 呼叫查詢的 `reload()` 並回到載入中；已經有內容時保留內容。
- 客戶列在副作用以 `compute` 呼叫 `CustomerRows` 與 `NameCollator` 算好。已經有內容時重新讀取失敗，保留內容並記錄；第一次就失敗才顯示失敗，沿用現在的文字 `orders.general.message.ordersLoadedTry`。
- **Swift**：`CustomersViewState` 沿用現在的 `ScreenState` 四種畫面；前三名與 `topCountLabel` 由客戶列推導，是畫面的呈現規則，留在 Swift。分級由 Kotlin 的 `CustomerTier` 轉回 Swift 型別，`CustomerTierTitleFormatStyle` 不變。
- `MoreFeature.Path` 的 `customers` case 改為 `SharedStoreElementFeature<CustomersViewState, …>`，收到前往 `ordersOfCustomer` 的輸出時送出既有的 `customerSelected` 委派，Root 的導覽與搜尋不變。
- 換 Store 的提交不改版面，snapshot 不更新參考圖即通過；套 LeoKit 的提交才更新並逐張審查。

**收尾清單** (每個被刪的測試先在對照表登記去向)：

- 刪除：`CustomersFeature`、`CustomerRow`、`CustomerRank` 與 `CustomersFeatureTests`、`CustomerRowTests`、`RootFeatureCustomersLoadStateTests`；`MoreFeature` 的 `orders`、`ordersLoadState` 投影、`ordersLoadRequested` 委派與 Root 的對應寫入。
- 只刪客戶頁的部分：`RootFeatureSharedOrdersTests`、`RootFeatureLoadRequestsTests`、`MoreFeatureRelaysTests`、`RootFeatureOrderFiltersTests`。
- 要跟著改：`ActionGroupingScanTests`、`ActionGroupingScenarios`、`ToolReadableWidthGuardTests`，以及 `Guards/ProjectionWriteBoundary/` 的 `ProjectionWriteBoundaryScanner` 與 `ProjectionWriteBoundaryRootProjectionsTests`。
- `RootNavigationLoadFailureUITests` 的「離開客戶頁，清單仍收到失敗結果」前提消失：客戶頁改為訂閱自己的查詢，不再觸發 Root 讀訂單。刪除並登記，同一規則仍由「離開分析頁」的測試確認。
- `ParityFixtureTests` 移除 `customer-rows` 的 Swift 對照，`customer-rows.json` 保留給 Kotlin 與 `CustomersStoreParityTests`。`shared/build-logic/` 的 `ParityFixtures` 加「案例數」欄位，只有已刪除 Swift 對照的主題需要填；`checkParityFixtures` 比對實際筆數，刪掉案例時建置失敗。
- `CustomersLoadStateUITests` 改經 Debug 的故障注入，情境不變。

**第二個試點**在 `10` 的第一組 (匯率與報價)：驗證正式畫面的輸入綁定、焦點型別與父子組合，通過後才做 `10` 的其餘各組。

### LeoKit 的引入

- `project.xcproj` 加遠端 SwiftPM 套件 `https://github.com/leoho0722/LeoKit.git`，以 exact 規則釘在實作當時最新的可用版本。規劃時查到 `0.3.0`；它改了圓角 token 的名稱，App 還沒有使用，現在就釘新版可以少改一次。加入時再查一次 tag 與變更內容，結果寫進紀錄；之後升級另開 PR。公開 repo，CI 不需要憑證。
- 客戶頁改用 LeoKit 的卡片、頭像、名次標記與空狀態元件和 tokens；客戶列自行排版，只用 tokens (`LKListRow` 的前導位置只收圖示，文字固定一行)。`BLRankBadgeFirstBackground` 只有客戶頁使用，改用後刪除；其他 `BL*` 元件仍有別的畫面使用，保留。
  - 前三名徽章的顏色集中在 `CustomerRankBadgeStyle`，改用 LeoKit tokens，或由 LeoKit 的元件取代後刪除。
  - `ContrastComplianceTests` 以它驗證徽章的對比，資源清單也列了 `BLRankBadgeFirstBackground`：從清單移除這一項，前三名徽章的對比改以套用後的底色與數字色驗證，不可以刪除這個測試。
- LeoKit 沒有對應元件的部分 (圖表、熱度圖) 留在 `Shared/DesignSystem`，改用 LeoKit tokens。輸入欄保留 `BLTextField` 與 `BLNumberField`，只換 tokens：LeoKit 的輸入欄沒有焦點、選取與鍵盤類型的參數。
- 套用時依 HIG 檢查間距、字級、觸控範圍與空狀態，結果寫進紀錄。

### 視覺數值掃描從試點開始

- 提交三加入 `VisualTokenScanTests` (`BuyLedgerTests/Guards/VisualTokenScan/`)：`Features/` 下的 SwiftUI 程式碼不得出現由分量建立的顏色、數字指定的系統字級、內距、間距與圓角。條件式裡的數字、`EdgeInsets` 與列的邊界也算；和元件尺寸相乘除的比例不算。
- 允許清單以檔案列出還沒套 LeoKit 的 feature，每個項目寫理由與移除它的 change。每個套 LeoKit 的提交把自己的檔案移除，`12` 結束時只剩註明理由的例外。
- 從試點就加入，`10` 至 `12` 每個套 LeoKit 的提交才有守門。

### Swift 端的放置

| 位置 | 內容 |
| --- | --- |
| `shared/core-model` commonMain | `callPlatform` |
| `shared/data` commonMain | `LedgerWriter`、`LegacyWriteBack`、`ExclusiveWork`、`WriteBackOperation`、`LedgerChanges`、`LedgerQuerySource`、`LedgerQuery`、`LedgerQueries`、`OrdersQueryLoader`、訂單寫入的結果型別 |
| `shared/data` iosMain | `LedgerChangeFeed`、`OrderSaveResult`、`OrderUpdateResult`、`OrderMergeResult` |
| `shared/presentation` (新模組，分層表已有它的位置) | commonMain：Store、`Destination`、客戶頁的狀態規則與 `makeCustomersStore`；iosMain：外觀類別、`makeStoreRuntime`；commonTest：`StoreTester`、`FakeLedgerQuerySource` |
| `shared/bridge` | commonMain：`dataModule` 的登記、每個 feature 從容器建立 Store 的 `internal` 函式；iosMain：`IosPlatformBindings`、`WriteBackPolicy.REQUIRED` 與 `StoreRuntime` 的登記、`SharedEnvironment` 的新成員；iosDebugMain：合成 Store 與故障注入 |
| `Core/SharedBridge/` | `LedgerChangeClient`、`LedgerRefreshGate`、`SharedEnvironmentKey`、`SharedPresentation` 命名空間別名 |
| `Core/Platform/` (新) | 不引用 Feature 型別的平台實作，本 change 只有 `SharedStoreFaultReporter` |
| `Core/Migration/Mirroring/` | 寫入協調者、掛勾、排他區段的工作、讀取探針的比較 |
| `Features/<Feature>/Data/` | `Shared…Adapter`、寫回 adapter、讀取探針用的 `…Mirror` |
| `Features/<Feature>/Presentation/Root/` | `ViewState`、對映與 Store 工廠 |
| `Shared/SharedStore/` | 宿主、handle、容器 view、`SharedStoreList`、`AppDestination` |
| `Shared/SharedStore/TCA/` | 元素 reducer、送成 `.delegate` 的 view、把移除的項目包成 `Effect` 的函式；`12` 整個刪除 |
| `App/Migration/` | 接上掛勾，組成三個寫回 adapter |
| `App/` | `LedgerBackgroundTime`：進背景時等 `Commit` 與遷移的閒置 |
| `App/Testing/` | 合成畫面、故障注入與 `-BLUITestMigration` 的處理 |

- `:presentation` 依賴 `:core-model`、`:domain`、`:data`；`:bridge` 依賴它。Swift 以 `import BuyLedgerSharedPresentation` 使用，型別經 `SharedPresentation` 別名。
- log 只有 `AppLogger.sharedStore` 一個新分類，宿主、handle 與錯誤回報共用。

### Kotlin 寫入器的觀察期與收尾順序

- Phase 3 觀察的是 Swift 的提交順序，換成 Kotlin 的提交佇列後要重新觀察。`09` 至 `12` 共用 `12` 的 build，所以這項觀察併入 `12` 的實機確認：期間改過訂單、開團 (含行事曆提醒) 與主檔各至少一筆，狀態頁的寫入次數隨之增加，最後一次修改之後的比對相同，而且每一次比對都沒有不符。沒有最短天數。
- **回退演練**：用 2.7.0 的 build 425 以後的 tag 演練一次「從這個 build 落地回 2.7.0 再升級」。build 424 沒有重新推斷主要來源的修正，不可以使用。開 PR 前做一次；之後 2.7.0 再出 build 時，合併前以新的 tag 重做。2.7.0 已凍結，讀不懂這個 build 寫出的狀態檔、序號檔或資料庫時只能改這個 build。
- **實際資料的檢查**：出 build 前以實際資料的副本在模擬器逐筆讀出，原樣當內容與基底存回，全部要成功，而且兩邊的 checksum 不變。只輸出成功與失敗的筆數，不輸出內容；副本不進 repo，檢查後刪除。有失敗時先找出比對規則的原因，不可以放寬成忽略該欄位。
- 收尾順序依 `kmp-migration-governance`「Each phase closes in a fixed order」的共用 build 規則：開 PR → 核對 Phase 4 進場條件與使用者確認 → 等 `10` 至 `12` 的 PR 也都只差「前一個 PR 已合併」→ 四個 PR 依序合併，版號 3.0.0 與 build 號由 `12` 的 PR 改 → 使用者做 Finder 本機備份 → 從 feature branch 出 `12` 的 build、標 tag → 使用者實機確認 → 四個 change 依序封存。
- 四個 PR 開始合併之前，feature branch 仍能出 2.8.0 的修正版；開始合併之後，2.8.0 的問題由 `12` 的 build 修正，或裝回 2.7.0。所以先確認 2.8.0 沒有問題才合併。

## Implementation Contract

- **寫入器** (commonTest，兩種 target)：依到達順序提交；掛勾的呼叫順序與次數；`commit` 丟出一般例外與取消例外後下一筆照常；呼叫端取消後仍寫入並收到結果；沒有寫入的結果只推進序號；接上之前寫入失敗而且資料庫不變；`attachWriteBack` 第二次回傳 `false`；`NOT_USED` 而且沒有接上掛勾時照常寫入，不寫序號；資料庫關閉後回報 `DatabaseUnavailable`；區段執行中寫入等待，`run()` 返回、丟出錯誤、呼叫端取消之後鎖都放開；變更序號在 `finishWrite` 之後才前進。
- **寫回**：對照表測試通過；「寫回與排他區段的驗證」每一項都有測試；`08` 的寫入協調者、寫回與對齊測試改接後全部通過，刪除的每一個在對照表寫明由哪個測試接手；照片檔不在與雜湊不符各有一個測試，確認 SwiftData 的照片不變、序號不前進、要求比對。
- **訂單寫入**：基底相同、不同、已刪除；日期差 1 毫秒視為相同而且存回後日期不變；商品編號大小寫往返；批次狀態更新遇到剛合併的訂單整批不寫入；看著已合併主動改狀態仍可寫入；目標為已合併時不寫入；合併的來源改變時不寫入，計算草稿後、確認之前改變的也一樣。TCA 測試涵蓋衝突後的三個步驟與通知文字，`zh-Hant` 與 `en` 都有字串；還有寫入沒有回應時按編輯，表單在回應之後才以新的內容開啟。
- **重新載入**：`LedgerRefreshGate` 的每一條規則各有測試；接線的測試涵蓋首次載入成功與失敗途中收到變更、合併途中重新載入、合併失敗只回復動到的訂單、寫入回應同時取消較舊的讀取、刪除與新增的回應晚於重新載入、重新載入後關閉已經不存在的詳情，以及手動改回進行中的開團不會因為重新載入而結單。
- **Store** (commonTest)：骨架表格的每一列；`send` 後同一輪 `close()` 仍寫入；處理到一半被關閉時已經排隊的意圖仍處理完並啟動寫入；`compute` 在計算用的派送器執行；關閉後的失敗交給回報入口；`waitForCommits()` 等到接著產生的 `Commit`；`StoreTester` 的四個故意失敗測試。
- **宿主與壽命**：以替身確認唯一更新入口、同一物件不重新對映、相等不指派、`send` 返回前已更新；三種宿主形狀移除後關閉一次、關閉前的輸出送達父層，而且和經 `.delegate` 送達的是同一個父層 action；兩個 view 合計收到一次；切分頁再切回是同一個 Store；`ready` 之後不離開 `ready`。
- **量測**：三種金額寫法與對照組的數字、選定的寫法、5,000 列與客戶頁的結果寫進 `shared/README.md`，標明裝置、建置參數與次數；模擬器門檻通過才換客戶頁。
- **3.0.0 出口**：出口表的每一列各有單元測試，確認共用資料庫的 build 不會回傳以 SwiftData 進入、重試略過上限一次而自動重試不略過、重試途中又終止時次數仍在、舊檔都還在；SwiftData 打不開時的關卡是 `legacyStoreUnavailable`；從阻擋畫面打開的狀態頁有相同的原因與報告；`notSwitched` 的 UI 測試確認阻擋畫面、狀態頁入口與沒有帳本畫面。
- **客戶頁**：`SnapshotCustomersTests` 在換 Store 的提交不更新參考圖即通過；Store 測試涵蓋載入中、失敗、空、有資料、重試與輸出；`CustomersStoreParityTests` 通過；`CustomersLoadStateUITests` 通過；UI automation 從「更多」進入客戶頁，順序與前三名和 2.8.0 相同，點客戶後切到訂單並套用搜尋。
- **LeoKit 與視覺掃描**：參考圖更新，Dynamic Type 最大字級與深色模式各一張；`VisualTokenScanTests` 通過而且允許清單不含客戶頁；CI 在乾淨環境解析套件成功。
- **守門**：`MigrationOwnershipScanTests` 的擁有者與 `.swiftData(` 清單和實際檔案相同；`checkSwiftInterface`、`checkKDoc`、`checkParityFixtures`、`CoreModuleVerifyTest` 通過；Release 建置的檢查以一次故意開啟 Debug 入口的建置確認會失敗。
- **UI 測試只跑受影響的類別**：客戶、資料遷移狀態、訂單的存檔、狀態更新、合併與照片、Root 導覽的啟動與載入失敗、啟動參數，以及合成畫面的注音輸入。

## Risks / Trade-offs

- [切換中止的使用者在 3.0.0 看不到任何帳本] → 重試會略過次數上限；阻擋畫面說明資料還在，並可以裝回 2.8.0 繼續使用。所有出口都不刪除、不覆寫帳本。
- [主檔的寫回不再逐筆比較完整目錄] → 每日比對與讀取探針涵蓋，最多晚一天發現；理由見 `decisions.md`。
- [存檔可能因為比對太嚴格而誤判衝突] → 基底與內容走同一條換算；日期與商品編號有往返測試；出 build 前以實際資料的副本逐筆檢查。
- [提交一有一段會被提交二刪除的過渡碼] → 只在 `MirroredPair` 與 `LedgerWriteCoordinator` 各一個函式，不發佈；提交二的審查確認已刪除。
- [TCA 與 Kotlin 兩份狀態並存] → 任何變更都重新載入三份帳本狀態，過期的結果以變更序號丟棄，過期的整筆存檔以基底擋下。
- [TCA 的每次寫入多一次讀取] → 1,000 筆約 76 毫秒，在背景執行；`12` 移除。
- [排他區段讓使用者的存檔等待] → 區段只讀共用資料庫，門檻 1 秒；SwiftData 的讀取與對齊在區段之外。
- [進入客戶頁時短暫顯示載入中] → 建立 Store 時就開始讀取；量到超過 100 毫秒時改為保留最後一份結果。
- [新增宿主時忘了列進 `sharedStores`，Store 會等到釋放才關閉] → `sharedStore` 的 `switch` 沒有 `default`，`isolated deinit` 保底，三種形狀都有關閉一次的測試。
- [Store 的形狀在後續 feature 發現不足] → `10` 的第一組是第二個試點；要擴充時先改 Store 再搬，不可以破壞已搬 feature 的測試。
- [Swift Export 仍是 Beta] → 狀態與輸出隔在 `SharedStoreSource` 與 `ViewState` 的對映；意圖由各 view 直接建立，介面改變時以編譯錯誤逐一修正。
- [LeoKit 的元件不足或有缺陷] → 在 LeoKit repo 修正後升 tag，不在 App 內複製元件。

## Migration Plan

- 收尾依「Kotlin 寫入器的觀察期與收尾順序」。合併的條件是 Phase 4 進場條件、CI 與獨立審查都成立，回退演練與實際資料的檢查已通過，使用者確認過 3.0.0 出口的處理，而且 `10` 至 `12` 的 PR 也都只差「前一個 PR 已合併」。
- 使用者在 `12` 的 build 實機確認客戶頁，並回報狀態頁的比對、不符與寫入次數。
- 回退：裝回 2.8.0 時同樣以共用資料庫為主，不需要落地；2.7.0 是切換之前唯一的回退版本，由它的落地程序補齊 SwiftData。程式碼的回退是 revert 本 change 的 PR。
