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

    @Serializable
    class Input(
        val operation: Operation,
        val lhs: BigDecimal,
        private val rhs: BigDecimal?,
        val rounding: FeeRounding?,
    ) {
        val requiredRhs: BigDecimal
            get() = requireNotNull(rhs)
    }

    @Serializable
    enum class Operation {
        @SerialName("add") ADD,
        @SerialName("divideToTenPlaces") DIVIDE_TO_TEN_PLACES,
        @SerialName("multiply") MULTIPLY,
        @SerialName("roundAmount") ROUND_AMOUNT,
        @SerialName("roundPercentage") ROUND_PERCENTAGE,
        @SerialName("subtract") SUBTRACT,
    }

    @Serializable
    class Expected(private val result: BigDecimal)
}
