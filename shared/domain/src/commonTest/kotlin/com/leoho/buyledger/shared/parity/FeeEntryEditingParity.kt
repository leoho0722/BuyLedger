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

    @Serializable
    enum class Action {
        @SerialName("clampToValidRange") CLAMP_TO_VALID_RANGE,
        @SerialName("combine") COMBINE,
        @SerialName("replaceWithPercentage") REPLACE_WITH_PERCENTAGE,
        @SerialName("roundAmount") ROUND_AMOUNT,
    }

    @Serializable
    class Bases(private val foreignCardPayment: BigDecimal, private val chargedAmount: BigDecimal) {
        fun toFeeBaseAmounts() = FeeBaseAmounts(foreignCardPayment, chargedAmount)
    }

    @Serializable
    class Expected(private val amount: BigDecimal?, private val entry: ParityFeeEntry?)
}
