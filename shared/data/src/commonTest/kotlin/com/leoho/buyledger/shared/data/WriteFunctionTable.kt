package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import kotlin.time.Instant

/**
 * 三個 repository 的每個寫入函式
 *
 * 新增寫入函式時在這裡加一列，Android 的測試會比對函式的名稱
 *
 * @property location 資料庫與照片的位置，暫存檔的路徑由它決定
 */
internal class WriteFunctionTable(private val location: LedgerStorageLocation) {

    /** 訂單的寫入函式 */
    val orders: List<WriteFunction<OrderRepository>> = run {
        val order = makeOrder("A1")
        val received = order.copy(
            status = OrderStatus.SHIPPING,
            paymentReceiptStatus = PaymentReceiptStatus.RECEIVED,
        )
        listOf(
            WriteFunction("createOrder") { it.createOrder(input("A1", "created")) },
            WriteFunction("saveOrder") { it.saveOrder(input("A1", "ignored"), order) },
            WriteFunction("saveOrderPersistingPhotos") {
                val storedHash = sha256("created".encodeToByteArray())
                it.saveOrderPersistingPhotos(input("A1", "replaced"), order, listOf(storedHash))
            },
            WriteFunction("updateStatus") {
                it.updateStatus(listOf(SeenOrder("A1", OrderStatus.CONFIRMED)), OrderStatus.SHIPPING)
            },
            WriteFunction("updateReceiptStatus") {
                it.updateReceiptStatus(SeenOrder("A1", OrderStatus.SHIPPING), PaymentReceiptStatus.RECEIVED)
            },
            WriteFunction("mergeOrders") { it.mergeOrders(input("A3", "merged"), listOf(received)) },
            WriteFunction("removeOrder") { it.removeOrder("A3") },
        )
    }

    /** 提醒時間 */
    private val reminderDate = Instant.fromEpochMilliseconds(1_700_000_000_000)

    /** [removedLink] 所屬的開團，執行 [campaigns] 之前先存好 */
    val linkedCampaign = makeCampaign("C2", name = "Linked")

    /** 要由 `removeReminderLink` 刪除的提醒，執行 [campaigns] 之前先存好 */
    val removedLink = CampaignReminderLink("C2", "other event", reminderDate)

    /** 要由 `renameItem` 改名的對帳狀態，執行 [lookups] 之前先存好 */
    val renamedStatus = "Old"

    /** 開團的寫入函式 */
    val campaigns: List<WriteFunction<CampaignRepository>> = run {
        val campaign = makeCampaign("C1", name = "Campaign")
        listOf(
            WriteFunction("saveCampaign") { it.saveCampaign(campaign, base = null) },
            WriteFunction("renameCampaign") { it.renameCampaign(campaign.copy(name = "Renamed"), base = campaign) },
            WriteFunction("saveReminderLink") {
                it.saveReminderLink(CampaignReminderLink("C1", "event", reminderDate))
            },
            WriteFunction("removeCampaign") { it.removeCampaign("C1") },
            WriteFunction("removeReminderLink") { it.removeReminderLink(removedLink.campaignId) },
        )
    }

    /** 主檔的寫入函式 */
    val lookups: List<WriteFunction<LookupRepository>> = makeItemWrites() + makeFeeAndSourceWrites()

    /**
     * 建立只有名稱的主檔與付款方式的各列
     *
     * @return 四個寫入函式
     */
    private fun makeItemWrites(): List<WriteFunction<LookupRepository>> = listOf(
        WriteFunction("addItem") {
            it.addItem(LookupKind.PAYMENT_METHOD, LookupItemAddition(" Cardless ", PaymentMethodFlags(true, false)))
        },
        WriteFunction("renameItem") {
            it.renameItem(LookupManagedKind.RECONCILIATION_STATUS, LookupItemRename(renamedStatus, "New"))
        },
        WriteFunction("applyPaymentMethodEdit") {
            val cardlessMethod = PaymentMethodInfo("Cardless", PaymentMethodFlags(true, false))
            it.applyPaymentMethodEdit(cardlessMethod, "Bank", PaymentMethodFlags(false, true))
        },
        WriteFunction("addAcceptedPaymentMethod") {
            it.addAcceptedPaymentMethod("Source", LookupItemAddition("Wallet", PaymentMethodFlags(true, false)))
        },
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
            WriteFunction("addFeeItem") { it.addFeeItem(feeItem) },
            WriteFunction("updateFeeItem") {
                it.updateFeeItem(feeItem, editedFeeItem, FeeItemCollisionPolicy.MERGE_USING_EDITED)
            },
            WriteFunction("updateOrderSource") {
                it.updateOrderSource(addedSource, source, OrderSourceCollisionPolicy.MERGE)
            },
            WriteFunction("removeFeeItem") { it.removeFeeItem("Edited fee") },
            WriteFunction("removeItem") { it.removeItem(LookupKind.ORDER_SOURCE, "Edited source") },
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
}

/**
 * 一個寫入函式
 *
 * @param R 函式所屬的 repository
 * @property name 函式名稱
 * @property call 呼叫這個函式一次，而且會真的寫入
 */
internal class WriteFunction<R>(val name: String, val call: suspend (R) -> PersistenceResult<*>)
