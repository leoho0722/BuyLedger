package com.leoho.buyledger.shared.domain

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry

/** 比例費用的數值換成百分比，0.05 是 5；只給比例費用使用 */
public val OrderFeeEntry.ratePercentage: BigDecimal
    get() = LedgerDecimal.percentFromFraction(value)

/** 數值欄顯示與輸入使用的數值：比例費用是百分比，固定金額是新台幣金額 */
public val OrderFeeEntry.inputValue: BigDecimal
    get() = when (calculation) {
        FeeCalculation.FIXED_AMOUNT -> value
        FeeCalculation.RATE -> ratePercentage
    }

/**
 * 這筆費用的金額：固定金額是數值本身，比例是基準乘以數值，最後套用尾數處理
 *
 * @param bases 訂單的基準金額，固定金額時不使用
 * @return 新台幣金額
 */
public fun OrderFeeEntry.amount(bases: FeeBaseAmounts): BigDecimal {
    val unroundedAmount = when (calculation) {
        FeeCalculation.FIXED_AMOUNT -> value
        FeeCalculation.RATE -> bases.amount(rateBase) * value
    }
    return LedgerDecimal.rounded(unroundedAmount, rounding)
}

/**
 * 併入同一張訂單的另一筆同名費用，名稱與來源沿用這一筆
 *
 * 規則相同且都不處理尾數時數值相加，否則改成兩筆金額相加的固定金額，合併前後的總額才不變
 *
 * @param merged 被併入的費用
 * @param bases 訂單的基準金額
 * @return 合併後的一筆費用
 */
public fun OrderFeeEntry.combined(merged: OrderFeeEntry, bases: FeeBaseAmounts): OrderFeeEntry {
    val canAddValues = calculation == merged.calculation &&
        rounding == FeeRounding.UNROUNDED &&
        merged.rounding == FeeRounding.UNROUNDED &&
        // 固定金額不使用基準
        (calculation == FeeCalculation.FIXED_AMOUNT || rateBase == merged.rateBase)
    return if (canAddValues) {
        copy(value = value + merged.value)
    } else {
        asFixedAmount(amount(bases) + merged.amount(bases))
    }
}

/**
 * 以輸入的百分比換掉比例費用的數值
 *
 * 捨入到百分比的小數兩位 (中點遠離零)，不限制範圍
 *
 * @param percentage 百分比，4.56 是 4.56%
 * @return 換過數值的費用
 */
public fun OrderFeeEntry.replacingValueWithPercentage(percentage: BigDecimal): OrderFeeEntry =
    copy(value = LedgerDecimal.rateFromPercent(percentage))

/**
 * 以數值欄輸入的值換掉數值，不限制範圍
 *
 * 比例費用輸入百分比並捨入到小數兩位 (中點遠離零)，固定金額輸入新台幣金額並原樣保存
 *
 * @param input 比例費用是百分比 (4.56 是 4.56%)，固定金額是新台幣金額
 * @return 換過數值的費用
 */
public fun OrderFeeEntry.replacingInputValue(input: BigDecimal): OrderFeeEntry = when (calculation) {
    FeeCalculation.FIXED_AMOUNT -> copy(value = input)
    FeeCalculation.RATE -> replacingValueWithPercentage(input)
}

/**
 * 把數值限制在有效範圍：比例是 0 到 1，固定金額不小於 0
 *
 * @return 數值在有效範圍內的費用
 */
public fun OrderFeeEntry.clampedToValidRange(): OrderFeeEntry {
    val maximum = when (calculation) {
        FeeCalculation.FIXED_AMOUNT -> null
        FeeCalculation.RATE -> BigDecimal.ONE
    }
    val nonnegativeValue = maxOf(value, BigDecimal.ZERO)
    return copy(value = if (maximum == null) nonnegativeValue else minOf(nonnegativeValue, maximum))
}

/**
 * 改成 [amount] 的固定金額，不處理尾數，其餘設定不變
 *
 * @param amount 新台幣金額
 * @return 改成固定金額的費用
 */
internal fun OrderFeeEntry.asFixedAmount(amount: BigDecimal): OrderFeeEntry =
    copy(calculation = FeeCalculation.FIXED_AMOUNT, rounding = FeeRounding.UNROUNDED, value = amount)
