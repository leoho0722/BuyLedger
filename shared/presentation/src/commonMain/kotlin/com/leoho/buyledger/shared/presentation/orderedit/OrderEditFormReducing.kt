package com.leoho.buyledger.shared.presentation.orderedit

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.domain.selectableStatuses

/** 新商品的數量 */
private const val NEW_ITEM_QUANTITY = 1

/**
 * 處理欄位、選擇器與照片的意圖
 *
 * @param model 目前的資料
 * @param intent 要處理的意圖
 * @return 處理後的結果；不是這一類意圖時是原本的資料
 */
internal fun OrderEditDependencies.reduceForm(model: OrderEditModel, intent: OrderEditIntent): OrderEditStep =
    when (intent) {
        is OrderEditIntent.CustomerNameChanged -> model.editingInput { it.copy(customerName = intent.name) }

        is OrderEditIntent.NotesChanged -> model.editingInput { it.copy(notes = intent.notes) }

        is OrderEditIntent.AmountChanged -> model.editingInput { it.changingAmount(intent.field, intent.text) }

        is OrderEditIntent.DateChanged -> requestDate(model, intent.epochMillis)

        is CurrentTimeRead -> model.editingSession { it.pickingDate(intent.pickedEpochMillis, intent.nowEpochMillis) }

        is OrderEditIntent.StatusSelected -> model.editingInput {
            if (intent.status in it.status.selectableStatuses()) it.copy(status = intent.status) else it
        }

        is OrderEditIntent.ReceiptStatusSelected -> model.editingInput { it.copy(paymentReceiptStatus = intent.status) }

        OrderEditIntent.ItemAddRequested -> requestItem(model)

        is ItemIdGenerated -> model.editingInput { it.copy(items = it.items + newItem(intent.id)) }

        is OrderEditIntent.ItemNameChanged -> model.editingInput { input ->
            input.updatingItem(intent.itemId) { it.copy(name = intent.name) }
        }

        is OrderEditIntent.ItemQuantityChanged -> model.editingInput { input ->
            input.updatingItem(intent.itemId) { it.copy(quantity = it.quantity.typing(intent.text)) }
        }

        is OrderEditIntent.ItemUnitPriceChanged -> model.editingInput { input ->
            input.updatingItem(intent.itemId) { it.copy(unitPrice = it.unitPrice.typing(intent.text)) }
        }

        is OrderEditIntent.ItemsDeleted -> model.editingInput { input ->
            input.copy(items = input.items.filterNot { it.id in intent.itemIds })
        }

        is OrderEditIntent.FeeValueChanged -> model.editingInput { it.replacingFeeValue(intent.name, intent.text) }

        is OrderEditIntent.FeeDeleted -> model.editingInput { input ->
            input.withFeeEntries(input.feeEntries.filterNot { it.name == intent.name })
        }

        is OrderEditIntent.PickerOpened -> openPicker(model, intent.picker)

        OrderEditIntent.PickerDismissed ->
            if (model.addOption == null) model.copy(presentedPicker = null).step() else model.unchanged()

        // 選到目前已選的訂單來源或付款方式不算變更，保留既有的付款方式與費用
        is OrderEditIntent.OrderSourceSelected -> selecting(model) {
            if (intent.name == it.input.orderSource) {
                it
            } else {
                it.selectingOrderSource(intent.name, model.reference.catalog, nameCollator)
            }
        }

        is OrderEditIntent.PaymentMethodSelected -> selecting(model) {
            if (intent.name == it.input.paymentMethod) {
                it
            } else {
                it.selectingPaymentMethod(intent.name, model.reference.catalog, nameCollator)
            }
        }

        is OrderEditIntent.CategorySelected -> selecting(model) {
            it.copy(input = it.input.copy(categories = listOf(intent.name)))
        }

        is OrderEditIntent.CampaignSelected -> selecting(model) {
            it.copy(input = it.input.copy(campaignNames = listOfNotNull(intent.name.ifEmpty { null })))
        }

        is OrderEditIntent.ReconciliationStatusSelected -> selecting(model) {
            it.copy(input = it.input.copy(reconciliationStatus = intent.name))
        }

        is OrderEditIntent.CurrencySelected -> selecting(model) {
            it.copy(input = it.input.copy(currency = CurrencyCode(intent.code)))
        }

        is OrderEditIntent.FeeItemSelected -> selecting(model) {
            it.copy(input = it.input.addingFeeItem(intent.name, model.reference.catalog, nameCollator))
        }

        // 複選時保留選擇器
        is OrderEditIntent.CategoryToggled -> model.editingInput {
            it.copy(categories = it.categories.toggling(intent.name))
        }

        is OrderEditIntent.CampaignToggled -> model.editingInput {
            it.copy(campaignNames = it.campaignNames.toggling(intent.name))
        }

        OrderEditIntent.PhotoImportStarted ->
            model.copy(importingBatchCount = model.importingBatchCount + 1).step()

        is OrderEditIntent.PhotosImported -> importPhotos(model, intent)

        is OrderEditIntent.PhotoRemoved -> removePhoto(model, intent.photoId)

        else -> model.unchanged()
    }

/**
 * 讀取現在時間之後再套用日期
 *
 * @param model 目前的資料
 * @param epochMillis 日期選擇器選到的時間
 * @return 讀取時間的副作用；不能編輯時是原本的資料
 */
private fun OrderEditDependencies.requestDate(model: OrderEditModel, epochMillis: Long): OrderEditStep =
    if (model.phase == OrderEditPhase.Editing) {
        OrderEditStep(model, effects = listOf(resolveDate(epochMillis)))
    } else {
        model.unchanged()
    }

/**
 * 產生編號之後再加入商品
 *
 * @param model 目前的資料
 * @return 產生編號的副作用；不能編輯時是原本的資料
 */
private fun OrderEditDependencies.requestItem(model: OrderEditModel): OrderEditStep =
    if (model.phase == OrderEditPhase.Editing) {
        OrderEditStep(model, effects = listOf(generateItemId()))
    } else {
        model.unchanged()
    }

/**
 * 建立空白的商品
 *
 * @param id 商品編號
 * @return 數量 1、單價 0 的商品
 */
private fun newItem(id: String): ItemInput = ItemInput(
    id = id,
    name = "",
    quantity = QuantityInput(NEW_ITEM_QUANTITY.toString(), NEW_ITEM_QUANTITY),
    unitPrice = numberInput(BigDecimal.ZERO),
)

/**
 * 修改指定的商品
 *
 * @param itemId 商品編號
 * @param change 對商品的修改
 * @return 更新後的輸入
 */
private fun OrderEditInput.updatingItem(itemId: String, change: (ItemInput) -> ItemInput): OrderEditInput =
    copy(items = items.map { if (it.id == itemId) change(it) else it })

/**
 * 開啟選擇器；付款方式要先選訂單來源
 *
 * @param model 目前的資料
 * @param picker 要開啟的選擇器
 * @return 開啟後的結果；不能開啟時是原本的資料
 */
private fun openPicker(model: OrderEditModel, picker: OrderEditPicker): OrderEditStep {
    val session = model.session
    val canOpen = model.phase == OrderEditPhase.Editing &&
        session != null &&
        model.presentedPicker == null &&
        model.addOption == null &&
        !model.isDiscardConfirmationPresented &&
        (picker != OrderEditPicker.PAYMENT_METHOD || session.input.orderSource.isNotEmpty())
    return if (canOpen) model.copy(presentedPicker = picker).step() else model.unchanged()
}

/**
 * 套用單選的選擇並關閉選擇器
 *
 * @param model 目前的資料
 * @param change 對編輯內容的修改
 * @return 修改後的結果；不能編輯時是原本的資料
 */
private fun selecting(model: OrderEditModel, change: (OrderEditSession) -> OrderEditSession): OrderEditStep {
    val step = model.editingSession(change)
    if (model.phase != OrderEditPhase.Editing) return step
    return step.copy(model = step.model.copy(presentedPicker = null))
}

/**
 * 結束一批照片的處理並加入照片；超過上限或表單已經結束時刪除暫存檔
 *
 * 照片處理完之前不能儲存，所以存檔途中與衝突時不應該收到照片；仍然收到時一樣加入，存檔沒有成功時照片還在
 *
 * @param model 目前的資料
 * @param intent 挑選結果
 * @return 加入後的結果與刪除暫存檔的副作用
 */
private fun OrderEditDependencies.importPhotos(
    model: OrderEditModel,
    intent: OrderEditIntent.PhotosImported,
): OrderEditStep {
    val finished = if (model.isImportingPhotos) {
        model.copy(importingBatchCount = model.importingBatchCount - 1)
    } else {
        model
    }
    val session = model.session
    val isSaving = model.phase == OrderEditPhase.Saving
    val acceptsPhotos = isSaving || model.phase == OrderEditPhase.Editing || model.phase is OrderEditPhase.Conflict
    if (session == null || !acceptsPhotos) {
        return OrderEditStep(finished, effects = discardPhotos(intent.photos.map { it.path }))
    }
    val change = session.importing(intent.photos)
    val unsaved = if (isSaving) change.session.input.stagedPaths - session.input.stagedPaths.toSet() else emptyList()
    return OrderEditStep(
        finished.copy(
            session = change.session,
            failedImportCount = intent.failedCount,
            unsavedStagedPaths = finished.unsavedStagedPaths + unsaved,
        ),
        effects = discardPhotos(change.discardedPaths),
    )
}

/**
 * 移除一張照片
 *
 * @param model 目前的資料
 * @param photoId 照片的識別值
 * @return 移除後的結果與刪除暫存檔的副作用
 */
private fun OrderEditDependencies.removePhoto(model: OrderEditModel, photoId: String): OrderEditStep {
    val session = model.session
    if (model.phase != OrderEditPhase.Editing || session == null) return model.unchanged()
    val change = session.removingPhoto(photoId)
    return OrderEditStep(model.copy(session = change.session), effects = discardPhotos(change.discardedPaths))
}
