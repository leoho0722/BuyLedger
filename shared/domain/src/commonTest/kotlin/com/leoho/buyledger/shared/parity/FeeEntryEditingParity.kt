@file:UseSerializers(DecimalSerializer::class, FeeRoundingSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import com.leoho.buyledger.shared.domain.FeeBaseAmounts
import com.leoho.buyledger.shared.domain.clampedToValidRange
import com.leoho.buyledger.shared.domain.combined
import com.leoho.buyledger.shared.domain.replacingValueWithPercentage
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / Rounding a negative amount
/** 編輯一筆費用的操作與費用金額的取整 */
internal object FeeEntryEditingParity :
    ParitySubject<FeeEntryEditingParity.Input, FeeEntryEditingParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 依動作編輯費用，或依尾數處理方式取整金額
     *
     * @param input 案例的輸入
     * @return 編輯後的費用或取整後的金額，另一個是 `null`
     * @throws IllegalArgumentException 該動作需要的欄位是 `null` 時
     */
    override fun compute(input: Input): Expected {
        val entry = input.entry?.toOrderFeeEntry()
        val result = when (input.action) {
            Action.CLAMP_TO_VALID_RANGE -> requireNotNull(entry).clampedToValidRange()

            Action.COMBINE -> requireNotNull(entry).combined(
                merged = requireNotNull(input.mergedEntry).toOrderFeeEntry(),
                bases = requireNotNull(input.bases).toFeeBaseAmounts(),
            )

            Action.REPLACE_WITH_PERCENTAGE ->
                requireNotNull(entry).replacingValueWithPercentage(requireNotNull(input.percentage))

            Action.ROUND_AMOUNT -> {
                val amount = LedgerDecimal.rounded(requireNotNull(input.amount), requireNotNull(input.rounding))
                return Expected(amount = amount, entry = null)
            }
        }
        return Expected(amount = null, entry = ParityFeeEntry(result))
    }

    /**
     * 案例的輸入，各動作只用到其中幾個欄位
     *
     * @property action 要執行的動作
     * @property amount 要取整的金額，只有 [Action.ROUND_AMOUNT] 用到
     * @property bases 比例費用的基準，只有 [Action.COMBINE] 用到
     * @property entry 要編輯的費用，只有 [Action.ROUND_AMOUNT] 以外的動作用到
     * @property mergedEntry 要併入的費用，只有 [Action.COMBINE] 用到
     * @property percentage 新的百分比，只有 [Action.REPLACE_WITH_PERCENTAGE] 用到
     * @property rounding 尾數處理方式，只有 [Action.ROUND_AMOUNT] 用到
     */
    @Serializable
    class Input(
        val action: Action,
        val amount: BigDecimal?,
        val bases: Bases?,
        val entry: ParityFeeEntry?,
        val mergedEntry: ParityFeeEntry?,
        val percentage: BigDecimal?,
        val rounding: FeeRounding?,
    )

    /** 編輯費用的動作 */
    @Serializable
    enum class Action {

        /** 把數值限制在有效範圍 */
        @SerialName("clampToValidRange")
        CLAMP_TO_VALID_RANGE,

        /** 併入另一筆費用 */
        @SerialName("combine")
        COMBINE,

        /** 以百分比換掉數值 */
        @SerialName("replaceWithPercentage")
        REPLACE_WITH_PERCENTAGE,

        /** 依尾數處理方式取整金額 */
        @SerialName("roundAmount")
        ROUND_AMOUNT,
    }

    /**
     * 比例費用的兩種計算基準，對照檔的形式
     *
     * @property foreignCardPayment 國外刷卡支付金額
     * @property chargedAmount 收款金額
     */
    @Serializable
    class Bases(private val foreignCardPayment: BigDecimal, private val chargedAmount: BigDecimal) {

        /**
         * 轉成公式使用的基準金額
         *
         * @return 欄位相同的 [FeeBaseAmounts]
         */
        fun toFeeBaseAmounts() = FeeBaseAmounts(foreignCardPayment, chargedAmount)
    }

    /**
     * 計算結果，取整動作只有金額，其他動作只有費用
     *
     * @property amount 取整後的金額，其他動作時為 `null`
     * @property entry 編輯後的費用，取整動作時為 `null`
     */
    @Serializable
    class Expected(private val amount: BigDecimal?, private val entry: ParityFeeEntry?)
}
