package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.MAX_ORDER_PHOTO_COUNT
import com.leoho.buyledger.shared.domain.OrderFeeEntryResolver
import com.leoho.buyledger.shared.domain.displayId
import com.leoho.buyledger.shared.domain.selectableStatuses
import com.leoho.buyledger.shared.presentation.currency.initialCurrencyCodes
import com.leoho.buyledger.shared.presentation.toOptions

/**
 * 由 reducer 保存的資料算出畫面內容
 *
 * @param nameCollator 名稱與幣別代碼的排序規則
 * @return 畫面內容
 */
internal fun OrderEditModel.toContent(nameCollator: NameCollator): OrderEditContent = OrderEditContent(
    phase = phase,
    isNewOrder = isNewOrder,
    editor = session?.let { editor(it, nameCollator) },
    presentedPicker = presentedPicker,
    addOption = addOption,
    isDiscardConfirmationPresented = isDiscardConfirmationPresented,
    problem = problem,
    isReferenceLoadFailed = reference.isNeverLoaded,
)

/** 標題是否為新增訂單 */
private val OrderEditModel.isNewOrder: Boolean
    get() {
        val mode = session?.mode ?: (seed as? OrderEditSeed.Restored)?.draft?.session?.mode
        return if (mode == null) seed !is OrderEditSeed.Existing else mode !is OrderEditMode.Existing
    }

/**
 * 表單開啟後的內容
 *
 * @param session 編輯中的輸入與基底
 * @param nameCollator 名稱與幣別代碼的排序規則
 * @return 欄位、選項、畫面狀態與照片
 */
private fun OrderEditModel.editor(session: OrderEditSession, nameCollator: NameCollator): OrderEditEditor =
    OrderEditEditor(
        form = session.input.toForm(),
        options = options(session, nameCollator),
        flags = flags(session),
        photos = OrderEditPhotoSection(
            photos = session.input.photos,
            maximumCount = MAX_ORDER_PHOTO_COUNT,
            remainingCount = maxOf(0, MAX_ORDER_PHOTO_COUNT - session.input.photos.size),
            failedImportCount = failedImportCount,
            unavailableCount = unavailablePhotoCount,
            isImporting = isImportingPhotos,
        ),
        originalDisplayId = (session.mode as? OrderEditMode.Existing)?.base?.displayId,
    )

/**
 * 表單各欄位的值
 *
 * @return 畫面要顯示的欄位
 */
private fun OrderEditInput.toForm(): OrderEditForm {
    val (sourceFees, otherFees) = fees.partition { it.entry.origin != FeeEntryOrigin.OTHER }
    return OrderEditForm(
        customerName = customerName,
        orderSource = orderSource,
        categories = categories,
        status = status,
        currencyCode = currency.storedValue,
        dateEpochMillis = date.toEpochMilliseconds(),
        paymentMethod = paymentMethod,
        reconciliationStatus = reconciliationStatus,
        campaignNames = campaignNames,
        paymentReceiptStatus = paymentReceiptStatus,
        itemCost = itemCost.toNumber(),
        domesticShipping = domesticShipping.toNumber(),
        internationalShipping = internationalShipping.toNumber(),
        foreignDomesticShipping = foreignDomesticShipping.toNumber(),
        chargedAmount = chargedAmount.toNumber(),
        cardlessDeductionAmount = cardlessDeductionAmount.toNumber(),
        cardlessSupplementAmount = cardlessSupplementAmount.toNumber(),
        items = items.map { it.toItem() },
        sourceFees = sourceFees.map { it.toFee() },
        otherFees = otherFees.map { it.toFee() },
        notes = notes,
    )
}

/**
 * 各選擇器的內容：主檔、訂單用過的名稱、開啟表單時的值與目前的值
 *
 * 開啟時的值改選之後仍留在選項，例如已收單的開團只能從這裡選回來
 *
 * @param session 編輯中的輸入與基底
 * @param nameCollator 名稱與幣別代碼的排序規則
 * @return 排序後、沒有重複的選項
 */
private fun OrderEditModel.options(session: OrderEditSession, nameCollator: NameCollator): OrderEditOptions {
    val input = session.input
    val chosen = listOf(session.initial, input)
    val catalog = reference.catalog
    val used = reference.usedNames ?: OrderUsedNames()
    val ordering = LookupNameOrdering(nameCollator)

    fun merged(master: List<String>, others: List<String>): List<String> =
        (master + others.map { it.trimmedWhitespace() }.filter { it.isNotEmpty() })
            .distinctBy(::nameKey)
            .sortedWith(ordering)

    return OrderEditOptions(
        orderSources = merged(catalog.orderSources, used.orderSources + chosen.map { it.orderSource }),
        categories = merged(catalog.categories, used.categories + chosen.flatMap { it.categories }),
        paymentMethods = OrderFeeEntryResolver.acceptedPaymentMethodNames(
            orderSource = input.orderSource,
            orderSources = catalog.orderSourceInfos,
            collator = nameCollator,
        ),
        reconciliationStatuses = merged(
            catalog.reconciliationStatuses,
            used.reconciliationStatuses + chosen.map { it.reconciliationStatus },
        ),
        campaigns = merged(reference.campaignNames.orEmpty(), chosen.flatMap { it.campaignNames }),
        currencyCodes = reference.currencyCodes
            .ifEmpty { initialCurrencyCodes }
            .plus(chosen.map { it.currency.storedValue })
            .distinct()
            .sortedWith(ordering),
        statuses = input.status.selectableStatuses().toOptions(),
        feeItems = OrderFeeEntryResolver
            .addableFeeItems(catalog.feeItems, input.feeEntries, nameCollator)
            .map { it.name },
    )
}

/**
 * 由欄位算出的畫面狀態
 *
 * @param session 編輯中的輸入與基底
 * @return 畫面狀態
 */
private fun OrderEditModel.flags(session: OrderEditSession): OrderEditFlags {
    val payment = session.paymentFlags(reference.catalog)
    val isDirty = session.isDirty
    val (sourceFees, otherFees) = session.input.feeEntries.partition { it.origin != FeeEntryOrigin.OTHER }
    return OrderEditFlags(
        isDirty = isDirty,
        canSave = !isImportingPhotos && pendingOption == null && session.canSave(reference.catalog),
        hasRequiredFields = session.hasRequiredFields,
        isCardless = payment.isCardless,
        isCardlessDeductionExceeded = session.isDeductionExceeded(payment),
        showsReconciliationStatus = payment.isCardless || payment.isBankTransfer,
        needsPaymentMethodSelection = session.needsPaymentMethodSelection,
        isPaymentMethodSelectable = session.input.orderSource.isNotEmpty(),
        isMergeContext = session.isMergeContext,
        hasSourceFeeRate = sourceFees.any { it.calculation == FeeCalculation.RATE },
        hasOtherFeeRate = otherFees.any { it.calculation == FeeCalculation.RATE },
        isDismissalBlocked = when (phase) {
            OrderEditPhase.Editing -> isDirty || isAddingOption
            OrderEditPhase.Saving, is OrderEditPhase.Conflict -> true
            else -> false
        },
        isAddingInBackground = pendingOption != null,
    )
}
