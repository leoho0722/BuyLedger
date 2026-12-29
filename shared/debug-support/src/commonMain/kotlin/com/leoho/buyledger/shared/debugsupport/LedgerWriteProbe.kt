package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import kotlin.time.Instant

/**
 * 透過傳入的操作執行一次 [target] 代表的寫入，供測試確認操作已經包上故障替身
 *
 * 只在空的帳本使用。新增訂單沒有不改資料的寫法，沒有注入故障時會新增一筆訂單；
 * 其他目標找不到寫入的對象，沒有注入故障時不改任何資料
 *
 * @param orderEdits 要檢查的訂單操作
 * @param campaignEdits 要檢查的開團操作
 * @param lookupEdits 要檢查的主檔操作
 * @param target 要執行的寫入
 * @return 這次寫入是否失敗
 */
public suspend fun runLedgerWriteProbe(
    orderEdits: OrderEdits,
    campaignEdits: CampaignEdits,
    lookupEdits: LookupEdits,
    target: LedgerWriteTarget,
): Boolean {
    // 名稱與編號都是空字串
    val addition = LookupItemAddition(name = "", flags = PaymentMethodFlags(isCardless = false, isBankTransfer = false))
    // 訂單的寫入需要一筆完整的訂單，借用種子的第一筆並換成不會存在的編號
    val template = makeLedgerSeed(SeedProfile.MINIMAL_ORDERS, Instant.fromEpochMilliseconds(0)).orders.first()
    val order = template.copy(id = "PROBE-ORDER")
    val result: PersistenceResult<Any?> = when (target) {
        LedgerWriteTarget.CATEGORY_ADDITION -> lookupEdits.addItem(LookupKind.CATEGORY, addition)

        LedgerWriteTarget.CATEGORY_REMOVAL -> lookupEdits.removeItem(LookupKind.CATEGORY, "")

        LedgerWriteTarget.OTHER_LOOKUP -> lookupEdits.removeFeeItem("")

        LedgerWriteTarget.CAMPAIGN -> campaignEdits.removeCampaign("")

        LedgerWriteTarget.ORDER_REMOVAL -> orderEdits.removeOrder("")

        LedgerWriteTarget.ORDER_CREATION -> orderEdits.createOrder(OrderInput(order, emptyList()))

        LedgerWriteTarget.ORDER_SAVE -> orderEdits.saveOrder(OrderInput(order, emptyList()), order)

        LedgerWriteTarget.ORDER_STATUS_UPDATE -> orderEdits.updateStatus(emptyList(), order.status)

        LedgerWriteTarget.ORDER_RECEIPT_STATUS_UPDATE ->
            orderEdits.updateReceiptStatus(SeenOrder(order.id, order.status), PaymentReceiptStatus.RECEIVED)

        // 來源不存在時整批不寫入
        LedgerWriteTarget.ORDER_MERGE ->
            orderEdits.mergeOrders(OrderInput(order.copy(id = "PROBE-MERGED"), emptyList()), listOf(order))
    }
    return result is PersistenceResult.Failure
}
