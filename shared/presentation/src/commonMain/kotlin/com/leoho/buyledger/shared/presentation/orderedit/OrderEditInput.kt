package com.leoho.buyledger.shared.presentation.orderedit

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.domain.inputValue
import kotlin.time.Instant

/** 畫面上還沒打完的十進位數字，例如 `-`、`1.` */
private val partialDecimalPattern = Regex("-?[0-9]*(\\.[0-9]*)?")

/** 完整的十進位數字 */
private val completeDecimalPattern = Regex("-?[0-9]+(\\.[0-9]+)?")

/** 小數點前還沒有數字的開頭，例如 `.5`、`-.5` */
private val missingIntegerPattern = Regex("^(-?)\\.")

/** 畫面上還沒打完的整數 */
private val partialIntegerPattern = Regex("[0-9]*")

/** 商品數量的範圍，和表單的步進器相同 */
private val quantityRange = 1..999

/**
 * 數值欄的輸入
 *
 * @property text 使用者輸入的文字
 * @property value 讀得出的值；[text] 還不是完整數字時是上一次讀得出的值
 */
internal data class NumberInput(val text: String, val value: BigDecimal) {

    /**
     * 換成使用者輸入的文字
     *
     * 小數點的前後還沒有數字時讀成整數或零點幾，刪到剩下 `12.` 時數值才會是 12
     *
     * @param input 畫面上的文字
     * @return 更新後的輸入；不是十進位數字的一部分，或超過位數上限時不變
     */
    fun typing(input: String): NumberInput {
        if (!partialDecimalPattern.matches(input)) return this
        val number = input.removeSuffix(".").replace(missingIntegerPattern, "$10.")
        val parsed = CanonicalDecimal.parse(number)
        if (parsed == null && completeDecimalPattern.matches(number)) return this
        return NumberInput(input, parsed ?: value)
    }
}

/**
 * 由保存的數值建立輸入
 *
 * @param value 數值
 * @return 文字是正規化寫法的輸入
 */
internal fun numberInput(value: BigDecimal): NumberInput = NumberInput(CanonicalDecimal.format(value), value)

/**
 * 商品數量的輸入
 *
 * @property text 使用者輸入的文字
 * @property value 讀得出的數量
 */
internal data class QuantityInput(val text: String, val value: Int) {

    /**
     * 換成使用者輸入的文字
     *
     * @param input 畫面上的文字
     * @return 更新後的輸入，數量限制在 1 到 999，超出時文字改成限制後的值；不是整數的一部分時不變
     */
    fun typing(input: String): QuantityInput {
        if (!partialIntegerPattern.matches(input)) return this
        if (input.isEmpty()) return copy(text = input)
        val parsed = input.toIntOrNull() ?: return this
        val clamped = parsed.coerceIn(quantityRange)
        return QuantityInput(if (clamped == parsed) input else clamped.toString(), clamped)
    }
}

/**
 * 一筆商品的輸入
 *
 * @property id 商品編號
 * @property name 商品名稱
 * @property quantity 數量
 * @property unitPrice 單價，訂單幣別
 */
internal data class ItemInput(
    val id: String,
    val name: String,
    val quantity: QuantityInput,
    val unitPrice: NumberInput,
)

/**
 * 一筆費用的輸入
 *
 * @property entry 費用目前的設定與數值
 * @property text 數值欄的文字
 */
internal data class FeeInput(val entry: OrderFeeEntry, val text: String)

/**
 * 由費用建立輸入
 *
 * @param entry 費用
 * @return 文字是數值欄正規化寫法的輸入
 */
internal fun feeInput(entry: OrderFeeEntry): FeeInput = FeeInput(entry, CanonicalDecimal.format(entry.inputValue))

/**
 * 使用者在表單上的輸入
 *
 * @property customerName 客戶名稱
 * @property orderSource 訂單來源
 * @property categories 商品類別
 * @property status 訂單狀態
 * @property currency 商品幣別
 * @property date 訂單日期，精確到毫秒
 * @property paymentMethod 付款方式
 * @property reconciliationStatus 對帳狀態
 * @property campaignNames 所屬開團
 * @property paymentReceiptStatus 收款進度
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 來源國的當地運費
 * @property chargedAmount 收款金額
 * @property cardlessDeductionAmount 無卡折抵
 * @property cardlessSupplementAmount 無卡補款
 * @property items 商品明細
 * @property fees 費用
 * @property notes 備註
 * @property photos 照片參照
 */
internal data class OrderEditInput(
    val customerName: String,
    val orderSource: String,
    val categories: List<String>,
    val status: OrderStatus,
    val currency: CurrencyCode,
    val date: Instant,
    val paymentMethod: String,
    val reconciliationStatus: String,
    val campaignNames: List<String>,
    val paymentReceiptStatus: PaymentReceiptStatus,
    val itemCost: NumberInput,
    val domesticShipping: NumberInput,
    val internationalShipping: NumberInput,
    val foreignDomesticShipping: NumberInput,
    val chargedAmount: NumberInput,
    val cardlessDeductionAmount: NumberInput,
    val cardlessSupplementAmount: NumberInput,
    val items: List<ItemInput>,
    val fees: List<FeeInput>,
    val notes: String,
    val photos: List<OrderEditPhoto>,
) {

    /** 暫存目錄裡的照片路徑 */
    val stagedPaths: List<String>
        get() = photos.filterIsInstance<OrderEditPhoto.Staged>().map { it.path }

    /** 費用清單 */
    val feeEntries: List<OrderFeeEntry>
        get() = fees.map { it.entry }

    /**
     * 換成新的費用清單，沒有改變的費用保留原本輸入的文字
     *
     * @param entries 新的費用清單
     * @return 更新後的輸入
     */
    fun withFeeEntries(entries: List<OrderFeeEntry>): OrderEditInput {
        val previous = fees.associateBy { it.entry }
        return copy(fees = entries.map { previous[it] ?: feeInput(it) })
    }

    /**
     * 只留下數值，去掉輸入的文字與照片，用來判斷內容有沒有改過
     *
     * @return 文字清空、沒有照片的輸入
     */
    fun comparableValues(): OrderEditInput = copy(
        itemCost = itemCost.copy(text = ""),
        domesticShipping = domesticShipping.copy(text = ""),
        internationalShipping = internationalShipping.copy(text = ""),
        foreignDomesticShipping = foreignDomesticShipping.copy(text = ""),
        chargedAmount = chargedAmount.copy(text = ""),
        cardlessDeductionAmount = cardlessDeductionAmount.copy(text = ""),
        cardlessSupplementAmount = cardlessSupplementAmount.copy(text = ""),
        items = items.map {
            it.copy(quantity = it.quantity.copy(text = ""), unitPrice = it.unitPrice.copy(text = ""))
        },
        fees = fees.map { it.copy(text = "") },
        photos = emptyList(),
    )
}

/**
 * 由訂單建立表單的輸入
 *
 * @param photos 訂單的照片參照
 * @return 和訂單內容相同的輸入
 */
internal fun LedgerOrder.toEditInput(photos: List<PhotoRef>): OrderEditInput = OrderEditInput(
    customerName = customer.name,
    orderSource = orderSource,
    categories = categories,
    status = status,
    currency = currency,
    date = date,
    paymentMethod = paymentMethod,
    reconciliationStatus = reconciliationStatus,
    campaignNames = campaignNames,
    paymentReceiptStatus = paymentReceiptStatus,
    itemCost = numberInput(itemCost),
    domesticShipping = numberInput(domesticShipping),
    internationalShipping = numberInput(internationalShipping),
    foreignDomesticShipping = numberInput(foreignDomesticShipping),
    chargedAmount = numberInput(chargedAmount),
    cardlessDeductionAmount = numberInput(cardlessDeductionAmount),
    cardlessSupplementAmount = numberInput(cardlessSupplementAmount),
    items = items.map {
        ItemInput(
            id = it.id,
            name = it.name,
            quantity = QuantityInput(it.quantity.toString(), it.quantity),
            unitPrice = numberInput(it.unitPrice),
        )
    },
    fees = feeEntries.map(::feeInput),
    notes = notes,
    photos = savedPhotos(photos),
)

/**
 * 由保存的照片參照建立表單上的照片
 *
 * @param refs 依顯示順序的照片參照
 * @return 識別值不重複的照片；同一張照片出現兩次時後面的識別值加上序號
 */
internal fun savedPhotos(refs: List<PhotoRef>): List<OrderEditPhoto.Saved> {
    val seen = mutableMapOf<String, Int>()
    return refs.map { ref ->
        val count = (seen[ref.sha256] ?: 0) + 1
        seen[ref.sha256] = count
        val id = if (count == 1) ref.sha256 else "${ref.sha256}#$count"
        OrderEditPhoto.Saved(id = id, sha256 = ref.sha256, byteCount = ref.byteCount)
    }
}
