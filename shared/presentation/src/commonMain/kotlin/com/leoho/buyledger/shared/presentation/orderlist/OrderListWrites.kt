package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.faultCode

/**
 * 只改訂單狀態的寫入
 *
 * 訂單已經在別處合併時全部不寫入；要改的訂單全部不存在時也視為沒有寫入。兩種情況都回報已經不存在的訂單
 *
 * @param edits 訂單的寫入
 * @param orders 要改的訂單與畫面看到的狀態
 * @param status 新的狀態
 * @param releasedIds 寫入結束時可以再次改狀態的訂單編號
 * @param key 寫入的鍵
 * @param failureNotice 資料庫寫入失敗時要告知的事
 * @return 寫入的副作用
 */
internal fun updateOrderStatus(
    edits: OrderEdits,
    orders: List<SeenOrder>,
    status: OrderStatus,
    releasedIds: List<String>,
    key: OrderListEffectKey,
    failureNotice: OrderListNotice,
): Effect<OrderListIntent> {
    val ids = orders.map { it.orderId }
    fun failed(
        notice: OrderListNotice,
        code: String,
        removedIds: List<String> = emptyList(),
    ): CommitResult<OrderListIntent> =
        CommitResult.Failed(StatusWriteFinished(releasedIds, notice, removedIds), code)
    return Effect.Commit<OrderListIntent>(
        key = key,
        failureIntent = StatusWriteFinished(releasedIds, failureNotice, emptyList()),
    ) {
        when (val result = edits.updateStatus(orders, status)) {
            is PersistenceResult.Failure -> failed(failureNotice, result.failure.faultCode)
            is PersistenceResult.Success -> when (val outcome = result.value) {
                is OrderUpdateOutcome.Conflict -> {
                    val remaining = outcome.current.mapTo(mutableSetOf()) { it.id }
                    val removedIds = ids.filter { it !in remaining }
                    failed(OrderListNotice.CHANGED_ELSEWHERE, "OrderStatusConflict", removedIds)
                }
                is OrderUpdateOutcome.Updated -> if (outcome.orders.isEmpty()) {
                    failed(OrderListNotice.NO_LONGER_EXISTS, "OrderNoLongerExists", ids)
                } else {
                    val updated = outcome.orders.mapTo(mutableSetOf()) { it.id }
                    CommitResult.Completed(StatusWriteFinished(releasedIds, null, ids.filter { it !in updated }))
                }
            }
        }
    }
}

/**
 * 刪除一筆訂單的寫入
 *
 * @param edits 訂單的寫入
 * @param orderId 訂單編號
 * @return 寫入的副作用
 */
internal fun deleteOrder(edits: OrderEdits, orderId: String): Effect<OrderListIntent> =
    Effect.Commit<OrderListIntent>(
        key = OrderListEffectKey.DELETE_WRITE,
        failureIntent = OrderDeleteFailed(orderId),
    ) {
        when (val result = edits.removeOrder(orderId)) {
            is PersistenceResult.Success -> CommitResult.Completed(OrderDeleted(orderId))
            is PersistenceResult.Failure ->
                CommitResult.Failed(OrderDeleteFailed(orderId), result.failure.faultCode)
        }
    }
