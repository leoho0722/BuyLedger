package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.RawValueEnum
import com.leoho.buyledger.shared.coremodel.enumFromRawValue
import kotlinx.serialization.KSerializer
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

/** 金額、費率與比例寫成正規化十進位字串 */
internal object DecimalSerializer : KSerializer<BigDecimal> {

    override val descriptor = PrimitiveSerialDescriptor("parity.Decimal", PrimitiveKind.STRING)

    override fun serialize(encoder: Encoder, value: BigDecimal) =
        encoder.encodeString(CanonicalDecimal.format(value))

    override fun deserialize(decoder: Decoder): BigDecimal {
        val text = decoder.decodeString()
        return requireNotNull(CanonicalDecimal.parse(text)) { "「$text」不是十進位數字" }
    }
}

/** 列舉寫成保存值；讀到不認得的值時失敗，訊息含列舉名稱與讀到的值 */
internal abstract class RawValueSerializer<T : RawValueEnum>(
    name: String,
    private val parse: (String) -> Result<T>,
) : KSerializer<T> {

    override val descriptor = PrimitiveSerialDescriptor("parity.$name", PrimitiveKind.STRING)

    override fun serialize(encoder: Encoder, value: T) = encoder.encodeString(value.rawValue)

    override fun deserialize(decoder: Decoder): T = parse(decoder.decodeString()).getOrThrow()
}

internal object OrderStatusSerializer :
    RawValueSerializer<OrderStatus>("OrderStatus", { enumFromRawValue(it) })

internal object PaymentReceiptStatusSerializer :
    RawValueSerializer<PaymentReceiptStatus>("PaymentReceiptStatus", { enumFromRawValue(it) })

internal object CampaignStatusSerializer :
    RawValueSerializer<CampaignStatus>("CampaignStatus", { enumFromRawValue(it) })

internal object CustomerTierSerializer :
    RawValueSerializer<CustomerTier>("CustomerTier", { enumFromRawValue(it) })

internal object FeeCalculationSerializer :
    RawValueSerializer<FeeCalculation>("FeeCalculation", { enumFromRawValue(it) })

internal object FeeRateBaseSerializer :
    RawValueSerializer<FeeRateBase>("FeeRateBase", { enumFromRawValue(it) })

internal object FeeRoundingSerializer :
    RawValueSerializer<FeeRounding>("FeeRounding", { enumFromRawValue(it) })

internal object FeeEntryOriginSerializer :
    RawValueSerializer<FeeEntryOrigin>("FeeEntryOrigin", { enumFromRawValue(it) })
