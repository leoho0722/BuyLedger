package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.faultCode

/** 訂單詳情副作用的鍵 */
internal enum class OrderDetailEffectKey : EffectKey {

    /** 訂閱訂單的查詢，直到 Store 關閉 */
    OBSERVE_ORDERS,

    /** 整理顯示內容；新的訂單到達時取消上一次 */
    BUILD_DETAIL,

    /** 要求查詢重新讀取 */
    RELOAD_ORDERS,

    /** 讀到的清單沒有這筆訂單時，再讀一次確認 */
    CONFIRM_MISSING,

    /** 寫入新的狀態 */
    UPDATE_STATUS,

    /** 刪除訂單 */
    DELETE_ORDER,
}

/** 狀態變更時訂單已經不在的失敗代碼 */
private const val MISSING_CODE = "OrderDetailOrderMissing"

/** 狀態變更時訂單已經在別處改過的失敗代碼 */
private const val CONFLICT_CODE = "OrderDetailStatusConflict"

/**
 * 訂單詳情的副作用
 *
 * @property orderId 詳情顯示的訂單編號
 * @property orderEdits 讀取與寫入訂單
 * @property nameCollator 費用項目名稱的排序規則
 */
internal class OrderDetailEffects(
    private val orderId: String,
    private val orderEdits: OrderEdits,
    private val nameCollator: NameCollator,
) {

    /**
     * 整理顯示內容
     *
     * @param order 讀到的訂單
     * @return 整理的副作用
     */
    fun buildDetail(order: LedgerOrder): Effect<OrderDetailIntent> = Effect.Run<OrderDetailIntent>(
        key = OrderDetailEffectKey.BUILD_DETAIL,
        cancelInFlight = true,
        failureIntent = OrdersLoadFailed,
    ) {
        emit(DetailBuilt(compute { order.toDetailData(nameCollator) }))
    }

    /**
     * 以排在寫入之後的讀取確認訂單真的不在
     *
     * 訂閱收到的清單可能比剛完成的寫入舊，剛新增的訂單會暫時不在裡面；讀取失敗不算不在，還沒有內容時顯示讀取失敗
     *
     * @return 確認的副作用
     */
    fun confirmMissing(): Effect<OrderDetailIntent> = Effect.Run<OrderDetailIntent>(
        key = OrderDetailEffectKey.CONFIRM_MISSING,
        cancelInFlight = true,
        failureIntent = OrdersLoadFailed,
    ) {
        val result = orderEdits.fetchCurrentOrder(orderId)
        if (result is PersistenceResult.Failure) {
            reportLoadFailure(result.failure.faultCode)
            emit(OrdersLoadFailed)
        }
        if (result == PersistenceResult.Success(null)) emit(OrderMissingConfirmed)
    }

    /**
     * 寫入新的狀態
     *
     * @param seenStatus 畫面看到的狀態
     * @param status 新的狀態
     * @return 寫入的副作用
     */
    fun updateStatus(seenStatus: OrderStatus, status: OrderStatus): Effect<OrderDetailIntent> =
        Effect.Commit<OrderDetailIntent>(
            key = OrderDetailEffectKey.UPDATE_STATUS,
            failureIntent = StatusUpdateFailed,
        ) {
            when (val result = orderEdits.updateStatus(listOf(SeenOrder(orderId, seenStatus)), status)) {
                is PersistenceResult.Failure -> CommitResult.Failed(StatusUpdateFailed, result.failure.faultCode)

                is PersistenceResult.Success -> when (val outcome = result.value) {
                    is OrderUpdateOutcome.Updated -> {
                        val updated = outcome.orders.firstOrNull()
                        if (updated == null) {
                            CommitResult.Failed(StatusTargetMissing, MISSING_CODE)
                        } else {
                            CommitResult.Completed(StatusUpdated(compute { updated.toDetailData(nameCollator) }))
                        }
                    }

                    is OrderUpdateOutcome.Conflict -> {
                        val current = outcome.current.firstOrNull()
                        if (current == null) {
                            CommitResult.Failed(StatusTargetMissing, MISSING_CODE)
                        } else {
                            val detail = compute { current.toDetailData(nameCollator) }
                            CommitResult.Failed(StatusConflicted(detail), CONFLICT_CODE)
                        }
                    }
                }
            }
        }

    /**
     * 刪除訂單
     *
     * @return 刪除的副作用
     */
    fun deleteOrder(): Effect<OrderDetailIntent> = Effect.Commit<OrderDetailIntent>(
        key = OrderDetailEffectKey.DELETE_ORDER,
        failureIntent = DeletionFailed,
    ) {
        when (val result = orderEdits.removeOrder(orderId)) {
            is PersistenceResult.Failure -> CommitResult.Failed(DeletionFailed, result.failure.faultCode)
            is PersistenceResult.Success -> CommitResult.Completed(OrderDeleted)
        }
    }
}
