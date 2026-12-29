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
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlin.io.encoding.Base64
import kotlin.time.Instant

/**
 * 整個帳本在對照檔的形式；各清單的順序就是寫入資料庫的順序
 *
 * @property categories 商品類別的名稱
 * @property paymentMethods 付款方式主檔
 * @property orderSources 訂單來源主檔
 * @property reconciliationStatuses 對帳狀態的名稱
 * @property feeItems 費用項目主檔
 * @property campaigns 開團
 * @property reminderLinks 開團的行事曆提醒
 * @property orders 訂單
 */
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
        get() = orders.map { it.toLedgerOrder() }.map { order ->
            order to order.photos.map { Base64.decode(it.sha256) }
        }

    /** 每張照片的內容，以雜湊為鍵 */
    val photoContents: Map<String, ByteArray>
        get() = ordersWithPhotos.flatMap { it.second }.associateBy(::sha256)

    /**
     * 依清單的順序寫入 [database]；照片檔由呼叫端放好
     *
     * @param database 寫入的資料庫
     */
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

    /**
     * 付款方式主檔的一筆
     *
     * @property name 付款方式名稱
     * @property isCardless 是否為無卡付款
     * @property isBankTransfer 是否為銀行匯款
     */
    @Serializable
    class PaymentMethod(
        private val name: String,
        private val isCardless: Boolean,
        private val isBankTransfer: Boolean,
    ) {
        /**
         * 轉成 [PaymentMethodInfo]
         *
         * @return 名稱相同、分類由 [isCardless] 與 [isBankTransfer] 組成的付款方式主檔
         */
        fun toPaymentMethodInfo() = PaymentMethodInfo(name, PaymentMethodFlags(isCardless, isBankTransfer))
    }

    /**
     * 訂單來源或付款方式替一個費用項目設定的數值
     *
     * @property feeItemName 費用項目名稱
     * @property value 數值，比例存小數，固定金額存新台幣金額
     */
    @Serializable
    class FeeValue(private val feeItemName: String, private val value: BigDecimal) {
        /**
         * 轉成 [FeeItemValue]
         *
         * @return 名稱與數值相同的 [FeeItemValue]
         */
        fun toFeeItemValue() = FeeItemValue(feeItemName, value)
    }

    /**
     * 訂單來源接受的一種付款方式
     *
     * @property paymentMethodName 付款方式名稱
     * @property fees 選擇這個付款方式時帶入的費用
     */
    @Serializable
    class AcceptedMethod(private val paymentMethodName: String, private val fees: List<FeeValue>) {
        /**
         * 轉成 [AcceptedPaymentMethod]
         *
         * @return 名稱相同的 [AcceptedPaymentMethod]，費用轉成 [FeeItemValue]
         */
        fun toAcceptedPaymentMethod() = AcceptedPaymentMethod(paymentMethodName, fees.map(FeeValue::toFeeItemValue))
    }

    /**
     * 訂單來源主檔的一筆
     *
     * @property name 訂單來源名稱
     * @property fees 選擇這個來源時帶入的費用
     * @property acceptedPaymentMethods 這個來源接受的付款方式
     */
    @Serializable
    class OrderSource(
        private val name: String,
        private val fees: List<FeeValue>,
        private val acceptedPaymentMethods: List<AcceptedMethod>,
    ) {
        /**
         * 轉成 [OrderSourceInfo]
         *
         * @return 名稱相同的 [OrderSourceInfo]，費用與接受的付款方式轉成對應的型別
         */
        fun toOrderSourceInfo() = OrderSourceInfo(
            name = name,
            fees = fees.map(FeeValue::toFeeItemValue),
            acceptedPaymentMethods = acceptedPaymentMethods.map(AcceptedMethod::toAcceptedPaymentMethod),
        )
    }

    /**
     * 費用項目主檔的一筆
     *
     * @property name 費用項目名稱
     * @property calculation 計算方式
     * @property rateBase 比例基準，固定金額時不使用
     * @property rounding 尾數處理方式
     * @property defaultValue 預設值，比例存小數，固定金額存新台幣金額
     * @property appliesToNewOrders 新訂單是否自動帶入
     */
    @Serializable
    class FeeItem(
        private val name: String,
        private val calculation: FeeCalculation,
        private val rateBase: FeeRateBase,
        private val rounding: FeeRounding,
        private val defaultValue: BigDecimal,
        private val appliesToNewOrders: Boolean,
    ) {
        /**
         * 轉成 [FeeItemInfo]
         *
         * @return 內容相同的 [FeeItemInfo]
         */
        fun toFeeItemInfo() = FeeItemInfo(name, calculation, rateBase, rounding, defaultValue, appliesToNewOrders)
    }

    /**
     * 開團在系統行事曆的提醒
     *
     * @property campaignId 開團的識別碼，對照檔中的鍵為 `campaignID`
     * @property eventIdentifier 行事曆事件的識別碼
     * @property reminderTimestampEpochMillis 提醒時間，自 Unix 紀元起的毫秒數
     */
    @Serializable
    class ReminderLink(
        @SerialName("campaignID") private val campaignId: String,
        private val eventIdentifier: String,
        private val reminderTimestampEpochMillis: Long,
    ) {
        /**
         * 轉成 [CampaignReminderLink]
         *
         * @return 內容相同的 [CampaignReminderLink]，提醒時間由毫秒數轉成 [Instant]
         */
        fun toCampaignReminderLink() = CampaignReminderLink(
            campaignId = campaignId,
            eventIdentifier = eventIdentifier,
            reminderTimestamp = Instant.fromEpochMilliseconds(reminderTimestampEpochMillis),
        )
    }
}
