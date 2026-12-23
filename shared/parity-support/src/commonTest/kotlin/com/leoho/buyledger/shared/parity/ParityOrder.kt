@file:UseSerializers(
    CustomerTierSerializer::class,
    DecimalSerializer::class,
    FeeCalculationSerializer::class,
    FeeEntryOriginSerializer::class,
    FeeRateBaseSerializer::class,
    FeeRoundingSerializer::class,
    OrderStatusSerializer::class,
    PaymentReceiptStatusSerializer::class,
)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 訂單在對照檔的形式，欄位意義見 [LedgerOrder] */
@Serializable
internal class ParityOrder(
    private val id: String,
    private val customer: Customer,
    private val status: OrderStatus,
    private val currency: String,
    private val dateEpochMillis: Long,
    private val items: List<Item>,
    private val itemCost: BigDecimal,
    private val domesticShipping: BigDecimal,
    private val internationalShipping: BigDecimal,
    private val foreignDomesticShipping: BigDecimal,
    private val chargedAmount: BigDecimal,
    private val cardlessDeductionAmount: BigDecimal,
    private val cardlessSupplementAmount: BigDecimal,
    private val orderSource: String,
    private val categories: List<String>,
    private val paymentMethod: String,
    private val notes: String,
    private val reconciliationStatus: String,
    private val campaignNames: List<String>,
    private val paymentReceiptStatus: PaymentReceiptStatus,
    private val photos: List<String>,
    @SerialName("mergedSourceIDs") private val mergedSourceIds: List<String>,
    private val feeEntries: List<ParityFeeEntry>,
) {

    constructor(order: LedgerOrder) : this(
        id = order.id,
        customer = Customer(order.customer.name, order.customer.initials, order.customer.tier),
        status = order.status,
        currency = order.currency.rawValue,
        dateEpochMillis = order.date.toEpochMilliseconds(),
        items = order.items.map { Item(it.name, it.quantity, it.unitPrice) },
        itemCost = order.itemCost,
        domesticShipping = order.domesticShipping,
        internationalShipping = order.internationalShipping,
        foreignDomesticShipping = order.foreignDomesticShipping,
        chargedAmount = order.chargedAmount,
        cardlessDeductionAmount = order.cardlessDeductionAmount,
        cardlessSupplementAmount = order.cardlessSupplementAmount,
        orderSource = order.orderSource,
        categories = order.categories,
        paymentMethod = order.paymentMethod,
        notes = order.notes,
        reconciliationStatus = order.reconciliationStatus,
        campaignNames = order.campaignNames,
        paymentReceiptStatus = order.paymentReceiptStatus,
        photos = order.photos.map(PhotoRef::sha256),
        mergedSourceIds = order.mergedSourceIds,
        feeEntries = order.feeEntries.map(::ParityFeeEntry),
    )

    /** 轉成公式使用的訂單；照片只比順序，所以把對照檔的內容當作雜湊，商品識別碼不影響結果，以順序代替 */
    fun toLedgerOrder() = LedgerOrder(
        id = id,
        customer = LedgerCustomer(name = customer.name, initials = customer.initials, tier = customer.tier),
        status = status,
        currency = CurrencyCode(currency),
        date = Instant.fromEpochMilliseconds(dateEpochMillis),
        items = items.mapIndexed { index, item ->
            LedgerOrderItem(id = "$index", name = item.name, quantity = item.quantity, unitPrice = item.unitPrice)
        },
        itemCost = itemCost,
        domesticShipping = domesticShipping,
        internationalShipping = internationalShipping,
        foreignDomesticShipping = foreignDomesticShipping,
        chargedAmount = chargedAmount,
        cardlessDeductionAmount = cardlessDeductionAmount,
        cardlessSupplementAmount = cardlessSupplementAmount,
        orderSource = orderSource,
        categories = categories,
        paymentMethod = paymentMethod,
        notes = notes,
        reconciliationStatus = reconciliationStatus,
        campaignNames = campaignNames,
        paymentReceiptStatus = paymentReceiptStatus,
        photos = photos.map { PhotoRef(sha256 = it, byteCount = it.length.toLong()) },
        mergedSourceIds = mergedSourceIds,
        feeEntries = feeEntries.map(ParityFeeEntry::toOrderFeeEntry),
    )

    @Serializable
    class Customer(val name: String, val initials: String, val tier: CustomerTier)

    @Serializable
    class Item(val name: String, val quantity: Int, val unitPrice: BigDecimal)
}

/** 訂單的一筆費用在對照檔的形式，欄位意義見 [OrderFeeEntry] */
@Serializable
internal class ParityFeeEntry(
    private val name: String,
    private val calculation: FeeCalculation,
    private val rateBase: FeeRateBase,
    private val rounding: FeeRounding,
    private val value: BigDecimal,
    private val origin: FeeEntryOrigin,
) {

    constructor(entry: OrderFeeEntry) : this(
        name = entry.name,
        calculation = entry.calculation,
        rateBase = entry.rateBase,
        rounding = entry.rounding,
        value = entry.value,
        origin = entry.origin,
    )

    fun toOrderFeeEntry() = OrderFeeEntry(
        name = name,
        calculation = calculation,
        rateBase = rateBase,
        rounding = rounding,
        value = value,
        origin = origin,
    )
}
