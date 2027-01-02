package com.leoho.buyledger.shared.presentation.orderedit

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.domain.applyingPaymentMethodFlags
import com.leoho.buyledger.shared.domain.clampedToValidRange

/** 新訂單沒有填客戶名稱時保存的名稱 */
private const val DEFAULT_CUSTOMER_NAME = "未命名客戶"

/** 新訂單沒有選訂單來源時保存的名稱 */
private const val DEFAULT_ORDER_SOURCE = "未指定"

/** 新訂單沒有選類別時保存的名稱 */
private const val DEFAULT_CATEGORY = "未分類"

/** 客戶縮寫取名稱開頭的字數 */
private const val INITIALS_LENGTH = 2

/** 要執行的寫入 */
internal sealed interface OrderSaveRequest {

    /**
     * 新增訂單
     *
     * @property input 訂單與照片
     */
    data class Create(val input: OrderInput) : OrderSaveRequest

    /**
     * 更新訂單，照片維持原樣
     *
     * @property input 訂單與照片
     * @property base 開啟表單時讀到的訂單
     */
    data class Update(val input: OrderInput, val base: LedgerOrder) : OrderSaveRequest

    /**
     * 更新訂單並取代照片
     *
     * @property input 訂單與照片
     * @property base 開啟表單時讀到的訂單
     * @property basePhotoHashes 開啟表單時讀到的照片雜湊
     */
    data class UpdateWithPhotos(
        val input: OrderInput,
        val base: LedgerOrder,
        val basePhotoHashes: List<String>,
    ) : OrderSaveRequest

    /**
     * 新增合併後的訂單
     *
     * @property input 訂單與照片
     * @property sources 計算草稿時讀到的來源訂單
     */
    data class Merge(val input: OrderInput, val sources: List<LedgerOrder>) : OrderSaveRequest
}

/** 客戶名稱、訂單來源與至少一個類別都不是空白 */
internal val OrderEditSession.hasRequiredFields: Boolean
    get() = input.customerName.trimmedWhitespace().isNotEmpty() &&
        input.orderSource.trimmedWhitespace().isNotEmpty() &&
        input.categories.any { it.trimmedWhitespace().isNotEmpty() }

/** 是否有還沒儲存的修改 */
internal val OrderEditSession.isDirty: Boolean
    get() = input.comparableValues() != initial.comparableValues() || hasEditedPhotos

/**
 * 查詢目前付款方式的分類
 *
 * 編輯途中主檔可能刪除付款方式或改名，這時沿用上一次已知的分類，存檔才不會清掉折抵、補款與對帳狀態
 *
 * @param catalog 目前的主檔
 * @return 付款方式的分類；沒有選付款方式，或主檔從來沒有過這個付款方式時兩種都是 `false`
 */
internal fun OrderEditSession.paymentFlags(catalog: LookupCatalog): PaymentMethodFlags {
    val key = nameKey(input.paymentMethod.trimmedWhitespace())
    val method = catalog.paymentMethodInfo(key) ?: knownPaymentMethod?.takeIf { nameKey(it.name) == key }
    return method?.flags ?: PaymentMethodFlags(isCardless = false, isBankTransfer = false)
}

/**
 * 主檔有目前的付款方式時記下它的分類，主檔之後刪除或改名時由 [paymentFlags] 沿用
 *
 * @param catalog 目前的主檔
 * @return 更新後的內容；主檔沒有這個付款方式，或分類沒有改變時是原本的內容
 */
internal fun OrderEditSession.rememberingPaymentMethod(catalog: LookupCatalog): OrderEditSession {
    val method = catalog.paymentMethodInfo(nameKey(input.paymentMethod.trimmedWhitespace()))
    return if (method == null || method == knownPaymentMethod) this else copy(knownPaymentMethod = method)
}

/**
 * 在主檔裡找付款方式
 *
 * @param key 付款方式名稱的比對鍵
 * @return 第一筆同名的付款方式；沒有時為 `null`
 */
private fun LookupCatalog.paymentMethodInfo(key: String): PaymentMethodInfo? =
    paymentMethods.firstOrNull { nameKey(it.name) == key }

/**
 * 判斷無卡折抵是否超過收款金額
 *
 * @param flags 目前付款方式的分類
 * @return 無卡付款而且折抵大於收款金額 (負數當作 0) 時是 `true`
 */
internal fun OrderEditSession.isDeductionExceeded(flags: PaymentMethodFlags): Boolean =
    flags.isCardless && input.cardlessDeductionAmount.value > input.chargedAmount.value.atLeastZero()

/**
 * 判斷目前的內容能不能儲存
 *
 * @param catalog 目前的主檔
 * @return 必填欄位都有、折抵沒有超過收款金額，而且不需要重新選付款方式時是 `true`
 */
internal fun OrderEditSession.canSave(catalog: LookupCatalog): Boolean =
    hasRequiredFields && !isDeductionExceeded(paymentFlags(catalog)) && !needsPaymentMethodSelection

/**
 * 決定要執行的寫入
 *
 * @param catalog 目前的主檔
 * @return 依儲存方式與照片是否改過決定的寫入
 */
internal fun OrderEditSession.saveRequest(catalog: LookupCatalog): OrderSaveRequest {
    val photos = input.photos.map { photo ->
        when (photo) {
            is OrderEditPhoto.Saved -> PhotoInput.Stored(photo.sha256)
            is OrderEditPhoto.Staged -> PhotoInput.Staged(photo.path)
        }
    }
    val orderInput = OrderInput(orderToSave(catalog), photos)
    return when (mode) {
        is OrderEditMode.New -> OrderSaveRequest.Create(orderInput)

        is OrderEditMode.Existing ->
            if (input.photoKeys() == initial.photoKeys()) {
                OrderSaveRequest.Update(orderInput, mode.base)
            } else {
                OrderSaveRequest.UpdateWithPhotos(orderInput, mode.base, mode.basePhotoHashes)
            }

        is OrderEditMode.Merge -> OrderSaveRequest.Merge(orderInput, mode.sources)
    }
}

/**
 * 把表單的輸入整理成要保存的訂單
 *
 * 名稱去掉頭尾空白與重複、金額不小於 0、費用限制在有效範圍，再依付款方式的分類整理付款欄位；
 * 編輯時空白的客戶名稱、訂單來源、類別與付款方式沿用原訂單的值
 *
 * @param catalog 目前的主檔
 * @return 要保存的訂單，不含照片
 */
internal fun OrderEditSession.orderToSave(catalog: LookupCatalog): LedgerOrder {
    val name = input.customerName.trimmedWhitespace()
    val source = input.orderSource.trimmedWhitespace()
    val categories = input.categories.normalizedNames()
    val paymentMethod = input.paymentMethod.trimmedWhitespace()

    val order = when (mode) {
        is OrderEditMode.Existing -> {
            val base = mode.base
            base.applying(input).copy(
                customer = base.customer.copy(name = name.ifEmpty { base.customer.name }),
                orderSource = source.ifEmpty { base.orderSource },
                categories = categories.ifEmpty { base.categories },
                paymentMethod = paymentMethod.ifEmpty { base.paymentMethod },
            )
        }

        is OrderEditMode.New -> {
            val resolved = name.ifEmpty { DEFAULT_CUSTOMER_NAME }
            val customer = LedgerCustomer(resolved, resolved.initials(), CustomerTier.NEW)
            emptyOrder(mode.orderId, customer, input).applying(input).copy(
                orderSource = source.ifEmpty { DEFAULT_ORDER_SOURCE },
                categories = categories.ifEmpty { listOf(DEFAULT_CATEGORY) },
                paymentMethod = paymentMethod,
            )
        }

        is OrderEditMode.Merge -> {
            val resolved = name.ifEmpty { DEFAULT_CUSTOMER_NAME }
            val customer = mode.sources
                .first()
                .customer
                .copy(name = resolved)
            emptyOrder(mode.orderId, customer, input).applying(input).copy(
                orderSource = source.ifEmpty { DEFAULT_ORDER_SOURCE },
                categories = categories.ifEmpty { listOf(DEFAULT_CATEGORY) },
                paymentMethod = paymentMethod,
                mergedSourceIds = mode.sources.map { it.id },
            )
        }
    }
    return order.applyingPaymentMethodFlags(paymentFlags(catalog))
}

/**
 * 建立等著填入表單內容的新訂單
 *
 * @param id 訂單編號
 * @param customer 客戶
 * @param input 表單的輸入，提供必填的欄位
 * @return 金額都是 0、沒有任何清單的訂單
 */
private fun emptyOrder(
    id: String,
    customer: LedgerCustomer,
    input: OrderEditInput,
): LedgerOrder {
    val zero = BigDecimal.ZERO
    return LedgerOrder(
        id = id,
        customer = customer,
        status = input.status,
        currency = input.currency,
        date = input.date,
        items = emptyList(),
        itemCost = zero,
        domesticShipping = zero,
        internationalShipping = zero,
        foreignDomesticShipping = zero,
        chargedAmount = zero,
        cardlessDeductionAmount = zero,
        cardlessSupplementAmount = zero,
        orderSource = "",
        categories = emptyList(),
        paymentMethod = "",
        notes = "",
        reconciliationStatus = "",
        campaignNames = emptyList(),
        paymentReceiptStatus = input.paymentReceiptStatus,
        photos = emptyList(),
        mergedSourceIds = emptyList(),
        feeEntries = emptyList(),
    )
}

/**
 * 套用不需要沿用原值規則的欄位
 *
 * @param input 表單的輸入
 * @return 換上表單內容的訂單
 */
private fun LedgerOrder.applying(input: OrderEditInput): LedgerOrder = copy(
    status = input.status,
    currency = input.currency,
    date = input.date,
    items = input.items.map { LedgerOrderItem(it.id, it.name, it.quantity.value, it.unitPrice.value) },
    itemCost = input.itemCost.value.atLeastZero(),
    domesticShipping = input.domesticShipping.value.atLeastZero(),
    internationalShipping = input.internationalShipping.value.atLeastZero(),
    foreignDomesticShipping = input.foreignDomesticShipping.value.atLeastZero(),
    chargedAmount = input.chargedAmount.value.atLeastZero(),
    cardlessDeductionAmount = input.cardlessDeductionAmount.value,
    cardlessSupplementAmount = input.cardlessSupplementAmount.value,
    notes = input.notes.trimmedWhitespace(),
    reconciliationStatus = input.reconciliationStatus,
    campaignNames = input.campaignNames.normalizedNames(),
    paymentReceiptStatus = input.paymentReceiptStatus,
    photos = emptyList(),
    feeEntries = input.feeEntries.map { it.clampedToValidRange() },
)

/**
 * 去掉頭尾空白、空字串與重複的名稱
 *
 * @return 保留第一次出現順序的名稱
 */
private fun List<String>.normalizedNames(): List<String> =
    map { it.trimmedWhitespace() }.filter { it.isNotEmpty() }.distinctBy(::nameKey)

/**
 * 負數改成 0
 *
 * @return 不小於 0 的數值
 */
private fun BigDecimal.atLeastZero(): BigDecimal = maxOf(this, BigDecimal.ZERO)

/**
 * 客戶名稱的縮寫：開頭兩個字轉大寫
 *
 * @return 以 code point 計算的前兩個字
 */
private fun String.initials(): String {
    var end = 0
    repeat(INITIALS_LENGTH) {
        if (end < length) {
            val isPair = this[end].isHighSurrogate() && end + 1 < length && this[end + 1].isLowSurrogate()
            end += if (isPair) 2 else 1
        }
    }
    return substring(0, end).uppercase()
}
