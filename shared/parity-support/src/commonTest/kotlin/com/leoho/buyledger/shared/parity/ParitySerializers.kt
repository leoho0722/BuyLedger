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
import com.leoho.buyledger.shared.coremodel.StoredValueEnum
import com.leoho.buyledger.shared.coremodel.enumFromStoredValue
import kotlinx.serialization.KSerializer
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

/** 金額、費率與比例寫成正規化十進位字串 */
internal object DecimalSerializer : KSerializer<BigDecimal> {

    /** 以字串描述，名稱是 `parity.Decimal` */
    override val descriptor = PrimitiveSerialDescriptor("parity.Decimal", PrimitiveKind.STRING)

    /**
     * 寫成 [CanonicalDecimal.format] 的結果
     *
     * @param encoder 寫入的目的地
     * @param value 要寫入的數值
     */
    override fun serialize(encoder: Encoder, value: BigDecimal) =
        encoder.encodeString(CanonicalDecimal.format(value))

    /**
     * 讀取字串並解析成數值
     *
     * @param decoder 讀取字串的解碼器
     * @return 字串對應的 [BigDecimal]
     * @throws IllegalArgumentException 文字不是完整的十進位數字，或超過位數上限時
     */
    override fun deserialize(decoder: Decoder): BigDecimal {
        val text = decoder.decodeString()
        return requireNotNull(CanonicalDecimal.parse(text)) { "「$text」不是十進位數字" }
    }
}

/**
 * 列舉寫成保存值；讀到不認得的值時失敗，訊息含列舉名稱與讀到的值
 *
 * @param T 列舉型別
 * @param name 描述器名稱，前面加上 `parity.`
 * @property parse 把保存值轉成列舉，不認得時回傳失敗的 `Result`
 */
internal abstract class StoredValueSerializer<T : StoredValueEnum>(
    name: String,
    private val parse: (String) -> Result<T>,
) : KSerializer<T> {

    /** 以字串描述，名稱前綴為 `parity.` */
    override val descriptor = PrimitiveSerialDescriptor("parity.$name", PrimitiveKind.STRING)

    /**
     * 寫成列舉的保存值
     *
     * @param encoder 寫入的目的地
     * @param value 要寫入的列舉
     */
    override fun serialize(encoder: Encoder, value: T) = encoder.encodeString(value.storedValue)

    /**
     * 讀取保存值並轉成列舉
     *
     * @param decoder 讀取字串的解碼器
     * @return 保存值對應的列舉項目
     * @throws com.leoho.buyledger.shared.coremodel.UnknownStoredValueException 保存值不是 [T] 的任何項目時
     */
    override fun deserialize(decoder: Decoder): T = parse(decoder.decodeString()).getOrThrow()
}

/** 以保存值讀寫 [OrderStatus] */
internal object OrderStatusSerializer :
    StoredValueSerializer<OrderStatus>("OrderStatus", { enumFromStoredValue(it) })

/** 以保存值讀寫 [PaymentReceiptStatus] */
internal object PaymentReceiptStatusSerializer :
    StoredValueSerializer<PaymentReceiptStatus>("PaymentReceiptStatus", { enumFromStoredValue(it) })

/** 以保存值讀寫 [CampaignStatus] */
internal object CampaignStatusSerializer :
    StoredValueSerializer<CampaignStatus>("CampaignStatus", { enumFromStoredValue(it) })

/** 以保存值讀寫 [CustomerTier] */
internal object CustomerTierSerializer :
    StoredValueSerializer<CustomerTier>("CustomerTier", { enumFromStoredValue(it) })

/** 以保存值讀寫 [FeeCalculation] */
internal object FeeCalculationSerializer :
    StoredValueSerializer<FeeCalculation>("FeeCalculation", { enumFromStoredValue(it) })

/** 以保存值讀寫 [FeeRateBase] */
internal object FeeRateBaseSerializer :
    StoredValueSerializer<FeeRateBase>("FeeRateBase", { enumFromStoredValue(it) })

/** 以保存值讀寫 [FeeRounding] */
internal object FeeRoundingSerializer :
    StoredValueSerializer<FeeRounding>("FeeRounding", { enumFromStoredValue(it) })

/** 以保存值讀寫 [FeeEntryOrigin] */
internal object FeeEntryOriginSerializer :
    StoredValueSerializer<FeeEntryOrigin>("FeeEntryOrigin", { enumFromStoredValue(it) })
