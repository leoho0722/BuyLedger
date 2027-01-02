package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.faultCode

/**
 * 只改一筆訂單收款狀態的寫入
 *
 * 訂單已經在別處合併或刪除時不寫入，並告知這次沒有變更
 *
 * @param edits 訂單的寫入
 * @param order 要改的訂單與畫面看到的狀態
 * @param status 新的收款狀態
 * @return 寫入的副作用
 */
internal fun updateReceiptStatus(
    edits: OrderEdits,
    order: SeenOrder,
    status: PaymentReceiptStatus,
): Effect<CampaignDetailIntent> {
    fun failed(notice: CampaignNotice, code: String): CommitResult<CampaignDetailIntent> =
        CommitResult.Failed(DetailReceiptFinished(order.orderId, notice), code)
    return Effect.Commit<CampaignDetailIntent>(
        key = CampaignDetailEffectKey.CHANGE_RECEIPT,
        failureIntent = DetailReceiptFinished(order.orderId, CampaignNotice.RECEIPT_CHANGE_FAILED),
    ) {
        when (val result = edits.updateReceiptStatus(order, status)) {
            is PersistenceResult.Failure ->
                failed(CampaignNotice.RECEIPT_CHANGE_FAILED, result.failure.faultCode)

            is PersistenceResult.Success -> when (val outcome = result.value) {
                is OrderUpdateOutcome.Conflict ->
                    failed(CampaignNotice.RECEIPT_ORDER_CHANGED_ELSEWHERE, "OrderStatusConflict")

                is OrderUpdateOutcome.Updated -> if (outcome.orders.isEmpty()) {
                    failed(CampaignNotice.RECEIPT_ORDER_CHANGED_ELSEWHERE, "OrderNoLongerExists")
                } else {
                    CommitResult.Completed(DetailReceiptFinished(order.orderId, notice = null))
                }
            }
        }
    }
}
