package com.leoho.buyledger.shared.presentation.ordermerge

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.canMergeInto
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.EffectScope
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.statistics.readLedgerMoment
import kotlin.time.Clock

/** 合併訂單畫面副作用的鍵 */
internal enum class OrderMergeEffectKey : EffectKey {

    /** 訂閱訂單的查詢，直到 Store 關閉 */
    OBSERVE_ORDERS,

    /** 建立候選列；新的訂單到達時取消上一次 */
    BUILD_CANDIDATES,

    /** 要求查詢重新讀取 */
    RELOAD_ORDERS,

    /** 讀取點選的兩筆訂單；點選另一筆時取消上一次 */
    LOAD_SOURCES,
}

/**
 * 可以合併的兩筆來源
 *
 * @property secondaryId 副訂單編號
 * @property photos 主訂單的照片在前、副訂單的照片在後
 */
internal data class OrderMergeSources(val secondaryId: String, val photos: List<OrderMergeSourcePhoto>)

/**
 * 來源訂單的一張照片
 *
 * @property orderId 照片所屬訂單的編號
 * @property photo 照片
 */
internal data class OrderMergeSourcePhoto(val orderId: String, val photo: PhotoRef)

/**
 * 合併訂單畫面的副作用
 *
 * @property orderEdits 讀取兩筆來源訂單
 * @property clock 建立候選區段的時間
 * @property calendarSource 候選區段的曆法
 */
internal class OrderMergeEffects(
    private val orderEdits: OrderEdits,
    private val clock: Clock,
    private val calendarSource: LedgerCalendarSource,
) {

    /**
     * 建立候選列
     *
     * @param primary 主訂單
     * @param orders 全部訂單
     * @param lastValidSettings 上一次建立採用的曆法設定
     * @return 建立候選列的副作用
     */
    fun buildCandidates(
        primary: LedgerOrder,
        orders: List<LedgerOrder>,
        lastValidSettings: LedgerCalendarSettings?,
    ): Effect<OrderMergeIntent> = Effect.Run<OrderMergeIntent>(
        key = OrderMergeEffectKey.BUILD_CANDIDATES,
        cancelInFlight = true,
        failureIntent = OrdersLoadFailed,
    ) {
        val moment = readLedgerMoment(clock, calendarSource, lastValidSettings)
        if (moment == null) {
            emit(OrdersLoadFailed)
        } else {
            emit(CandidatesBuilt(compute { buildOrderMergeBoard(primary, orders, moment) }))
        }
    }

    /**
     * 讀取兩筆來源訂單與它們的照片
     *
     * @param primaryId 主訂單編號
     * @param secondaryId 副訂單編號
     * @return 讀取的副作用
     */
    fun loadSources(primaryId: String, secondaryId: String): Effect<OrderMergeIntent> = Effect.Run<OrderMergeIntent>(
        key = OrderMergeEffectKey.LOAD_SOURCES,
        cancelInFlight = true,
        failureIntent = SourcesLoadFailed,
    ) {
        emit(readSources(primaryId, secondaryId))
    }

    /**
     * 讀取來源並確認還能合併
     *
     * @param primaryId 主訂單編號
     * @param secondaryId 副訂單編號
     * @return 讀取結果對應的意圖
     */
    private suspend fun EffectScope<OrderMergeIntent>.readSources(
        primaryId: String,
        secondaryId: String,
    ): OrderMergeIntent {
        val snapshots = mutableListOf<OrderSnapshot>()
        for (orderId in listOf(primaryId, secondaryId)) {
            when (val result = orderEdits.fetchCurrentOrder(orderId)) {
                is PersistenceResult.Failure -> {
                    reportLoadFailure(result.failure.faultCode)
                    return SourcesLoadFailed
                }
                is PersistenceResult.Success -> snapshots.add(result.value ?: return SourcesChanged)
            }
        }
        val (primary, secondary) = snapshots
        if (!secondary.order.canMergeInto(primary.order)) return SourcesChanged
        val photos = snapshots.flatMap { snapshot ->
            snapshot.photos.map { OrderMergeSourcePhoto(snapshot.order.id, it) }
        }
        return SourcesLoaded(OrderMergeSources(secondaryId, photos))
    }
}
