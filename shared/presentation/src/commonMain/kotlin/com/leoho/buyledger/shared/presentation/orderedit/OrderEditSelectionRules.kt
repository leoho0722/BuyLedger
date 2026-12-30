package com.leoho.buyledger.shared.presentation.orderedit

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.MAX_ORDER_PHOTO_COUNT
import com.leoho.buyledger.shared.domain.OrderFeeEntryResolver
import com.leoho.buyledger.shared.domain.inputValue
import com.leoho.buyledger.shared.domain.names
import com.leoho.buyledger.shared.domain.replacingInputValue
import kotlin.time.Instant

/**
 * 改變照片清單的結果
 *
 * @property session 更新後的內容
 * @property discardedPaths 不會再用到的暫存照片路徑
 */
internal data class PhotoChange(val session: OrderEditSession, val discardedPaths: List<String>)

/** 類別與開團可以複選：合併確認，或合併產生的訂單 */
internal val OrderEditSession.isMergeContext: Boolean
    get() = when (mode) {
        is OrderEditMode.Merge -> true
        is OrderEditMode.Existing -> mode.base.mergedSourceIds.isNotEmpty()
        is OrderEditMode.New -> false
    }

/**
 * 建立新訂單的內容
 *
 * @param orderId 儲存時使用的訂單編號
 * @param campaignName 預先選好的開團，沒有時為 `null`
 * @param currencyCode 偏好的預設幣別
 * @param now 目前時間
 * @param catalog 開啟時讀到的主檔
 * @param collator 名稱在畫面上的排序規則
 * @return 帶入套用於新訂單費用的空白表單
 */
internal fun newOrderSession(
    orderId: String,
    campaignName: String?,
    currencyCode: String,
    now: Instant,
    catalog: LookupCatalog,
    collator: NameCollator,
): OrderEditSession {
    val zero = numberInput(BigDecimal.ZERO)
    val input = OrderEditInput(
        customerName = "",
        orderSource = "",
        categories = emptyList(),
        status = OrderStatus.QUOTING,
        currency = CurrencyCode(currencyCode),
        date = Instant.fromEpochMilliseconds(now.toEpochMilliseconds()),
        paymentMethod = "",
        reconciliationStatus = "",
        campaignNames = listOfNotNull(campaignName),
        paymentReceiptStatus = PaymentReceiptStatus.PENDING,
        itemCost = zero,
        domesticShipping = zero,
        internationalShipping = zero,
        foreignDomesticShipping = zero,
        chargedAmount = zero,
        cardlessDeductionAmount = zero,
        cardlessSupplementAmount = zero,
        items = emptyList(),
        fees = catalog.feeEntryResolver(collator).newOrderEntries().map(::feeInput),
        notes = "",
        photos = emptyList(),
    )
    return OrderEditSession(mode = OrderEditMode.New(orderId), input = input, initial = input)
}

/**
 * 以這份主檔建立費用的帶入規則
 *
 * @param collator 名稱在畫面上的排序規則
 * @return 使用這份主檔的費用項目與訂單來源
 */
internal fun LookupCatalog.feeEntryResolver(collator: NameCollator): OrderFeeEntryResolver =
    OrderFeeEntryResolver(feeItems, orderSourceInfos, collator)

/**
 * 換訂單來源：費用與付款方式依訂單來源的規則更新
 *
 * @param name 新的訂單來源
 * @param catalog 目前的主檔
 * @param collator 名稱在畫面上的排序規則
 * @return 更新後的內容；原本的付款方式被清空時要求重新選擇
 */
internal fun OrderEditSession.selectingOrderSource(
    name: String,
    catalog: LookupCatalog,
    collator: NameCollator,
): OrderEditSession {
    val resolution = catalog.feeEntryResolver(collator).selectingOrderSource(
        orderSourceName = name,
        entries = input.feeEntries,
        paymentMethod = input.paymentMethod,
    )
    val isCleared = input.paymentMethod.isNotEmpty() && resolution.paymentMethod.isEmpty()
    return copy(
        input = input
            .withFeeEntries(resolution.entries)
            .copy(orderSource = name, paymentMethod = resolution.paymentMethod),
        needsPaymentMethodSelection = needsPaymentMethodSelection || isCleared,
    )
}

/**
 * 換付款方式：換掉舊付款方式帶入的費用
 *
 * @param name 新的付款方式
 * @param catalog 目前的主檔
 * @param collator 名稱在畫面上的排序規則
 * @return 更新後的內容，不再要求重新選擇付款方式
 */
internal fun OrderEditSession.selectingPaymentMethod(
    name: String,
    catalog: LookupCatalog,
    collator: NameCollator,
): OrderEditSession {
    val entries = catalog.feeEntryResolver(collator).selectingPaymentMethod(
        paymentMethodName = name,
        entries = input.feeEntries,
        orderSource = input.orderSource,
    )
    return copy(
        input = input.withFeeEntries(entries).copy(paymentMethod = name),
        needsPaymentMethodSelection = false,
    )
}

/**
 * 套用在表單上新增成功的主檔選項
 *
 * @param kind 主檔種類
 * @param name 送出的名稱
 * @param orderSourceName 新增付款方式時的訂單來源，沒有時為 `null`
 * @param catalog 寫入後的主檔
 * @param collator 名稱在畫面上的排序規則
 * @return 選取了新選項的內容；付款方式送出後訂單來源已經不同時不選取
 */
internal fun OrderEditSession.applyingAddedOption(
    kind: OrderEditOptionKind,
    name: String,
    orderSourceName: String?,
    catalog: LookupCatalog,
    collator: NameCollator,
): OrderEditSession {
    val key = nameKey(name)
    val stored = catalog.names(kind.lookupKind).firstOrNull { nameKey(it) == key } ?: name
    return when (kind) {
        OrderEditOptionKind.ORDER_SOURCE -> selectingOrderSource(stored, catalog, collator)

        OrderEditOptionKind.CATEGORY -> {
            val categories = when {
                !isMergeContext -> listOf(stored)
                input.categories.any { nameKey(it) == key } -> input.categories
                else -> input.categories + stored
            }
            copy(input = input.copy(categories = categories))
        }

        OrderEditOptionKind.PAYMENT_METHOD ->
            if (nameKey(orderSourceName.orEmpty()) == nameKey(input.orderSource.trimmedWhitespace())) {
                selectingPaymentMethod(stored, catalog, collator)
            } else {
                this
            }

        OrderEditOptionKind.RECONCILIATION_STATUS -> copy(input = input.copy(reconciliationStatus = stored))
    }
}

/** 對應的主檔種類 */
internal val OrderEditOptionKind.lookupKind: LookupKind
    get() = when (this) {
        OrderEditOptionKind.ORDER_SOURCE -> LookupKind.ORDER_SOURCE
        OrderEditOptionKind.CATEGORY -> LookupKind.CATEGORY
        OrderEditOptionKind.PAYMENT_METHOD -> LookupKind.PAYMENT_METHOD
        OrderEditOptionKind.RECONCILIATION_STATUS -> LookupKind.RECONCILIATION_STATUS
    }

/**
 * 切換一個名稱的選取
 *
 * @param name 名稱
 * @return 原本有時移除第一個，沒有時接在最後
 */
internal fun List<String>.toggling(name: String): List<String> {
    val key = nameKey(name)
    val index = indexOfFirst { nameKey(it) == key }
    return if (index < 0) this + name else filterIndexed { position, _ -> position != index }
}

/**
 * 修改一筆費用的數值
 *
 * @param name 費用名稱
 * @param text 數值欄的文字；比例費用是百分比
 * @return 更新後的輸入；沒有改變數值時費用維持原樣，比例費用捨入後和輸入不同時改顯示捨入後的值
 */
internal fun OrderEditInput.replacingFeeValue(name: String, text: String): OrderEditInput {
    val key = nameKey(name)
    return copy(
        fees = fees.map { fee ->
            if (nameKey(fee.entry.name) != key) return@map fee
            val previous = NumberInput(fee.text, fee.entry.inputValue)
            val typed = previous.typing(text)
            if (typed == previous) return@map fee
            val entry = if (typed.value == previous.value) fee.entry else fee.entry.replacingInputValue(typed.value)
            val isRounded = typed.value != previous.value && typed.value != entry.inputValue
            FeeInput(entry, if (isRounded) numberInput(entry.inputValue).text else typed.text)
        },
    )
}

/**
 * 加入一筆其他費用
 *
 * @param name 費用項目名稱
 * @param catalog 目前的主檔
 * @param collator 名稱在畫面上的排序規則
 * @return 更新後的輸入；已經有這筆或主檔沒有時不變
 */
internal fun OrderEditInput.addingFeeItem(
    name: String,
    catalog: LookupCatalog,
    collator: NameCollator,
): OrderEditInput = withFeeEntries(catalog.feeEntryResolver(collator).addingFeeItem(name, feeEntries))

/**
 * 修改一個金額欄
 *
 * @param field 金額欄
 * @param text 畫面上的文字
 * @return 更新後的輸入
 */
internal fun OrderEditInput.changingAmount(field: OrderEditAmountField, text: String): OrderEditInput = when (field) {
    OrderEditAmountField.ITEM_COST -> copy(itemCost = itemCost.typing(text))

    OrderEditAmountField.DOMESTIC_SHIPPING -> copy(domesticShipping = domesticShipping.typing(text))

    OrderEditAmountField.INTERNATIONAL_SHIPPING -> copy(internationalShipping = internationalShipping.typing(text))

    OrderEditAmountField.FOREIGN_DOMESTIC_SHIPPING ->
        copy(foreignDomesticShipping = foreignDomesticShipping.typing(text))

    OrderEditAmountField.CHARGED_AMOUNT -> copy(chargedAmount = chargedAmount.typing(text))

    OrderEditAmountField.CARDLESS_DEDUCTION -> copy(cardlessDeductionAmount = cardlessDeductionAmount.typing(text))

    OrderEditAmountField.CARDLESS_SUPPLEMENT -> copy(cardlessSupplementAmount = cardlessSupplementAmount.typing(text))
}

/**
 * 依日期選擇器的時間換掉訂單日期，只比較到分鐘
 *
 * 選回開啟時那一分鐘時還原開啟時的時間，選到目前這一分鐘時不變，其他情況採用選到的分鐘加上現在的秒數
 *
 * @param pickedEpochMillis 選到的時間
 * @param nowEpochMillis 現在時間
 * @return 更新後的內容
 */
internal fun OrderEditSession.pickingDate(pickedEpochMillis: Long, nowEpochMillis: Long): OrderEditSession {
    val minute = pickedEpochMillis.floorDiv(MILLIS_PER_MINUTE)
    val date = when (minute) {
        initial.date.toEpochMilliseconds().floorDiv(MILLIS_PER_MINUTE) -> initial.date

        input.date.toEpochMilliseconds().floorDiv(MILLIS_PER_MINUTE) -> input.date

        else -> {
            val seconds = nowEpochMillis.floorDiv(MILLIS_PER_SECOND).mod(SECONDS_PER_MINUTE)
            Instant.fromEpochMilliseconds(minute * MILLIS_PER_MINUTE + seconds * MILLIS_PER_SECOND)
        }
    }
    return copy(input = input.copy(date = date))
}

/**
 * 加入平台處理好的照片，超過上限的部分不加入
 *
 * @param picked 依挑選順序的照片
 * @return 更新後的內容與超過上限的暫存檔
 */
internal fun OrderEditSession.importing(picked: List<OrderPickedPhoto>): PhotoChange {
    val capacity = maxOf(0, MAX_ORDER_PHOTO_COUNT - input.photos.size)
    val accepted = picked.take(capacity).map { OrderEditPhoto.Staged(it.id, it.path) }
    val discarded = picked.drop(capacity).map { it.path }
    if (accepted.isEmpty()) return PhotoChange(this, discarded)
    val changed = copy(input = input.copy(photos = input.photos + accepted), hasEditedPhotos = true)
    return PhotoChange(changed, discarded)
}

/**
 * 移除一張照片
 *
 * @param photoId 照片的識別值
 * @return 更新後的內容；移除剛挑選的照片時帶它的暫存檔
 */
internal fun OrderEditSession.removingPhoto(photoId: String): PhotoChange {
    val index = input.photos.indexOfFirst { it.id == photoId }
    if (index < 0) return PhotoChange(this, emptyList())
    val removed = input.photos[index]
    val photos = input.photos.filterIndexed { position, _ -> position != index }
    val changed = copy(input = input.copy(photos = photos), hasEditedPhotos = true)
    return PhotoChange(changed, listOfNotNull((removed as? OrderEditPhoto.Staged)?.path))
}

/**
 * 以讀到的主檔更新參考資料，並記下讀取成功與失敗的種類
 *
 * @param result 讀到的主檔與失敗的種類
 * @return 更新後的參考資料
 */
internal fun OrderEditReference.readingCatalog(result: LookupCatalogReadResult): OrderEditReference {
    val failedKinds = result.failures.keys
    return copy(
        catalog = catalog.updated(result),
        readCatalogKinds = readCatalogKinds + (LookupCatalogKind.entries - failedKinds),
        failedCatalogKinds = failedKinds,
    )
}

/**
 * 換成讀到的主檔，讀取失敗的種類保留原本的內容
 *
 * @param result 讀到的主檔與失敗的種類
 * @return 更新後的主檔
 */
private fun LookupCatalog.updated(result: LookupCatalogReadResult): LookupCatalog {
    val failed = result.failures.keys
    val fresh = result.catalog
    return LookupCatalog(
        orderSourceInfos = if (LookupCatalogKind.ORDER_SOURCE in failed) orderSourceInfos else fresh.orderSourceInfos,
        categories = if (LookupCatalogKind.CATEGORY in failed) categories else fresh.categories,
        paymentMethods = if (LookupCatalogKind.PAYMENT_METHOD in failed) paymentMethods else fresh.paymentMethods,
        reconciliationStatuses = if (LookupCatalogKind.RECONCILIATION_STATUS in failed) {
            reconciliationStatuses
        } else {
            fresh.reconciliationStatuses
        },
        feeItems = if (LookupCatalogKind.FEE_ITEM in failed) feeItems else fresh.feeItems,
    )
}

/** 一分鐘的毫秒數 */
private const val MILLIS_PER_MINUTE = 60_000L

/** 一秒的毫秒數 */
private const val MILLIS_PER_SECOND = 1_000L

/** 一分鐘的秒數 */
private const val SECONDS_PER_MINUTE = 60L
