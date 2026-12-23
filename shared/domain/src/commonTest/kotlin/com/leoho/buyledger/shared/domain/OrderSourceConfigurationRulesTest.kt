package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation.DuplicateAcceptedPaymentMethod
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation.DuplicateFeeItem
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation.FeeItemOnSourceAndPaymentMethod
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation.InvalidValue
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation.UnknownFeeItem
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation.UnknownPaymentMethod
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 訂單來源設定的規則與數值的合法範圍 */
class OrderSourceConfigurationRulesTest {

    private val feeItems = listOf(
        makeFeeItemInfo("平台手續費"),
        makeFeeItemInfo("金流手續費"),
        makeFeeItemInfo("包材費", FeeCalculation.FIXED_AMOUNT),
    )
    private val paymentMethods = listOf(makePaymentMethod("信用卡"), makePaymentMethod("蝦皮錢包"))

    /** 驗證不同組合可各設同一費用項目，以及每一條規則違反時回報的內容 */
    @Test
    fun violation_訂單來源設定_回傳違反的規則或null() {
        // Given
        val platformFee = makeFeeValue("平台手續費")
        val examples = listOf(
            makeOrderSource("蝦皮") to null,
            makeOrderSource(
                "蝦皮",
                fees = listOf(makeFeeValue("平台手續費", "0"), makeFeeValue("包材費", "0")),
            ) to null,
            makeOrderSource("蝦皮", fees = listOf(platformFee)) to null,
            makeOrderSource(
                "蝦皮",
                fees = listOf(platformFee),
                acceptedPaymentMethods = listOf(
                    accepted("信用卡", makeFeeValue("金流手續費", "0.02")),
                    accepted("蝦皮錢包", makeFeeValue("金流手續費", "0.01")),
                ),
            ) to null,
            makeOrderSource(
                "蝦皮",
                fees = listOf(platformFee),
                acceptedPaymentMethods = listOf(accepted("信用卡", platformFee)),
            ) to FeeItemOnSourceAndPaymentMethod("平台手續費"),
            makeOrderSource("蝦皮", fees = listOf(platformFee, makeFeeValue("平台手續費", "2"))) to
                DuplicateFeeItem("平台手續費"),
            makeOrderSource(
                "蝦皮",
                acceptedPaymentMethods = listOf(
                    accepted("信用卡", makeFeeValue("金流手續費"), makeFeeValue("金流手續費", "2")),
                ),
            ) to DuplicateFeeItem("金流手續費"),
            makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("信用卡"), accepted("信用卡"))) to
                DuplicateAcceptedPaymentMethod("信用卡"),
            makeOrderSource("蝦皮", fees = listOf(makeFeeValue("不存在的費用"))) to UnknownFeeItem("不存在的費用"),
            makeOrderSource(
                "蝦皮",
                acceptedPaymentMethods = listOf(accepted("信用卡", makeFeeValue("不存在的費用"))),
            ) to UnknownFeeItem("不存在的費用"),
            makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("不存在的付款方式"))) to
                UnknownPaymentMethod("不存在的付款方式"),
            makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台手續費", "1.5"))) to InvalidValue("平台手續費"),
            makeOrderSource("蝦皮", fees = listOf(makeFeeValue("平台手續費", "-0.1"))) to InvalidValue("平台手續費"),
            makeOrderSource("蝦皮", fees = listOf(makeFeeValue("包材費", "-1"))) to InvalidValue("包材費"),
        )

        // When
        val violations = examples.map { (orderSource, _) -> orderSource.violation(feeItems, paymentMethods) }

        // Then
        assertEquals(examples.map { (_, expected) -> expected }, violations)
    }

    /** 驗證費用項目與付款方式主檔的名稱和設定只有寫法不同時，視為存在 */
    @Test
    fun violation_主檔名稱是另一種寫法_視為存在() {
        // Given
        val orderSource = makeOrderSource(
            "蝦皮",
            acceptedPaymentMethods = listOf(accepted(DECOMPOSED_NAME, makeFeeValue(DECOMPOSED_NAME))),
        )

        // When
        val violation = orderSource.violation(
            feeItems = listOf(makeFeeItemInfo(COMPOSED_NAME)),
            paymentMethods = listOf(makePaymentMethod(COMPOSED_NAME)),
        )

        // Then
        assertNull(violation)
    }

    /** 驗證清單內兩筆只差寫法的名稱視為重複，回報後面那一筆的寫法 */
    @Test
    fun violation_清單內名稱只差寫法_回報重複的那一筆() {
        // Given
        val values = arrayOf(makeFeeValue(COMPOSED_NAME), makeFeeValue(DECOMPOSED_NAME))
        val orderSources = listOf(
            makeOrderSource("蝦皮", fees = values.toList()),
            makeOrderSource("蝦皮", acceptedPaymentMethods = listOf(accepted("信用卡", *values))),
            makeOrderSource(
                "蝦皮",
                acceptedPaymentMethods = listOf(accepted(COMPOSED_NAME), accepted(DECOMPOSED_NAME)),
            ),
        )

        // When
        val violations = orderSources.map {
            it.violation(
                feeItems = listOf(makeFeeItemInfo(COMPOSED_NAME)),
                paymentMethods = listOf(makePaymentMethod("信用卡"), makePaymentMethod(COMPOSED_NAME)),
            )
        }

        // Then
        val expected = listOf(
            DuplicateFeeItem(DECOMPOSED_NAME),
            DuplicateFeeItem(DECOMPOSED_NAME),
            DuplicateAcceptedPaymentMethod(DECOMPOSED_NAME),
        )
        assertEquals(expected, violations)
    }

    /** 驗證自身與組合的費用只差寫法時視為同一項目，回報自身費用的寫法 */
    @Test
    fun violation_自身與組合的費用只差寫法_回報自身費用的名稱() {
        // Given
        val orderSource = makeOrderSource(
            "蝦皮",
            fees = listOf(makeFeeValue(DECOMPOSED_NAME)),
            acceptedPaymentMethods = listOf(accepted("信用卡", makeFeeValue(COMPOSED_NAME))),
        )

        // When
        val violation = orderSource.violation(listOf(makeFeeItemInfo(COMPOSED_NAME)), paymentMethods)

        // Then
        assertEquals(FeeItemOnSourceAndPaymentMethod(DECOMPOSED_NAME), violation)
    }

    /** 驗證主檔有兩筆只差寫法的費用項目時，以第一筆的計算方式檢查數值 */
    @Test
    fun violation_主檔有兩筆只差寫法的費用項目_以第一筆的計算方式檢查() {
        // Given
        val duplicatedFeeItems = listOf(
            makeFeeItemInfo(COMPOSED_NAME),
            makeFeeItemInfo(DECOMPOSED_NAME, FeeCalculation.FIXED_AMOUNT),
        )
        val orderSource = makeOrderSource("蝦皮", fees = listOf(makeFeeValue(DECOMPOSED_NAME, "2")))

        // When
        val violation = orderSource.violation(duplicatedFeeItems, paymentMethods)

        // Then
        assertEquals(InvalidValue(DECOMPOSED_NAME), violation)
    }

    private fun makePaymentMethod(name: String) =
        PaymentMethodInfo(name, PaymentMethodFlags(isCardless = false, isBankTransfer = false))

    private fun accepted(paymentMethodName: String, vararg fees: FeeItemValue) =
        AcceptedPaymentMethod(paymentMethodName, fees.toList())
}
