@file:UseSerializers(
    DecimalSerializer::class,
    FeeCalculationSerializer::class,
    FeeRateBaseSerializer::class,
    FeeRoundingSerializer::class,
)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.data.sha256
import kotlin.io.encoding.Base64
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 整個帳本在對照檔的形式；各清單的順序就是寫入資料庫的順序 */
@Serializable
internal class ParityDataset(
    private val categories: List<String>,
    private val paymentMethods: List<PaymentMethod>,
    private val orderSources: List<OrderSource>,
    private val reconciliationStatuses: List<String>,
    private val feeItems: List<FeeItem>,
    private val campaigns: List<ParityCampaign>,
    private val reminderLinks: List<ReminderLink>,
    private val orders: List<ParityOrder>,
) {

    /** 對照檔的 [ParityOrder.toLedgerOrder] 把照片的 Base64 放在雜湊的位置，這裡換成照片的內容 */
    private val ordersWithPhotos: List<Pair<LedgerOrder, List<ByteArray>>>
        get() = orders.map { it.toLedgerOrder() }.map { order -> order to order.photos.map { Base64.decode(it.sha256) } }

    /** 每張照片的內容，以雜湊為鍵 */
    val photoContents: Map<String, ByteArray>
        get() = ordersWithPhotos.flatMap { it.second }.associateBy(::sha256)

    /** 依清單的順序寫入 [database]；照片檔由呼叫端放好 */
    fun insertInto(database: LedgerDatabase) {
        val lookups = LookupRecords(database)
        categories.forEach(lookups::insertCategory)
        paymentMethods.forEach { lookups.insert(it.toPaymentMethodInfo()) }
        orderSources.forEach { lookups.insert(it.toOrderSourceInfo()) }
        reconciliationStatuses.forEach(lookups::insertReconciliationStatus)
        feeItems.forEach { lookups.insert(it.toFeeItemInfo()) }

        val campaignRecords = CampaignRecords(database)
        campaigns.forEach { campaignRecords.insert(it.toCampaign()) }
        reminderLinks.forEach { campaignRecords.insert(it.toCampaignReminderLink()) }

        val orderRecords = OrderRecords(database)
        ordersWithPhotos.forEach { (order, photos) ->
            orderRecords.insert(order.copy(photos = photos.map { PhotoRef(sha256(it), it.size.toLong()) }))
        }
    }

    @Serializable
    class PaymentMethod(
        private val name: String,
        private val isCardless: Boolean,
        private val isBankTransfer: Boolean,
    ) {
        fun toPaymentMethodInfo() = PaymentMethodInfo(name, PaymentMethodFlags(isCardless, isBankTransfer))
    }

    @Serializable
    class FeeValue(private val feeItemName: String, private val value: BigDecimal) {
        fun toFeeItemValue() = FeeItemValue(feeItemName, value)
    }

    @Serializable
    class AcceptedMethod(private val paymentMethodName: String, private val fees: List<FeeValue>) {
        fun toAcceptedPaymentMethod() = AcceptedPaymentMethod(paymentMethodName, fees.map(FeeValue::toFeeItemValue))
    }

    @Serializable
    class OrderSource(
        private val name: String,
        private val fees: List<FeeValue>,
        private val acceptedPaymentMethods: List<AcceptedMethod>,
    ) {
        fun toOrderSourceInfo() = OrderSourceInfo(
            name = name,
            fees = fees.map(FeeValue::toFeeItemValue),
            acceptedPaymentMethods = acceptedPaymentMethods.map(AcceptedMethod::toAcceptedPaymentMethod),
        )
    }

    @Serializable
    class FeeItem(
        private val name: String,
        private val calculation: FeeCalculation,
        private val rateBase: FeeRateBase,
        private val rounding: FeeRounding,
        private val defaultValue: BigDecimal,
        private val appliesToNewOrders: Boolean,
    ) {
        fun toFeeItemInfo() = FeeItemInfo(name, calculation, rateBase, rounding, defaultValue, appliesToNewOrders)
    }

    @Serializable
    class ReminderLink(
        @SerialName("campaignID") private val campaignId: String,
        private val eventIdentifier: String,
        private val reminderTimestampEpochMillis: Long,
    ) {
        fun toCampaignReminderLink() = CampaignReminderLink(
            campaignId = campaignId,
            eventIdentifier = eventIdentifier,
            reminderTimestamp = Instant.fromEpochMilliseconds(reminderTimestampEpochMillis),
        )
    }
}
