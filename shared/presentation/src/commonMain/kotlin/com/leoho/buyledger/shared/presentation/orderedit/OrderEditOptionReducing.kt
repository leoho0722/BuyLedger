package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.emptyLookupAddForm

/**
 * 處理新增主檔選項的意圖
 *
 * @param model 目前的資料
 * @param intent 要處理的意圖
 * @return 處理後的結果；不是這一類意圖時是原本的資料
 */
internal fun OrderEditDependencies.reduceAddOption(model: OrderEditModel, intent: OrderEditIntent): OrderEditStep =
    when (intent) {
        is OrderEditIntent.AddOptionTapped -> openAddOption(model, intent.kind)

        is OrderEditIntent.AddOptionNameChanged -> model.typingOption { it.copy(name = intent.name) }

        is OrderEditIntent.AddOptionCardlessChanged -> model.typingOption { it.copy(isCardless = intent.isCardless) }

        is OrderEditIntent.AddOptionBankTransferChanged -> model.typingOption {
            it.copy(isBankTransfer = intent.isBankTransfer)
        }

        OrderEditIntent.AddOptionSubmitted -> submitOption(model)

        OrderEditIntent.AddOptionCancelTapped -> cancelOption(model)

        OrderEditIntent.AddOptionLeft -> leaveOption(model)

        OrderEditIntent.AddOptionDiscardConfirmed ->
            if (model.addOption?.form?.isDiscardConfirmationPresented == true) {
                model.copy(addOption = null).step()
            } else {
                model.unchanged()
            }

        OrderEditIntent.AddOptionDiscardCancelled -> model.updatingOption {
            it.copy(isDiscardConfirmationPresented = false)
        }

        is OptionAdded -> optionAdded(model, intent)

        AddOptionFailed -> optionFailed(model)

        else -> model.unchanged()
    }

/**
 * 開啟新增表單；離開過的選項還在寫入時不能開啟，一次只新增一個
 *
 * @param model 目前的資料
 * @param kind 主檔種類
 * @return 開啟後的結果；不能開啟時是原本的資料
 */
private fun openAddOption(model: OrderEditModel, kind: OrderEditOptionKind): OrderEditStep {
    val canOpen = model.phase == OrderEditPhase.Editing &&
        !model.isAddingOption &&
        !model.isDiscardConfirmationPresented
    if (!canOpen) return model.unchanged()
    val form = emptyLookupAddForm(hasClassification = kind == OrderEditOptionKind.PAYMENT_METHOD)
    return model.copy(addOption = OrderEditAddOption(kind, form)).step()
}

/**
 * 修改新增表單
 *
 * @param change 對表單的修改
 * @return 修改後的結果；沒有表單時是原本的資料
 */
private fun OrderEditModel.updatingOption(change: (LookupAddForm) -> LookupAddForm): OrderEditStep {
    val option = addOption ?: return unchanged()
    return copy(addOption = option.copy(form = change(option.form))).step()
}

/**
 * 套用使用者的輸入；存檔途中不能修改
 *
 * @param change 對表單的修改
 * @return 修改後的結果
 */
private fun OrderEditModel.typingOption(change: (LookupAddForm) -> LookupAddForm): OrderEditStep =
    if (addOption?.form?.isSaving == false) updatingOption(change) else unchanged()

/**
 * 送出新增表單；新增付款方式而且已經選好訂單來源時，讓這個來源接受它
 *
 * @param model 目前的資料
 * @return 寫入的副作用；不能送出時是原本的資料
 */
private fun OrderEditDependencies.submitOption(model: OrderEditModel): OrderEditStep {
    val option = model.addOption
    val session = model.session
    if (model.phase != OrderEditPhase.Editing || session == null || option == null || !option.form.canSubmit) {
        return model.unchanged()
    }
    val orderSource = session.input.orderSource.trimmedWhitespace()
    val linkedSource = orderSource.takeIf { option.kind == OrderEditOptionKind.PAYMENT_METHOD && it.isNotEmpty() }
    return OrderEditStep(
        model.copy(addOption = option.copy(form = option.form.saving())),
        effects = listOf(addLookupOption(option.kind, option.form.addition, linkedSource)),
    )
}

/**
 * 關閉新增表單；有輸入時先確認
 *
 * @param model 目前的資料
 * @return 處理後的結果
 */
private fun cancelOption(model: OrderEditModel): OrderEditStep {
    val option = model.addOption ?: return model.unchanged()
    val form = option.form.closing()
    return model.copy(addOption = form?.let { option.copy(form = it) }).step()
}

/**
 * 離開新增表單，不詢問；寫入中的選項留到寫入結束
 *
 * @param model 目前的資料
 * @return 處理後的結果
 */
private fun leaveOption(model: OrderEditModel): OrderEditStep {
    val option = model.addOption ?: return model.unchanged()
    return model.copy(addOption = null, pendingOption = option.takeIf { it.form.isSaving }).step()
}

/**
 * 新增失敗：表單還開著時在表單說明，已經離開時由訂單表單說明
 *
 * @param model 目前的資料
 * @return 處理後的結果
 */
private fun optionFailed(model: OrderEditModel): OrderEditStep = if (model.pendingOption != null) {
    model.copy(pendingOption = null, problem = OrderEditProblem.OPTION_NOT_ADDED).step()
} else {
    model.updatingOption { it.failed(LookupFormProblem.SAVE_FAILED) }
}

/**
 * 新增成功：選起新的選項並關閉表單與選擇器；使用者已經離開新增表單時只更新可以選的選項
 *
 * @param model 目前的資料
 * @param intent 新增的結果
 * @return 選好之後的結果
 */
private fun OrderEditDependencies.optionAdded(model: OrderEditModel, intent: OptionAdded): OrderEditStep {
    val session = model.session
    if (model.phase != OrderEditPhase.Editing || session == null) return model.unchanged()
    val reference = model.reference.readingCatalog(LookupCatalogReadResult(intent.catalog, emptyMap()))
    // 離開之後使用者可能已經選了別的，表單內容不能自己改變
    if (model.pendingOption != null) return model.copy(reference = reference, pendingOption = null).step()
    val updated = session.applyingAddedOption(
        kind = intent.kind,
        name = intent.name,
        orderSourceName = intent.orderSourceName,
        catalog = intent.catalog,
        collator = nameCollator,
    )
    return model
        .copy(
            session = updated,
            reference = reference,
            addOption = null,
            presentedPicker = null,
        ).step()
}
