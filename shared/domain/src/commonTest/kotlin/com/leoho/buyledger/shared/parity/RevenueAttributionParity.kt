package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.domain.isCountedInCategoryBreakdown
import com.leoho.buyledger.shared.domain.merged
import com.leoho.buyledger.shared.domain.revenueAttributionOrders
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** 計入營收與類別獲利的訂單；有合併設定時先合併其中兩張 */
internal object RevenueAttributionParity :
    ParitySubject<RevenueAttributionParity.Input, RevenueAttributionParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 重算計入營收與類別獲利的訂單
     *
     * 有合併設定時，先把兩張來源訂單的狀態改為 [OrderStatus.MERGED]，合併產生的訂單接在最後，再挑出計入的訂單
     *
     * @param input 案例的輸入
     * @return 計入的訂單編號與合併產生的訂單，見 [Expected]
     * @throws NoSuchElementException 找不到主訂單或副訂單時
     */
    override fun compute(input: Input): Expected {
        val orders = input.orders.map(ParityOrder::toLedgerOrder)
        val mergedOrder = input.merge?.mergedOrder(orders)
        val allOrders = if (mergedOrder == null) {
            orders
        } else {
            orders.map { if (it.id in mergedOrder.mergedSourceIds) it.copy(status = OrderStatus.MERGED) else it } +
                mergedOrder
        }
        return Expected(
            attributedOrderIds = allOrders.revenueAttributionOrders().map(LedgerOrder::id),
            categoryCountedOrderIds = allOrders.filter { it.isCountedInCategoryBreakdown }.map(LedgerOrder::id),
            mergedOrder = mergedOrder?.let(::ParityOrder),
        )
    }

    /**
     * 挑選訂單的輸入
     *
     * @property orders 所有訂單
     * @property merge 合併設定；沒有合併時為 `null`
     */
    @Serializable
    class Input(val orders: List<ParityOrder>, val merge: Merge?)

    /**
     * 合併兩張訂單的設定
     *
     * @property primaryId 主訂單的編號
     * @property secondaryId 副訂單的編號
     * @property resultId 合併後訂單的編號
     * @property nowEpochMillis 合併時間，Unix 紀元起算的毫秒數，也是合併後訂單的日期
     * @property cardlessPaymentMethods 無卡付款的付款方式名稱；只有副訂單是無卡付款、主訂單不是時，改用副訂單的付款方式與對帳狀態
     */
    @Serializable
    class Merge(
        @SerialName("primaryID") private val primaryId: String,
        @SerialName("secondaryID") private val secondaryId: String,
        @SerialName("resultID") private val resultId: String,
        private val nowEpochMillis: Long,
        private val cardlessPaymentMethods: List<String>,
    ) {
        /**
         * 從 [orders] 找出主訂單與副訂單並合併，合併後的編號改為 [resultId]
         *
         * @param orders 訂單清單，需包含主訂單與副訂單
         * @return 合併後的訂單
         * @throws NoSuchElementException 找不到主訂單或副訂單時
         */
        fun mergedOrder(orders: List<LedgerOrder>): LedgerOrder =
            orders.first { it.id == primaryId }
                .merged(
                    secondary = orders.first { it.id == secondaryId },
                    now = Instant.fromEpochMilliseconds(nowEpochMillis),
                    isCardless = cardlessPaymentMethods::contains,
                )
                .copy(id = resultId)
    }

    /**
     * 挑選訂單的結果，編號依輸入順序排列，合併產生的訂單接在最後
     *
     * @property attributedOrderIds 計入營收的訂單編號，已實現而且沒有被合併到清單中其他訂單
     * @property categoryCountedOrderIds 計入類別獲利的訂單編號；以合併前的訂單計算，合併產生的訂單不計入
     * @property mergedOrder 合併產生的訂單；沒有合併設定時為 `null`
     */
    @Serializable
    class Expected(
        @SerialName("attributedOrderIDs") private val attributedOrderIds: List<String>,
        @SerialName("categoryCountedOrderIDs") private val categoryCountedOrderIds: List<String>,
        private val mergedOrder: ParityOrder?,
    )
}
