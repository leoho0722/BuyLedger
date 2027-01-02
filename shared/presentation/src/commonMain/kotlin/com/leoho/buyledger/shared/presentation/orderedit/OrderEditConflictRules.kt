package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.domain.inputValue

/**
 * 換成以目前內容為基底的結果
 *
 * @property session 以目前內容為基底的輸入
 * @property unavailablePhotoCount 使用者想保留、但目前訂單已經沒有的照片張數
 */
internal data class RebasedSession(val session: OrderEditSession, val unavailablePhotoCount: Int)

/**
 * 照片清單的比對鍵：已保存的照片用雜湊，剛挑選的用暫存檔路徑
 *
 * @return 依顯示順序的鍵
 */
internal fun OrderEditInput.photoKeys(): List<String> = photos.map { photo ->
    when (photo) {
        is OrderEditPhoto.Saved -> photo.sha256
        is OrderEditPhoto.Staged -> photo.path
    }
}

/**
 * 找出兩份輸入內容不同的欄位
 *
 * 金額比數值，商品明細、費用與照片各當成一個欄位
 *
 * @param from 比較的起點
 * @param to 比較的終點
 * @return 內容不同的欄位，依表單順序
 */
internal fun changedFields(from: OrderEditInput, to: OrderEditInput): List<OrderEditField> {
    val before = from.comparableValues()
    val after = to.comparableValues()
    return OrderEditField.entries.filter { field ->
        if (field == OrderEditField.PHOTOS) {
            from.photoKeys() != to.photoKeys()
        } else {
            before.value(field) != after.value(field)
        }
    }
}

/**
 * 判斷訂單的內容是不是和這次要保存的相同，不比照片
 *
 * @param order 要比較的訂單
 * @param catalog 目前的主檔
 * @return 每個欄位都相同時為 `true`
 */
internal fun OrderEditSession.hasSameValues(order: LedgerOrder, catalog: LookupCatalog): Boolean =
    changedFields(orderToSave(catalog).toEditInput(emptyList()), order.toEditInput(emptyList())).isEmpty()

/**
 * 取出一個欄位的值
 *
 * @param field 欄位
 * @return 依欄位種類的值
 */
internal fun OrderEditInput.value(field: OrderEditField): OrderFieldValue = when (field) {
    OrderEditField.CUSTOMER_NAME -> OrderFieldValue.Text(customerName)
    OrderEditField.ORDER_SOURCE -> OrderFieldValue.Text(orderSource)
    OrderEditField.CATEGORIES -> OrderFieldValue.Names(categories)
    OrderEditField.DATE -> OrderFieldValue.Timestamp(date.toEpochMilliseconds())
    OrderEditField.STATUS -> OrderFieldValue.Status(status)
    OrderEditField.CURRENCY -> OrderFieldValue.Text(currency.storedValue)
    OrderEditField.PAYMENT_METHOD -> OrderFieldValue.Text(paymentMethod)
    OrderEditField.RECONCILIATION_STATUS -> OrderFieldValue.Text(reconciliationStatus)
    OrderEditField.CHARGED_AMOUNT -> amountValue(chargedAmount)
    OrderEditField.CARDLESS_DEDUCTION -> amountValue(cardlessDeductionAmount)
    OrderEditField.CARDLESS_SUPPLEMENT -> amountValue(cardlessSupplementAmount)
    OrderEditField.CAMPAIGNS -> OrderFieldValue.Names(campaignNames)
    OrderEditField.PAYMENT_RECEIPT_STATUS -> OrderFieldValue.Receipt(paymentReceiptStatus)
    OrderEditField.ITEM_COST -> amountValue(itemCost)
    OrderEditField.FOREIGN_DOMESTIC_SHIPPING -> amountValue(foreignDomesticShipping)
    OrderEditField.INTERNATIONAL_SHIPPING -> amountValue(internationalShipping)
    OrderEditField.DOMESTIC_SHIPPING -> amountValue(domesticShipping)
    OrderEditField.FEES -> OrderFieldValue.Fees(fees.map { it.toFee() })
    OrderEditField.ITEMS -> OrderFieldValue.Items(items.map { it.toItem() })
    OrderEditField.NOTES -> OrderFieldValue.Text(notes)
    OrderEditField.PHOTOS -> OrderFieldValue.Photos(photos)
}

/**
 * 衝突畫面要列出的欄位：目前的訂單和開啟表單時不同的部分
 *
 * @param current 目前保存的訂單與照片
 * @return 每個欄位帶目前的內容與我輸入的內容
 */
internal fun OrderEditSession.conflictFields(current: OrderSnapshot): List<OrderConflictField> {
    val currentInput = current.order.toEditInput(current.photos)
    return changedFields(initial, currentInput).map { field ->
        OrderConflictField(field, current = currentInput.value(field), entered = input.value(field))
    }
}

/**
 * 以目前的內容繼續編輯：使用者改過的欄位保留輸入，其餘換成目前的內容
 *
 * 例外有兩個：開啟之後才在別處合併時維持已合併，改回其他狀態會和合併後的訂單重複計算；
 * 合起來的付款方式不被訂單來源接受時清空，要求重新選擇
 *
 * @param current 目前保存的訂單與照片
 * @param catalog 目前的主檔
 * @param collator 名稱在畫面上的排序規則
 * @return 基底換成 [current] 的輸入
 */
internal fun OrderEditSession.continuing(
    current: OrderSnapshot,
    catalog: LookupCatalog,
    collator: NameCollator,
): RebasedSession {
    val currentInput = current.order.toEditInput(current.photos)
    val changed = changedFields(initial, input)
    var rebased = changed.fold(currentInput) { result, field -> result.replacing(field, input) }
    val wasMergedElsewhere = initial.status != OrderStatus.MERGED && current.order.status == OrderStatus.MERGED
    if (wasMergedElsewhere) rebased = rebased.copy(status = OrderStatus.MERGED)

    var unavailableCount = 0
    if (OrderEditField.PHOTOS in changed) {
        val currentHashes = current.photos.map { it.sha256 }.toSet()
        val available = rebased.photos.filter { it !is OrderEditPhoto.Saved || it.sha256 in currentHashes }
        unavailableCount = rebased.photos.size - available.size
        rebased = rebased.copy(photos = available)
    }

    val session = copy(
        mode = OrderEditMode.Existing(current.order, current.photos.map { it.sha256 }),
        input = rebased,
        initial = currentInput,
        hasEditedPhotos = OrderEditField.PHOTOS in changed,
        needsPaymentMethodSelection = needsPaymentMethodSelection && rebased.paymentMethod.isEmpty(),
    )
    // 和目前訂單相同的組合已經保存過，沒有設定時也照原樣保留
    val isSavedPair = rebased.orderSource == currentInput.orderSource &&
        rebased.paymentMethod == currentInput.paymentMethod
    if (isSavedPair) return RebasedSession(session, unavailableCount)
    val feesOwner = if (OrderEditField.FEES in changed) input else currentInput
    val keepsSourceFees = feesOwner.orderSource == rebased.orderSource
    val cleared = session.clearingRejectedPaymentMethod(catalog, collator, keepsSourceFees)
    return RebasedSession(cleared, unavailableCount)
}

/**
 * 訂單來源不接受付款方式時清空付款方式並移除它的費用，要求重新選擇
 *
 * @param catalog 目前的主檔
 * @param collator 名稱在畫面上的排序規則
 * @param keepsSourceFees 費用是否屬於目前的訂單來源；屬於另一個來源時改用目前來源的設定
 * @return 更新後的內容；訂單來源接受付款方式時是原本的內容
 */
private fun OrderEditSession.clearingRejectedPaymentMethod(
    catalog: LookupCatalog,
    collator: NameCollator,
    keepsSourceFees: Boolean,
): OrderEditSession {
    val resolved = selectingOrderSource(input.orderSource, catalog, collator)
    if (resolved.input.paymentMethod == input.paymentMethod) return this
    if (!keepsSourceFees) return resolved
    val fees = input.feeEntries.filter { it.origin != FeeEntryOrigin.PAYMENT_METHOD }
    return resolved.copy(input = input.withFeeEntries(fees).copy(paymentMethod = ""))
}

/**
 * 商品的畫面內容
 *
 * @return 帶輸入文字與數值的商品
 */
internal fun ItemInput.toItem(): OrderEditItem = OrderEditItem(
    id = id,
    name = name,
    quantity = OrderEditNumber(quantity.text, quantity.value.toString()),
    unitPrice = unitPrice.toNumber(),
)

/**
 * 費用的畫面內容
 *
 * @return 帶輸入文字與數值欄數值的費用
 */
internal fun FeeInput.toFee(): OrderEditFee = OrderEditFee(
    name = entry.name,
    calculation = entry.calculation,
    rateBase = entry.rateBase,
    value = OrderEditNumber(text, CanonicalDecimal.format(entry.inputValue)),
    origin = entry.origin,
)

/**
 * 數值欄的畫面內容
 *
 * @return 輸入文字與正規化數值
 */
internal fun NumberInput.toNumber(): OrderEditNumber = OrderEditNumber(text, CanonicalDecimal.format(value))

/**
 * 換上另一份輸入的一個欄位
 *
 * @param field 欄位
 * @param source 提供值的輸入
 * @return 只有 [field] 換成 [source] 內容的輸入
 */
private fun OrderEditInput.replacing(field: OrderEditField, source: OrderEditInput): OrderEditInput = when (field) {
    OrderEditField.CUSTOMER_NAME -> copy(customerName = source.customerName)
    OrderEditField.ORDER_SOURCE -> copy(orderSource = source.orderSource)
    OrderEditField.CATEGORIES -> copy(categories = source.categories)
    OrderEditField.DATE -> copy(date = source.date)
    OrderEditField.STATUS -> copy(status = source.status)
    OrderEditField.CURRENCY -> copy(currency = source.currency)
    OrderEditField.PAYMENT_METHOD -> copy(paymentMethod = source.paymentMethod)
    OrderEditField.RECONCILIATION_STATUS -> copy(reconciliationStatus = source.reconciliationStatus)
    OrderEditField.CHARGED_AMOUNT -> copy(chargedAmount = source.chargedAmount)
    OrderEditField.CARDLESS_DEDUCTION -> copy(cardlessDeductionAmount = source.cardlessDeductionAmount)
    OrderEditField.CARDLESS_SUPPLEMENT -> copy(cardlessSupplementAmount = source.cardlessSupplementAmount)
    OrderEditField.CAMPAIGNS -> copy(campaignNames = source.campaignNames)
    OrderEditField.PAYMENT_RECEIPT_STATUS -> copy(paymentReceiptStatus = source.paymentReceiptStatus)
    OrderEditField.ITEM_COST -> copy(itemCost = source.itemCost)
    OrderEditField.FOREIGN_DOMESTIC_SHIPPING -> copy(foreignDomesticShipping = source.foreignDomesticShipping)
    OrderEditField.INTERNATIONAL_SHIPPING -> copy(internationalShipping = source.internationalShipping)
    OrderEditField.DOMESTIC_SHIPPING -> copy(domesticShipping = source.domesticShipping)
    OrderEditField.FEES -> copy(fees = source.fees)
    OrderEditField.ITEMS -> copy(items = source.items)
    OrderEditField.NOTES -> copy(notes = source.notes)
    OrderEditField.PHOTOS -> copy(photos = source.photos)
}

/**
 * 金額欄位的值
 *
 * @param input 金額欄的輸入
 * @return 正規化十進位字串
 */
private fun amountValue(input: NumberInput): OrderFieldValue =
    OrderFieldValue.Amount(CanonicalDecimal.format(input.value))
