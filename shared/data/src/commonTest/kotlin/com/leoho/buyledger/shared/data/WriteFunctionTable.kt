package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.photo.PhotoFile
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import kotlin.time.Instant

/**
 * 三個 repository 的每個寫入函式，以及它應該交給寫回掛勾的操作
 *
 * 新增寫入函式時在這裡加一列，Android 的測試會比對函式的名稱
 *
 * @property location 資料庫與照片的位置，暫存檔與照片檔的路徑由它決定
 */
internal class WriteFunctionTable(private val location: LedgerStorageLocation) {

    /** 訂單的寫入函式 */
    val orders: List<WriteFunction<OrderRepository>> = run {
        val order = makeOrder("A1")
        val shipped = order.copy(status = OrderStatus.SHIPPING)
        val received = shipped.copy(paymentReceiptStatus = PaymentReceiptStatus.RECEIVED)
        listOf(
            WriteFunction(
                name = "createOrder",
                operation = OrderWriteBackOperation.Create(order.toRawOrder(), listOf(file("created"))),
            ) { it.createOrder(input("A1", "created")) },
            WriteFunction("saveOrder", saveOrders("saveOrder", order)) { it.saveOrder(input("A1", "ignored"), order) },
            WriteFunction(
                name = "saveOrderPersistingPhotos",
                operation = OrderWriteBackOperation.SavePersistingPhotos(order.toRawOrder(), listOf(file("replaced"))),
            ) { it.saveOrderPersistingPhotos(input("A1", "replaced"), order, listOf(file("created").sha256)) },
            WriteFunction("updateStatus", saveOrders("updateStatus", shipped)) {
                it.updateStatus(listOf(SeenOrder("A1", OrderStatus.CONFIRMED)), OrderStatus.SHIPPING)
            },
            WriteFunction("updateReceiptStatus", saveOrders("updateReceiptStatus", received)) {
                it.updateReceiptStatus(SeenOrder("A1", OrderStatus.SHIPPING), PaymentReceiptStatus.RECEIVED)
            },
            WriteFunction(
                name = "mergeOrders",
                operation = OrderWriteBackOperation.Merge(
                    order = makeOrder("A3").toRawOrder(),
                    photos = listOf(file("merged")),
                    consumedIds = listOf("A1"),
                ),
            ) { it.mergeOrders(input("A3", "merged"), listOf(received)) },
            WriteFunction("removeOrder", OrderWriteBackOperation.Remove("A3")) { it.removeOrder("A3") },
        )
    }

    /** 提醒時間 */
    private val reminderDate = Instant.fromEpochMilliseconds(1_700_000_000_000)

    /** 要由 `removeReminderLink` 刪除的提醒，執行 [campaigns] 之前先存好 */
    val removedLink = CampaignReminderLink("C2", "other event", reminderDate)

    /** 要由 `renameItem` 改名的對帳狀態，執行 [lookups] 之前先存好 */
    val renamedStatus = "Old"

    /** 開團的寫入函式 */
    val campaigns: List<WriteFunction<CampaignRepository>> = run {
        val campaign = makeCampaign("C1", name = "Campaign")
        val renamed = campaign.copy(name = "Renamed")
        val link = CampaignReminderLink("C1", "event", reminderDate)
        listOf(
            WriteFunction("saveCampaign", CampaignWriteBackOperation.Save(campaign.toRawCampaign())) {
                it.saveCampaign(campaign, base = null)
            },
            WriteFunction(
                "renameCampaign",
                CampaignWriteBackOperation.Rename(renamed.toRawCampaign(), previousName = "Campaign"),
            ) { it.renameCampaign(renamed, base = campaign) },
            WriteFunction(
                "saveReminderLink",
                CampaignWriteBackOperation.SaveReminderLink(link.toRawReminderLink()),
            ) { it.saveReminderLink(link) },
            WriteFunction("removeCampaign", CampaignWriteBackOperation.Remove("C1", "Renamed", "event")) {
                it.removeCampaign("C1")
            },
            WriteFunction(
                "removeReminderLink",
                CampaignWriteBackOperation.RemoveReminderLink(removedLink.campaignId),
            ) { it.removeReminderLink(removedLink.campaignId) },
        )
    }

    /** 主檔的寫入函式 */
    val lookups: List<WriteFunction<LookupRepository>> = makeItemWrites() + makeFeeAndSourceWrites()

    /**
     * 建立以整筆內容取代訂單的寫回操作
     *
     * @param name 寫入函式的名稱
     * @param order 提交後的訂單
     * @return 只有這一筆訂單的操作
     */
    private fun saveOrders(name: String, order: LedgerOrder) =
        OrderWriteBackOperation.SaveOrders(name, listOf(order.toRawOrder()))

    /**
     * 建立只有名稱的主檔與付款方式的各列
     *
     * @return 四個寫入函式，每個參數的值都不同
     */
    private fun makeItemWrites(): List<WriteFunction<LookupRepository>> = listOf(
        WriteFunction(
            "addItem",
            LookupWriteBackOperation.AddItem(
                kind = LedgerLookupKind.PAYMENT_METHOD,
                itemName = " Card ",
                isCardless = true,
                isBankTransfer = false,
            ),
        ) { it.addItem(LookupKind.PAYMENT_METHOD, LookupItemAddition(" Card ", PaymentMethodFlags(true, false))) },
        WriteFunction(
            "renameItem",
            LookupWriteBackOperation.RenameItem(LedgerManagedLookupKind.RECONCILIATION_STATUS, "Old", "New"),
        ) { it.renameItem(LookupManagedKind.RECONCILIATION_STATUS, LookupItemRename(renamedStatus, "New")) },
        WriteFunction(
            "applyPaymentMethodEdit",
            LookupWriteBackOperation.ApplyPaymentMethodEdit(
                originalName = "Card",
                newName = "Bank",
                isCardless = false,
                isBankTransfer = true,
            ),
        ) {
            val card = PaymentMethodInfo("Card", PaymentMethodFlags(true, false))
            it.applyPaymentMethodEdit(card, "Bank", PaymentMethodFlags(false, true))
        },
        WriteFunction(
            "addAcceptedPaymentMethod",
            LookupWriteBackOperation.AddAcceptedPaymentMethod(
                orderSourceName = "Source",
                paymentMethodName = "Wallet",
                isCardless = true,
                isBankTransfer = false,
            ),
        ) { it.addAcceptedPaymentMethod("Source", LookupItemAddition("Wallet", PaymentMethodFlags(true, false))) },
    )

    /**
     * 建立費用項目與訂單來源的各列
     *
     * @return 五個寫入函式
     */
    private fun makeFeeAndSourceWrites(): List<WriteFunction<LookupRepository>> {
        val feeItem = makeFeeItem("Fee")
        val editedFeeItem = makeFeeItem("Edited fee")
        val addedSource = OrderSourceInfo(
            name = "Source",
            fees = emptyList(),
            acceptedPaymentMethods = listOf(AcceptedPaymentMethod("Wallet", emptyList())),
        )
        val source = OrderSourceInfo(
            name = "Edited source",
            fees = emptyList(),
            acceptedPaymentMethods = listOf(
                AcceptedPaymentMethod("Wallet", listOf(FeeItemValue("Edited fee", BigDecimal.ONE))),
            ),
        )
        return listOf(
            WriteFunction("addFeeItem", LookupWriteBackOperation.AddFeeItem(feeItem.toRawFeeItem())) {
                it.addFeeItem(feeItem)
            },
            WriteFunction(
                "updateFeeItem",
                LookupWriteBackOperation.UpdateFeeItem(
                    originalName = "Fee",
                    edited = editedFeeItem.toRawFeeItem(),
                    onCollision = LedgerFeeItemCollision.MERGE_USING_EDITED,
                ),
            ) { it.updateFeeItem(feeItem, editedFeeItem, FeeItemCollisionPolicy.MERGE_USING_EDITED) },
            WriteFunction(
                "updateOrderSource",
                LookupWriteBackOperation.UpdateOrderSource(
                    originalName = "Source",
                    edited = source.toRawOrderSource(),
                    onCollision = LedgerOrderSourceCollision.MERGE,
                ),
            ) { it.updateOrderSource(addedSource, source, OrderSourceCollisionPolicy.MERGE) },
            WriteFunction("removeFeeItem", LookupWriteBackOperation.RemoveFeeItem("Edited fee")) {
                it.removeFeeItem("Edited fee")
            },
            WriteFunction(
                "removeItem",
                LookupWriteBackOperation.RemoveItem(LedgerLookupKind.ORDER_SOURCE, "Edited source"),
            ) { it.removeItem(LookupKind.ORDER_SOURCE, "Edited source") },
        )
    }

    /**
     * 建立帶一張新照片的訂單，並寫好照片的暫存檔
     *
     * @param id 訂單編號
     * @param photo 照片的內容
     * @return 要寫入的訂單
     */
    private fun input(id: String, photo: String): OrderInput {
        val path = "${location.photoStagingDirectory}/$photo"
        writeFile(path, photo.encodeToByteArray())
        return OrderInput(makeOrder(id), listOf(PhotoInput.Staged(path)))
    }

    /**
     * 照片存好之後的檔案
     *
     * @param photo 照片的內容
     * @return 照片的雜湊、大小與路徑
     */
    private fun file(photo: String): PhotoFile {
        val bytes = photo.encodeToByteArray()
        val hash = sha256(bytes)
        return PhotoFile(hash, bytes.size.toLong(), "${location.photosDirectory}/$hash")
    }
}

/**
 * 一個寫入函式
 *
 * @param R 函式所屬的 repository
 * @property name 函式名稱
 * @property operation 應該交給寫回掛勾的操作
 * @property call 呼叫這個函式一次，而且會真的寫入
 */
internal class WriteFunction<R>(
    val name: String,
    val operation: WriteBackOperation,
    val call: suspend (R) -> PersistenceResult<*>,
)
