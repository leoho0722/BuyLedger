@file:UseSerializers(DecimalSerializer::class, FeeRoundingSerializer::class)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerDecimal
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / A quotient that distinguishes truncation from rounding
// spectra-scenario: financial-formula-parity / Quotients that distinguish the scale and the tie rule
/** 公式用到的基本十進位運算 */
internal object DecimalArithmeticParity :
    ParitySubject<DecimalArithmeticParity.Input, DecimalArithmeticParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 依 `operation` 計算結果；加減乘用運算子，其餘用 [LedgerDecimal]
     *
     * @param input 運算與運算元
     * @return 計算結果
     * @throws IllegalArgumentException 加減乘與除法缺少 `rhs`，或 `ROUND_AMOUNT` 缺少 `rounding` 時
     * @throws ArithmeticException `DIVIDE_TO_TEN_PLACES` 的 `rhs` 是 0 時
     */
    override fun compute(input: Input): Expected {
        val lhs = input.lhs
        val result = when (input.operation) {
            Operation.ADD -> lhs + input.requiredRhs
            Operation.DIVIDE_TO_TEN_PLACES -> LedgerDecimal.ratio(lhs, input.requiredRhs)
            Operation.MULTIPLY -> lhs * input.requiredRhs
            Operation.ROUND_AMOUNT -> LedgerDecimal.rounded(lhs, requireNotNull(input.rounding))
            Operation.ROUND_PERCENTAGE -> LedgerDecimal.percentFromFraction(LedgerDecimal.rateFromPercent(lhs))
            Operation.SUBTRACT -> lhs - input.requiredRhs
        }
        return Expected(result)
    }

    /**
     * 一個案例的輸入：運算與運算元
     *
     * @property operation 要套用的運算，見 [Operation]
     * @property lhs 左運算元；取整與百分比運算時是要處理的數值
     * @property rhs 右運算元，只有加減乘除用到
     * @property rounding 尾數處理方式，只有 `ROUND_AMOUNT` 用到
     */
    @Serializable
    class Input(
        val operation: Operation,
        val lhs: BigDecimal,
        private val rhs: BigDecimal?,
        val rounding: FeeRounding?,
    ) {
        /**
         * 不為 `null` 的右運算元
         *
         * @throws IllegalArgumentException [rhs] 是 `null` 時
         */
        val requiredRhs: BigDecimal
            get() = requireNotNull(rhs)
    }

    /** 對照檔中 `operation` 可以出現的運算 */
    @Serializable
    enum class Operation {

        /** 加法，左運算元加上右運算元 */
        @SerialName("add")
        ADD,

        /** 除法，左運算元除以右運算元，依 [LedgerDecimal.ratio] 捨入到小數 10 位 */
        @SerialName("divideToTenPlaces")
        DIVIDE_TO_TEN_PLACES,

        /** 乘法，左運算元乘以右運算元 */
        @SerialName("multiply")
        MULTIPLY,

        /** 依 `rounding` 處理左運算元的尾數，用 [LedgerDecimal.rounded] */
        @SerialName("roundAmount")
        ROUND_AMOUNT,

        /** 百分比經 [LedgerDecimal.rateFromPercent] 換成費率再換回，結果是捨入到小數 2 位的百分比 */
        @SerialName("roundPercentage")
        ROUND_PERCENTAGE,

        /** 減法，左運算元減去右運算元 */
        @SerialName("subtract")
        SUBTRACT,
    }

    /**
     * 運算的結果，寫成對照檔的 `expected`
     *
     * @property result 數值，寫成正規化的十進位字串
     */
    @Serializable
    class Expected(private val result: BigDecimal)
}
