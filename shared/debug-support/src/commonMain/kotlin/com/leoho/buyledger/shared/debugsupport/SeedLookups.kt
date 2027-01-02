package com.leoho.buyledger.shared.debugsupport

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo

/** 種子的「信用卡」付款方式 */
private const val CREDIT_CARD = "信用卡"

/** 種子的「銀行轉帳」付款方式 */
private const val BANK_TRANSFER = "銀行轉帳"

/** 種子的「平台手續費」費用項目 */
private const val PLATFORM_FEE = "平台手續費"

/** 種子的「金流手續費」費用項目 */
private const val PAYMENT_FEE = "金流手續費"

/**
 * 種子要寫入的主檔
 *
 * @property categories 商品類別名稱
 * @property paymentMethods 付款方式
 * @property orderSources 訂單來源與費用設定
 * @property reconciliationStatuses 對帳狀態名稱
 * @property feeItems 費用項目
 */
internal class SeedLookups private constructor(
    val categories: List<String>,
    val paymentMethods: List<PaymentMethodInfo>,
    val orderSources: List<OrderSourceInfo>,
    val reconciliationStatuses: List<String>,
    val feeItems: List<FeeItemInfo>,
) {

    /** 建立種子主檔的方式 */
    companion object {

        /** 沒有任何主檔 */
        val empty = SeedLookups(emptyList(), emptyList(), emptyList(), emptyList(), emptyList())

        /** 基本的四個商品類別 */
        val basicCategories = listOf("美妝", "服飾", "精品", "生活雜貨")

        /** 四個訂單來源的名稱 */
        val orderSourceNames = listOf("蝦皮", "Instagram", "官方網站", "代購社團")

        /** 不是無卡、也不是銀行轉帳的付款方式的分類 */
        val plainFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)

        /** 基本的六種付款方式 */
        private val basicPaymentMethods = listOf(
            PaymentMethodInfo(CREDIT_CARD, plainFlags),
            PaymentMethodInfo(BANK_TRANSFER, PaymentMethodFlags(isCardless = false, isBankTransfer = true)),
            PaymentMethodInfo("無卡", PaymentMethodFlags(isCardless = true, isBankTransfer = false)),
            PaymentMethodInfo("貨到付款", plainFlags),
            PaymentMethodInfo("LINE Pay", plainFlags),
            PaymentMethodInfo("Apple Pay", plainFlags),
        )

        /**
         * 建立基本六種付款方式的主檔
         *
         * @param additionalCategories 基本四類之外的商品類別
         * @return 主檔
         */
        fun basic(additionalCategories: List<String> = emptyList()): SeedLookups =
            of(basicCategories + additionalCategories, basicPaymentMethods)

        /**
         * 以指定的商品類別與付款方式建立主檔，其他主檔固定
         *
         * @param categories 商品類別名稱
         * @param paymentMethods 付款方式
         * @return 主檔
         */
        fun of(categories: List<String>, paymentMethods: List<PaymentMethodInfo>): SeedLookups {
            val paymentMethodNames = paymentMethods.map { it.name }
            return SeedLookups(
                categories = categories,
                paymentMethods = paymentMethods,
                orderSources = orderSourceNames.map { makeOrderSource(it, paymentMethodNames) },
                reconciliationStatuses = listOf("待對帳", "對帳成功", "對帳失敗"),
                feeItems = makeFeeItems(),
            )
        }

        /**
         * 建立一個訂單來源與它的費用設定，沒有設定的來源維持空的
         *
         * 蝦皮接受信用卡，主檔沒有信用卡時改接受第一種付款方式，費用不變。官方網站與 Instagram 接受的付款方式不在主檔時
         * 略過，否則編輯表單會有選不到的付款方式
         *
         * @param name 訂單來源的名稱
         * @param paymentMethodNames 主檔的付款方式名稱
         * @return 訂單來源
         */
        private fun makeOrderSource(name: String, paymentMethodNames: List<String>): OrderSourceInfo {
            val creditCard = CREDIT_CARD.takeIf(paymentMethodNames::contains)
            return when (name) {
                "蝦皮" -> OrderSourceInfo(
                    name = name,
                    fees = listOf(FeeItemValue(PLATFORM_FEE, "0.05".toBigDecimal())),
                    acceptedPaymentMethods = acceptedMethods(
                        creditCard ?: paymentMethodNames.firstOrNull(),
                        paymentFee = "0.02".toBigDecimal(),
                    ),
                )

                "官方網站" -> OrderSourceInfo(
                    name = name,
                    fees = emptyList(),
                    acceptedPaymentMethods = acceptedMethods(creditCard, paymentFee = "0.0275".toBigDecimal()),
                )

                "Instagram" -> OrderSourceInfo(
                    name = name,
                    fees = emptyList(),
                    acceptedPaymentMethods = acceptedMethods(
                        BANK_TRANSFER.takeIf(paymentMethodNames::contains),
                        paymentFee = null,
                    ),
                )

                else -> OrderSourceInfo(name, fees = emptyList(), acceptedPaymentMethods = emptyList())
            }
        }

        /**
         * 建立最多一種接受的付款方式
         *
         * @param name 付款方式的名稱；主檔沒有時為 `null`
         * @param paymentFee 這種付款方式的金流手續費；不帶入費用時為 `null`
         * @return 接受的付款方式；[name] 為 `null` 時是空清單
         */
        private fun acceptedMethods(name: String?, paymentFee: BigDecimal?): List<AcceptedPaymentMethod> =
            listOfNotNull(name).map { AcceptedPaymentMethod(it, listOfNotNull(paymentFee).map(::paymentFeeValue)) }

        /**
         * 建立金流手續費的數值
         *
         * @param value 以小數表示的比例
         * @return 費用項目的數值
         */
        private fun paymentFeeValue(value: BigDecimal) = FeeItemValue(PAYMENT_FEE, value)

        /**
         * 建立費用項目主檔
         *
         * @return 四個費用項目，只有刷卡手續費自動帶入新訂單
         */
        private fun makeFeeItems(): List<FeeItemInfo> = listOf(
            FeeItemInfo(
                name = "刷卡手續費",
                calculation = FeeCalculation.RATE,
                rateBase = FeeRateBase.FOREIGN_CARD_PAYMENT,
                rounding = FeeRounding.UNROUNDED,
                defaultValue = "0.015".toBigDecimal(),
                appliesToNewOrders = true,
            ),
            FeeItemInfo(
                name = PLATFORM_FEE,
                calculation = FeeCalculation.RATE,
                rateBase = FeeRateBase.CHARGED_AMOUNT,
                rounding = FeeRounding.ROUND_UP,
                defaultValue = BigDecimal.ZERO,
                appliesToNewOrders = false,
            ),
            FeeItemInfo(
                name = PAYMENT_FEE,
                calculation = FeeCalculation.RATE,
                rateBase = FeeRateBase.CHARGED_AMOUNT,
                rounding = FeeRounding.UNROUNDED,
                defaultValue = BigDecimal.ZERO,
                appliesToNewOrders = false,
            ),
            FeeItemInfo(
                name = "包材費",
                calculation = FeeCalculation.FIXED_AMOUNT,
                rateBase = FeeRateBase.CHARGED_AMOUNT,
                rounding = FeeRounding.UNROUNDED,
                defaultValue = 30.toBigDecimal(),
                appliesToNewOrders = false,
            ),
        )
    }
}
