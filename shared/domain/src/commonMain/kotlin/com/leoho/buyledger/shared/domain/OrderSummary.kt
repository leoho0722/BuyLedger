package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry

/**
 * 一張訂單的收款、成本與獲利
 *
 * @property revenue 實際收款：收款金額加上無卡補款，再扣除無卡折抵；舊資料可能是負數
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 來源國的當地運費
 * @property feeLines 每筆費用的金額，順序和費用清單相同
 */
public data class OrderSummary(
    val revenue: BigDecimal,
    val itemCost: BigDecimal,
    val domesticShipping: BigDecimal,
    val internationalShipping: BigDecimal,
    val foreignDomesticShipping: BigDecimal,
    val feeLines: List<FeeLine>,
) {

    /** 三種運費的合計，不論付款方式都計入成本 */
    val shippingCost: BigDecimal = domesticShipping + internationalShipping + foreignDomesticShipping

    /** 費用合計 */
    val fees: BigDecimal = feeLines.total(FeeLine::amount)

    /** 總成本 */
    val totalCost: BigDecimal = itemCost + shippingCost + fees

    /** 獲利 */
    val profit: BigDecimal = revenue - totalCost

    /** 毛利率；沒有收款時為 0 */
    val margin: BigDecimal = margin(profit, revenue)

    /**
     * 列出成本明細
     *
     * 金額為 0 的項目也列出，合計等於 [totalCost]
     *
     * @param collator 名稱在畫面上的排序規則
     * @return 商品成本、三種運費，再接依名稱排序的費用
     */
    public fun costLines(collator: NameCollator): List<CostLine> {
        val fixedLines = listOf(
            CostLine(CostKind.ItemCost, itemCost),
            CostLine(CostKind.DomesticShipping, domesticShipping),
            CostLine(CostKind.InternationalShipping, internationalShipping),
            CostLine(CostKind.ForeignDomesticShipping, foreignDomesticShipping),
        )
        val sortedFees = feeLines.sortedWith(compareBy(LookupNameOrdering(collator)) { it.name })
        return fixedLines + sortedFees.map { CostLine(CostKind.Fee(it.name), it.amount) }
    }

    /**
     * 一筆費用算出的金額
     *
     * @property name 費用名稱
     * @property amount 金額
     */
    public data class FeeLine(val name: String, val amount: BigDecimal)

    /**
     * 成本明細的一項
     *
     * @property kind 種類
     * @property amount 金額
     */
    public data class CostLine(val kind: CostKind, val amount: BigDecimal)

    /** 成本的種類；費用和固定項目分開，名稱剛好相同時也分得出來 */
    public sealed interface CostKind {

        /** 種類的識別字串，彼此不會相同 */
        public val identifier: String

        /** 商品成本 */
        public data object ItemCost : CostKind {
            /** 固定為 `itemCost` */
            override val identifier: String get() = "itemCost"
        }

        /** 國內運費 */
        public data object DomesticShipping : CostKind {
            /** 固定為 `domesticShipping` */
            override val identifier: String get() = "domesticShipping"
        }

        /** 國際運費 */
        public data object InternationalShipping : CostKind {
            /** 固定為 `internationalShipping` */
            override val identifier: String get() = "internationalShipping"
        }

        /** 來源國的當地運費 */
        public data object ForeignDomesticShipping : CostKind {
            /** 固定為 `foreignDomesticShipping` */
            override val identifier: String get() = "foreignDomesticShipping"
        }

        /**
         * 一個費用項目
         *
         * @property name 費用名稱，是使用者輸入的文字，不翻譯
         */
        public data class Fee(val name: String) : CostKind {
            /** `fee:` 加上費用名稱 */
            override val identifier: String get() = "fee:$name"
        }
    }
}

/** 這張訂單的收款、成本與獲利 */
public val LedgerOrder.summary: OrderSummary
    get() = OrderSummary(
        revenue = chargedAmount + cardlessSupplementAmount - cardlessDeductionAmount,
        itemCost = itemCost,
        domesticShipping = domesticShipping,
        internationalShipping = internationalShipping,
        foreignDomesticShipping = foreignDomesticShipping,
        feeLines = feeEntries.feeLines(feeBaseAmounts),
    )

/**
 * 計算每筆費用的金額
 *
 * @param bases 比例費用的基準金額，固定金額時不使用
 * @return 每筆費用的名稱與金額，順序和原清單相同
 */
internal fun List<OrderFeeEntry>.feeLines(bases: FeeBaseAmounts): List<OrderSummary.FeeLine> =
    map { OrderSummary.FeeLine(it.name, it.amount(bases)) }
