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
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlin.time.Instant

/**
 * 訂單在對照檔的形式，欄位意義見 [LedgerOrder]
 *
 * 列舉寫成保存值，金額寫成正規化十進位字串，日期寫成 Unix 紀元起算的毫秒數
 *
 * @property id 訂單編號；合併後還沒儲存的訂單為空字串
 * @property customer 客戶資料
 * @property status 訂單狀態
 * @property currency 商品幣別的代碼，例如 `TWD`
 * @property dateEpochMillis 訂單日期
 * @property items 商品項目
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 商品來源國的當地運費
 * @property chargedAmount 向客戶收取的金額
 * @property cardlessDeductionAmount 無卡付款的折抵金額
 * @property cardlessSupplementAmount 無卡付款的補款金額
 * @property orderSource 訂單來源名稱
 * @property categories 商品類別名稱
 * @property paymentMethod 付款方式名稱
 * @property notes 備註；沒有時為空字串
 * @property reconciliationStatus 對帳狀態；不需要對帳時為空字串
 * @property campaignNames 所屬的開團名稱；散單為空清單
 * @property paymentReceiptStatus 收款進度
 * @property photos 照片內容的 Base64 字串，依訂單上的順序
 * @property mergedSourceIds 合併前的訂單編號；不是合併產生的訂單為空清單，對照檔中的鍵是 `mergedSourceIDs`
 * @property feeEntries 費用清單，同一張訂單的費用名稱不重複
 */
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

    /**
     * 把訂單轉成對照檔的形式
     *
     * 照片直接寫出 [PhotoRef.sha256]，所以只適用於由 [toLedgerOrder] 轉出的訂單 (那裡的 sha256 是對照檔的 Base64)；
     * 其他來源的訂單寫出的是實際的雜湊，與對照檔對不上；商品項目不保留識別碼
     *
     * @param order 要轉換的訂單
     */
    constructor(order: LedgerOrder) : this(
        id = order.id,
        customer = Customer(order.customer.name, order.customer.initials, order.customer.tier),
        status = order.status,
        currency = order.currency.storedValue,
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

    /**
     * 轉成公式使用的訂單
     *
     * 照片只比順序，所以把對照檔的內容當作雜湊，商品識別碼不影響結果，以順序代替
     *
     * @return 依對照檔建立的 [LedgerOrder]；照片的 [PhotoRef.sha256] 是 Base64 字串，[PhotoRef.byteCount] 是它的長度，
     *     兩者都不是照片真正的雜湊與大小
     */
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

    /**
     * 訂單中的客戶在對照檔的形式，欄位意義見 [LedgerCustomer]
     *
     * @property name 客戶名稱
     * @property initials 顯示在頭像上的姓名縮寫
     * @property tier 客戶分級
     */
    @Serializable
    class Customer(
        val name: String,
        val initials: String,
        val tier: CustomerTier,
    )

    /**
     * 訂單中的商品項目在對照檔的形式，欄位意義見 [LedgerOrderItem]
     *
     * 沒有識別碼，轉成 [LedgerOrder] 時以順序當作識別碼
     *
     * @property name 商品名稱
     * @property quantity 商品數量
     * @property unitPrice 商品單價，以訂單的幣別計
     */
    @Serializable
    class Item(
        val name: String,
        val quantity: Int,
        val unitPrice: BigDecimal,
    )
}

/**
 * 訂單的一筆費用在對照檔的形式，欄位意義見 [OrderFeeEntry]
 *
 * 列舉寫成保存值，金額寫成正規化十進位字串
 *
 * @property name 費用名稱
 * @property calculation 計算方式
 * @property rateBase 比例基準；固定金額時不使用
 * @property rounding 尾數處理方式
 * @property value 比例存小數 (5% 是 0.05)，固定金額存新台幣金額
 * @property origin 費用來源
 */
@Serializable
internal class ParityFeeEntry(
    private val name: String,
    private val calculation: FeeCalculation,
    private val rateBase: FeeRateBase,
    private val rounding: FeeRounding,
    private val value: BigDecimal,
    private val origin: FeeEntryOrigin,
) {

    /**
     * 由訂單的費用建立，欄位原樣複製
     *
     * @param entry 要複製的費用
     */
    constructor(entry: OrderFeeEntry) : this(
        name = entry.name,
        calculation = entry.calculation,
        rateBase = entry.rateBase,
        rounding = entry.rounding,
        value = entry.value,
        origin = entry.origin,
    )

    /**
     * 轉成公式使用的費用
     *
     * @return 欄位相同的 [OrderFeeEntry]
     */
    fun toOrderFeeEntry() = OrderFeeEntry(
        name = name,
        calculation = calculation,
        rateBase = rateBase,
        rounding = rounding,
        value = value,
        origin = origin,
    )
}
