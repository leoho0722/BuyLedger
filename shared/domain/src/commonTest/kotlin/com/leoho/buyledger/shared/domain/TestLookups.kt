package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo

/** 把「蝦皮」排在「IG」前面 (zh-Hant 的順序)，和 code point 順序相反，才看得出排序用的是傳入的規則 */
internal val reversedCollator = NameCollator { lhs, rhs -> rhs.compareTo(lhs) }

/** 測試用的費用項目 */
internal fun makeFeeItemInfo(
    name: String,
    calculation: FeeCalculation = FeeCalculation.RATE,
    rounding: FeeRounding = FeeRounding.UNROUNDED,
    defaultValue: BigDecimal = BigDecimal.ZERO,
) = FeeItemInfo(
    name = name,
    calculation = calculation,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = rounding,
    defaultValue = defaultValue,
    appliesToNewOrders = false,
)

/** 測試用的訂單來源 */
internal fun makeOrderSource(
    name: String,
    fees: List<FeeItemValue> = emptyList(),
    acceptedPaymentMethods: List<AcceptedPaymentMethod> = emptyList(),
) = OrderSourceInfo(name = name, fees = fees, acceptedPaymentMethods = acceptedPaymentMethods)

/** 測試用的費用數值 */
internal fun makeFeeValue(name: String, value: String = "1") = FeeItemValue(name, decimal(value))

/** 測試用的接受的付款方式 */
internal fun accepted(paymentMethodName: String, vararg fees: FeeItemValue) =
    AcceptedPaymentMethod(paymentMethodName, fees.toList())
