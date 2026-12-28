package com.leoho.buyledger.ui.orders.edit

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.OrderStatusOption
import com.leoho.buyledger.shared.presentation.orderedit.OrderConflictField
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditContent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditEditor
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditFee
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditField
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditFlags
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditForm
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditItem
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditNumber
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOptions
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhotoSection
import com.leoho.buyledger.shared.presentation.orderedit.OrderFieldValue

/** 範例訂單的日期，2026-12-24 01:30 (UTC) */
private const val SAMPLE_DATE_MILLIS = 1_798_075_800_000

/** 範例照片的大小 */
private const val SAMPLE_PHOTO_BYTES = 240_000L

/** 範例表單可以加入的照片張數 */
private const val SAMPLE_PHOTO_LIMIT = 5

/** 範例表單使用的類別 */
private val sampleCategories = listOf("藥妝", "零食")

/**
 * 內容和輸入相同的數值
 *
 * @param value 十進位字串
 * @return 數值欄的內容
 */
private fun number(value: String): OrderEditNumber = OrderEditNumber(text = value, value = value)

/** 比例費用的範例 */
private val sampleRateFee = OrderEditFee(
    name = "平台手續費",
    calculation = FeeCalculation.RATE,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    value = number("2.5"),
    origin = FeeEntryOrigin.ORDER_SOURCE,
)

/** 固定金額費用的範例 */
private val sampleFixedFee = OrderEditFee(
    name = "包材費",
    calculation = FeeCalculation.FIXED_AMOUNT,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    value = number("30"),
    origin = FeeEntryOrigin.OTHER,
)

/**
 * 預覽與測試使用的表單內容
 *
 * @return 有一項商品、兩筆費用與兩張照片，可以儲存的訂單
 */
internal fun sampleOrderEditEditor(): OrderEditEditor = OrderEditEditor(
    form = OrderEditForm(
        customerName = "林書宇",
        orderSource = "蝦皮",
        categories = listOf(sampleCategories.first()),
        status = OrderStatus.CONFIRMED,
        currencyCode = "JPY",
        dateEpochMillis = SAMPLE_DATE_MILLIS,
        paymentMethod = "信用卡",
        reconciliationStatus = "",
        campaignNames = listOf("東京五月團"),
        paymentReceiptStatus = PaymentReceiptStatus.PENDING,
        itemCost = number("2100"),
        domesticShipping = number("60"),
        internationalShipping = number("180"),
        foreignDomesticShipping = number("0"),
        chargedAmount = number("3200"),
        cardlessDeductionAmount = number("0"),
        cardlessSupplementAmount = number("0"),
        items = listOf(
            OrderEditItem(id = "item-1", name = "眼藥水", quantity = number("2"), unitPrice = number("980")),
        ),
        sourceFees = listOf(sampleRateFee),
        otherFees = listOf(sampleFixedFee),
        notes = "",
    ),
    options = OrderEditOptions(
        orderSources = listOf("蝦皮", "官方網站"),
        categories = sampleCategories,
        paymentMethods = listOf("信用卡", "無卡"),
        reconciliationStatuses = listOf("未對帳", "已對帳"),
        campaigns = listOf("東京五月團"),
        currencyCodes = listOf("TWD", "JPY"),
        statuses = OrderStatus.entries.map(::OrderStatusOption),
        feeItems = listOf("金流手續費"),
    ),
    flags = OrderEditFlags(
        isDirty = false,
        canSave = true,
        hasRequiredFields = true,
        isCardless = false,
        isCardlessDeductionExceeded = false,
        showsReconciliationStatus = false,
        needsPaymentMethodSelection = false,
        isPaymentMethodSelectable = true,
        isMergeContext = false,
        hasSourceFeeRate = true,
        hasOtherFeeRate = false,
        isDismissalBlocked = false,
        isAddingInBackground = false,
    ),
    photos = OrderEditPhotoSection(
        photos = listOf(
            OrderEditPhoto.Saved(id = "photo-1", sha256 = "photo-1", byteCount = SAMPLE_PHOTO_BYTES),
            OrderEditPhoto.Staged(id = "photo-2", path = "photo-2.jpg"),
        ),
        maximumCount = SAMPLE_PHOTO_LIMIT,
        remainingCount = SAMPLE_PHOTO_LIMIT - 2,
        failedImportCount = 0,
        unavailableCount = 0,
        isImporting = false,
    ),
    originalDisplayId = "BL-2612-024",
)

/**
 * 預覽與測試使用的編輯訂單
 *
 * @param phase 要顯示的階段
 * @return 沒有開啟選擇器與對話框的內容
 */
internal fun sampleOrderEditContent(phase: OrderEditPhase): OrderEditContent = OrderEditContent(
    phase = phase,
    isNewOrder = false,
    editor = sampleOrderEditEditor(),
    presentedPicker = null,
    addOption = null,
    isDiscardConfirmationPresented = false,
    problem = null,
    isReferenceLoadFailed = false,
)

/**
 * 預覽與測試使用的衝突
 *
 * @return 每一種內容各一個不同的欄位
 */
internal fun sampleConflictFields(): List<OrderConflictField> {
    val editor = sampleOrderEditEditor()
    val items = editor.form.items
    return listOf(
        OrderConflictField(
            OrderEditField.CUSTOMER_NAME,
            current = OrderFieldValue.Text("林書宇"),
            entered = OrderFieldValue.Text("林書羽"),
        ),
        OrderConflictField(
            OrderEditField.CATEGORIES,
            current = OrderFieldValue.Names(sampleCategories),
            entered = OrderFieldValue.Names(emptyList()),
        ),
        OrderConflictField(
            OrderEditField.DATE,
            current = OrderFieldValue.Timestamp(SAMPLE_DATE_MILLIS),
            entered = OrderFieldValue.Timestamp(SAMPLE_DATE_MILLIS + 60_000),
        ),
        OrderConflictField(
            OrderEditField.STATUS,
            current = OrderFieldValue.Status(OrderStatus.CONFIRMED),
            entered = OrderFieldValue.Status(OrderStatus.PURCHASED),
        ),
        OrderConflictField(
            OrderEditField.CURRENCY,
            current = OrderFieldValue.Text("JPY"),
            entered = OrderFieldValue.Text("TWD"),
        ),
        OrderConflictField(
            OrderEditField.CHARGED_AMOUNT,
            current = OrderFieldValue.Amount("3200"),
            entered = OrderFieldValue.Amount("3500"),
        ),
        OrderConflictField(
            OrderEditField.PAYMENT_RECEIPT_STATUS,
            current = OrderFieldValue.Receipt(PaymentReceiptStatus.RECEIVED),
            entered = OrderFieldValue.Receipt(PaymentReceiptStatus.PENDING),
        ),
        OrderConflictField(
            OrderEditField.FEES,
            current = OrderFieldValue.Fees(listOf(sampleRateFee, sampleFixedFee)),
            entered = OrderFieldValue.Fees(emptyList()),
        ),
        OrderConflictField(
            OrderEditField.ITEMS,
            current = OrderFieldValue.Items(items),
            entered = OrderFieldValue.Items(items.map { it.copy(unitPrice = number("1980")) }),
        ),
        OrderConflictField(
            OrderEditField.PHOTOS,
            current = OrderFieldValue.Photos(editor.photos.photos),
            entered = OrderFieldValue.Photos(emptyList()),
        ),
    )
}
