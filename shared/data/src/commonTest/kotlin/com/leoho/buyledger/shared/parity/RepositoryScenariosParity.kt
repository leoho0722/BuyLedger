@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.TemporaryLedger
import com.leoho.buyledger.shared.data.checksum.lines
import com.leoho.buyledger.shared.data.checksum.readDataset
import com.leoho.buyledger.shared.data.fileDriverFactory
import com.leoho.buyledger.shared.data.fileExists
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
    // spectra-scenario: shared-ledger-database / Saving an order whose identifier does not exist
    // spectra-scenario: shared-ledger-database / Renaming a fee item used by orders
    // spectra-scenario: shared-ledger-database / A read returns a different order
    // spectra-scenario: shared-ledger-database / Orders with the same date
    // spectra-scenario: shared-ledger-database / A Kotlin write rule diverges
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

    /** 照片目錄裡的檔案，包含還留在 `.staging/` 的暫存檔 */
    private fun photoFileNames(location: LedgerStorageLocation): Set<String> =
        listOf(location.photosDirectory, location.photoStagingDirectory)
            .flatMap { SystemFileSystem.list(Path(it)) }
            .filter { SystemFileSystem.metadataOrNull(it)?.isRegularFile == true }
            .map { it.name }
            .toSet()

    /**
     * @property dataset 開始時的資料集
     * @property operations 依序執行的操作
     */
    @Serializable
    class Input(
        val dataset: ParityDataset,
        val operations: List<@Serializable(RepositoryOperationSerializer::class) RepositoryOperation>,
    )

    /**
     * @property results 每個操作的結果
     * @property snapshot 最後的資料集的每一行
     */
    @Serializable
    class Expected(
        private val results: List<@Serializable(RepositoryResultSerializer::class) RepositoryResult>,
        private val snapshot: List<String>,
    )
}

/** 把對照檔的操作交給對應的 repository 函式 */
private class RepositoryScenarioRunner(handle: DatabaseHandle, private val location: LedgerStorageLocation) {

    private val orders = OrderRepository(handle)

    private val campaigns = CampaignRepository(handle)

    private val lookups = LookupRepository(handle, parityNameCollator())

    private var stagedPhotoCount = 0

    suspend fun run(operation: RepositoryOperation): RepositoryResult = when (operation) {
        RepositoryOperation.FetchOrders ->
            RepositoryResult.Orders(orders.fetchOrders().valueOrFail().map { it.datasetLine() })
        is RepositoryOperation.CreateOrder -> {
            val input = operation.order.toOrderInput()
            orders.createOrder(input).valueOrFail().toRepositoryResult().also { discardIfCollided(it, input) }
        }
        is RepositoryOperation.SaveOrder -> {
            orders.saveOrder(operation.order.toOrderInput()).valueOrFail()
            RepositoryResult.Completed
        }
        is RepositoryOperation.SaveOrders -> {
            orders.saveOrders(operation.orders.map { it.toOrderInput() }).valueOrFail()
            RepositoryResult.Completed
        }
        is RepositoryOperation.FetchOrderPhotos ->
            RepositoryResult.Photos(orders.fetchOrderPhotos(operation.id).valueOrFail().map { sha256(readFile(it.path)) })
        is RepositoryOperation.SaveOrderPersistingPhotos -> {
            orders.saveOrderPersistingPhotos(operation.order.toOrderInput()).valueOrFail()
            RepositoryResult.Completed
        }
        is RepositoryOperation.RemoveOrder -> {
            orders.removeOrder(operation.id).valueOrFail()
            RepositoryResult.Completed
        }
        is RepositoryOperation.MergeOrders -> {
            val input = operation.newOrder.toOrderInput()
            orders.mergeOrders(input, operation.consumedIds).valueOrFail().toRepositoryResult()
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

    /** 已保存的照片以雜湊沿用，其餘寫成暫存檔，和 App 編輯訂單時相同 */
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

    /** 編號衝突時暫存檔要還在原處，讓呼叫端換一個編號再試；確認後刪除 */
    private fun discardIfCollided(result: RepositoryResult, input: OrderInput) {
        if (result !is RepositoryResult.IdentifierCollision) return
        input.photos.filterIsInstance<PhotoInput.Staged>().forEach { SystemFileSystem.delete(Path(it.path)) }
    }

    private fun addition(name: String, flags: ParityPaymentMethodFlags) =
        LookupItemAddition(name, flags.toPaymentMethodFlags())
}
