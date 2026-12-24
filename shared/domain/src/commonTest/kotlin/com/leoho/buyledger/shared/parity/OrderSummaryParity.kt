@file:UseSerializers(DecimalSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.domain.OrderSummary
import com.leoho.buyledger.shared.domain.applyingPaymentMethodFlags
import com.leoho.buyledger.shared.domain.merged
import com.leoho.buyledger.shared.domain.summary
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 訂單的收款、成本與獲利；有第二張訂單時先合併，有付款方式分類時再套用 */
internal object OrderSummaryParity :
    ParitySubject<OrderSummaryParity.Input, OrderSummaryParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 先合併再套用付款方式的分類，算出訂單的收款、成本與獲利
     *
     * 合併時日期沿用主訂單，且不把任何付款方式視為無卡付款
     *
     * @param input 案例的輸入
     * @return 收款、成本與獲利，欄位見 [Expected]
     */
    override fun compute(input: Input): Expected {
        var order = input.order.toLedgerOrder()
        input.mergingOrder?.let { mergingOrder ->
            order = order.merged(mergingOrder.toLedgerOrder(), now = order.date, isCardless = { false })
        }
        input.paymentMethodFlags?.let { flags ->
            order = order.applyingPaymentMethodFlags(flags.toPaymentMethodFlags())
        }
        val summary = order.summary
        return Expected(
            cardlessDeductionAmount = order.cardlessDeductionAmount,
            cardlessSupplementAmount = order.cardlessSupplementAmount,
            costLines = summary.costLines(parityNameCollator()).map(::ParityCostLine),
            fees = summary.fees,
            margin = summary.margin,
            profit = summary.profit,
            revenue = summary.revenue,
            shippingCost = summary.shippingCost,
            totalCost = summary.totalCost,
        )
    }

    /**
     * 收款、成本與獲利計算的輸入
     *
     * @property order 要計算的訂單
     * @property mergingOrder 要先併入的副訂單，沒有時不合併
     * @property paymentMethodFlags 付款方式的分類，沒有時不套用
     */
    @Serializable
    class Input(
        val order: ParityOrder,
        val mergingOrder: ParityOrder?,
        val paymentMethodFlags: ParityPaymentMethodFlags?,
    )

    /**
     * 收款、成本與獲利，欄位意義見 [OrderSummary]
     *
     * @property cardlessDeductionAmount 無卡付款的折抵金額
     * @property cardlessSupplementAmount 無卡付款的補款金額
     * @property costLines 成本明細，商品成本與三種運費在前，費用依名稱排序；金額為 0 的項目也列出
     * @property fees 費用合計
     * @property margin 毛利率；沒有收款時為 0
     * @property profit 獲利
     * @property revenue 實際收款：收款金額加上無卡補款，再扣除無卡折抵；舊資料可能是負數
     * @property shippingCost 三種運費的合計
     * @property totalCost 總成本
     */
    @Serializable
    class Expected(
        private val cardlessDeductionAmount: BigDecimal,
        private val cardlessSupplementAmount: BigDecimal,
        private val costLines: List<ParityCostLine>,
        private val fees: BigDecimal,
        private val margin: BigDecimal,
        private val profit: BigDecimal,
        private val revenue: BigDecimal,
        private val shippingCost: BigDecimal,
        private val totalCost: BigDecimal,
    )
}

/**
 * 成本明細的一項在對照檔的形式
 *
 * @property id 成本種類的識別字串，例如 `itemCost`，費用是 `fee:` 加上費用名稱
 * @property amount 金額
 */
@Serializable
internal class ParityCostLine(private val id: String, private val amount: BigDecimal) {

    /**
     * 由 [OrderSummary.CostLine] 建立，種類取它的識別字串
     *
     * @param line 要轉換的成本明細
     */
    constructor(line: OrderSummary.CostLine) : this(id = line.kind.identifier, amount = line.amount)
}
