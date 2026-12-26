@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.data.TemporaryLedger
import com.leoho.buyledger.shared.data.checksum.lines
import com.leoho.buyledger.shared.data.checksum.readDataset
import com.leoho.buyledger.shared.data.fileDriverFactory
import com.leoho.buyledger.shared.data.fileExists
import com.leoho.buyledger.shared.data.makeCampaignRepository
import com.leoho.buyledger.shared.data.makeLookupRepository
import com.leoho.buyledger.shared.data.makeOrderRepository
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.data.readFile
import com.leoho.buyledger.shared.data.sha256
import com.leoho.buyledger.shared.data.valueOrFail
import com.leoho.buyledger.shared.data.writeFile
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupManagedKind
import kotlin.io.encoding.Base64
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.serialization.Serializable

/** 在真實的資料庫與照片目錄依序執行每個操作，比對每個結果與最後的資料集 */
internal object RepositoryScenariosParity :
    SuspendingParitySubject<RepositoryScenariosParity.Input, RepositoryScenariosParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    // spectra-scenario: shared-ledger-database / Creating an order with an existing identifier
    // spectra-scenario: shared-ledger-database / Saving an order with its photos
    // spectra-scenario: shared-ledger-database / Renaming a fee item used by orders
    // spectra-scenario: shared-ledger-database / A read returns a different order
    // spectra-scenario: shared-ledger-database / Orders with the same date
    // spectra-scenario: shared-ledger-database / A Kotlin write rule diverges
    /**
     * 建立暫存帳本，寫入開始時的資料集，依序執行情境的操作，結束後刪除
     *
     * @param input 情境的輸入，含開始時的資料集與依序執行的操作
     * @return 每個操作的結果與最後的資料集的每一行
     * @throws IllegalStateException 照片目錄的檔案和訂單的照片不同，或有操作讀取主檔失敗時
     */
    override suspend fun compute(input: Input): Expected {
        val ledger = TemporaryLedger()
        val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
        try {
            handle.create(ledger.location)
            input.dataset.photoContents.forEach { (sha256, content) ->
                writeFile("${ledger.location.photosDirectory}/$sha256", content)
            }
            handle.write(input.dataset::insertInto).valueOrFail()

            val runner = RepositoryScenarioRunner(handle, ledger.location)
            val results = input.operations.map { runner.run(it) }
            val dataset = handle.read { it.readDataset() }.valueOrFail()
            val storedPhotos = dataset.orders.flatMap { it.photos }.map { it.sha256 }.toSet()
            check(photoFileNames(ledger.location) == storedPhotos) { "照片目錄的檔案和訂單的照片不同" }
            return Expected(results, snapshot = dataset.lines().map { it.text })
        } finally {
            handle.close()
            ledger.delete()
        }
    }

    /**
     * 照片目錄裡的檔案，包含還留在 `.staging/` 的暫存檔
     *
     * @param location 資料庫與照片目錄的位置
     * @return 檔案的名稱，不含路徑
     */
    private fun photoFileNames(location: LedgerStorageLocation): Set<String> =
        listOf(location.photosDirectory, location.photoStagingDirectory)
            .flatMap { SystemFileSystem.list(Path(it)) }
            .filter { SystemFileSystem.metadataOrNull(it)?.isRegularFile == true }
            .map { it.name }
            .toSet()

    /**
     * 對照檔案例的輸入
     *
     * @property dataset 開始時的資料集
     * @property operations 依序執行的操作
     */
    @Serializable
    class Input(
        val dataset: ParityDataset,
        val operations: List<@Serializable(RepositoryOperationSerializer::class) RepositoryOperation>,
    )

    /**
     * 執行全部操作的結果在對照檔中的形式，和對照檔的預期結果比對
     *
     * @property results 每個操作的結果，依執行的順序
     * @property snapshot 最後的資料集的每一行，不含換行
     */
    @Serializable
    class Expected(
        private val results: List<@Serializable(RepositoryResultSerializer::class) RepositoryResult>,
        private val snapshot: List<String>,
    )
}

/**
 * 把對照檔的操作交給對應的 repository 函式
 *
 * @param handle 操作使用的共用資料庫連線
 * @property location 資料庫與照片目錄的位置，暫存的照片寫在它的暫存目錄
 */
private class RepositoryScenarioRunner(handle: DatabaseHandle, private val location: LedgerStorageLocation) {

    /** 訂單的讀寫 */
    private val orders = makeOrderRepository(handle)

    /** 開團與提醒的讀寫 */
    private val campaigns = makeCampaignRepository(handle)

    /** 主檔的讀寫，名稱排序使用 `parityNameCollator()` */
    private val lookups = makeLookupRepository(handle, parityNameCollator())

    /** 已暫存的照片數，用來組成不重複的暫存檔名 */
    private var stagedPhotoCount = 0

    /**
     * 執行一個操作，讀寫失敗時測試失敗
     *
     * @param operation 要執行的操作
     * @return 操作的結果，是 [RepositoryResult] 的其中一種
     * @throws IllegalStateException 主檔讀取有失敗時
     */
    suspend fun run(operation: RepositoryOperation): RepositoryResult = when (operation) {
        RepositoryOperation.FetchOrders ->
            RepositoryResult.Orders(orders.fetchOrders().valueOrFail().map { it.datasetLine() })
        is RepositoryOperation.CreateOrder -> {
            val input = operation.order.toOrderInput()
            orders.createOrder(input).valueOrFail().toRepositoryResult().also { discardIfCollided(it, input) }
        }
        is RepositoryOperation.SaveOrder -> {
            val input = operation.order.toOrderInput()
            check(orders.saveOrder(input, base = storedOrder(input.order.id)).valueOrFail() == OrderSaveOutcome.Saved)
            RepositoryResult.Completed
        }
        is RepositoryOperation.UpdateStatus -> {
            val seenOrders = operation.ids.map { SeenOrder(it, storedOrder(it).status) }
            orders.updateStatus(seenOrders, operation.status).valueOrFail().toRepositoryResult()
        }
        is RepositoryOperation.UpdateReceiptStatus -> {
            val seenOrder = SeenOrder(operation.id, storedOrder(operation.id).status)
            orders.updateReceiptStatus(seenOrder, operation.status).valueOrFail().toRepositoryResult()
        }
        is RepositoryOperation.FetchOrderPhotos ->
            RepositoryResult.Photos(orders.fetchOrderPhotos(operation.id).valueOrFail().map { sha256(readFile(it.path)) })
        is RepositoryOperation.SaveOrderPersistingPhotos -> {
            val input = operation.order.toOrderInput()
            val outcome = orders.saveOrderPersistingPhotos(input, base = storedOrder(input.order.id)).valueOrFail()
            check(outcome == OrderSaveOutcome.Saved)
            RepositoryResult.Completed
        }
        is RepositoryOperation.RemoveOrder -> {
            orders.removeOrder(operation.id).valueOrFail()
            RepositoryResult.Completed
        }
        is RepositoryOperation.MergeOrders -> {
            val input = operation.newOrder.toOrderInput()
            orders.mergeOrders(input, operation.consumedIds.map { storedOrder(it) }).valueOrFail().toRepositoryResult()
                .also { discardIfCollided(it, input) }
        }

        RepositoryOperation.FetchCampaigns ->
            RepositoryResult.Campaigns(campaigns.fetchCampaigns().valueOrFail().map { it.datasetLine() })
        is RepositoryOperation.SaveCampaign -> {
            campaigns.saveCampaign(operation.campaign.toCampaign()).valueOrFail()
            RepositoryResult.Completed
        }
        is RepositoryOperation.RemoveCampaign ->
            RepositoryResult.CampaignRemoved(
                listOfNotNull(campaigns.removeCampaign(operation.id, operation.name).valueOrFail()),
            )
        is RepositoryOperation.RenameCampaign -> {
            campaigns.renameCampaign(operation.campaign.toCampaign(), operation.previousName).valueOrFail()
            RepositoryResult.Completed
        }
        RepositoryOperation.FetchReminderLinks -> {
            val links = campaigns.fetchReminderLinks().valueOrFail().values
            RepositoryResult.ReminderLinks(
                links.sortedWith { a, b -> compareCodePoints(a.campaignId, b.campaignId) }.map { it.datasetLine() },
            )
        }
        is RepositoryOperation.SaveReminderLink -> {
            campaigns.saveReminderLink(operation.link.toCampaignReminderLink()).valueOrFail()
            RepositoryResult.Completed
        }
        is RepositoryOperation.RemoveReminderLink -> {
            campaigns.removeReminderLink(operation.campaignId).valueOrFail()
            RepositoryResult.Completed
        }

        RepositoryOperation.FetchCatalog -> {
            val result = lookups.fetchCatalog()
            check(result.failures.isEmpty()) { "主檔讀取失敗：${result.failures}" }
            result.catalog.toRepositoryResult()
        }
        is RepositoryOperation.AddItem ->
            lookups.addItem(operation.kind.lookupKind, addition(operation.name, operation.flags))
                .valueOrFail().toRepositoryResult()
        is RepositoryOperation.RemoveItem ->
            lookups.removeItem(operation.kind.lookupKind, operation.name).valueOrFail().toRepositoryResult()
        is RepositoryOperation.RenameItem -> {
            val kind = LookupManagedKind.entries.single { it.lookupKind == operation.kind.lookupKind }
            lookups.renameItem(kind, LookupItemRename(operation.oldName, operation.newName))
                .valueOrFail()?.toRepositoryResult() ?: RepositoryResult.Unchanged
        }
        is RepositoryOperation.CountOrders ->
            RepositoryResult.Count(lookups.countOrders(operation.paymentMethod).valueOrFail())
        is RepositoryOperation.ApplyPaymentMethodEdit -> {
            val flags: PaymentMethodFlags = operation.flags.toPaymentMethodFlags()
            lookups.applyPaymentMethodEdit(operation.originalName, operation.newName, flags)
                .valueOrFail()?.toRepositoryResult() ?: RepositoryResult.Unchanged
        }
        is RepositoryOperation.AddFeeItem ->
            lookups.addFeeItem(operation.feeItem.toFeeItemInfo()).valueOrFail().toRepositoryResult()
        is RepositoryOperation.RemoveFeeItem ->
            lookups.removeFeeItem(operation.name).valueOrFail().toRepositoryResult()
        is RepositoryOperation.UpdateFeeItem ->
            lookups.updateFeeItem(
                operation.originalName,
                operation.edited.toFeeItemInfo(),
                operation.onCollision.policy,
            ).valueOrFail().toRepositoryResult()
        is RepositoryOperation.UpdateOrderSource ->
            lookups.updateOrderSource(
                operation.originalName,
                operation.edited.toOrderSourceInfo(),
                operation.onCollision.policy,
            ).valueOrFail().toRepositoryResult()
        is RepositoryOperation.AddAcceptedPaymentMethod ->
            lookups.addAcceptedPaymentMethod(operation.orderSourceName, addition(operation.name, operation.flags))
                .valueOrFail().toRepositoryResult()
    }

    /**
     * 目前保存的訂單，當作寫入的基底
     *
     * @param id 訂單編號，沒有這筆訂單時測試失敗
     * @return 不含照片的訂單
     */
    private suspend fun storedOrder(id: String): LedgerOrder =
        orders.fetchOrders().valueOrFail().single { it.id == id }

    /**
     * 已保存的照片以雜湊沿用，其餘寫成暫存檔，和 App 編輯訂單時相同
     *
     * @return 要寫入的訂單與照片
     */
    private fun ParityOrder.toOrderInput(): OrderInput {
        val order = toLedgerOrder()
        // `toLedgerOrder` 把照片的 Base64 放在雜湊的位置
        val photos = order.photos.map { photo ->
            val content = Base64.decode(photo.sha256)
            val hash = sha256(content)
            if (fileExists("${location.photosDirectory}/$hash")) {
                PhotoInput.Stored(hash)
            } else {
                stagedPhotoCount += 1
                val path = "${location.photoStagingDirectory}/photo-$stagedPhotoCount"
                writeFile(path, content)
                PhotoInput.Staged(path)
            }
        }
        return OrderInput(order.copy(photos = emptyList()), photos)
    }

    /**
     * 編號衝突時暫存檔要還在原處，讓呼叫端換一個編號再試；確認後刪除
     *
     * @param result 寫入的結果
     * @param input 寫入時使用的訂單與照片
     */
    private fun discardIfCollided(result: RepositoryResult, input: OrderInput) {
        if (result !is RepositoryResult.IdentifierCollision) return
        input.photos.filterIsInstance<PhotoInput.Staged>().forEach { SystemFileSystem.delete(Path(it.path)) }
    }

    /**
     * 把名稱與分類組成新增主檔項目的內容
     *
     * @param name 輸入的名稱，可能含頭尾空白
     * @param flags 新付款方式的分類；其他種類的主檔不使用
     * @return 傳給主檔的 [LookupItemAddition]
     */
    private fun addition(name: String, flags: ParityPaymentMethodFlags) =
        LookupItemAddition(name, flags.toPaymentMethodFlags())
}
