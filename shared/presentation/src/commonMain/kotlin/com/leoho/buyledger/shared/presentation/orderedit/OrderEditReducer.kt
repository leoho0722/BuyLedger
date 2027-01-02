package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer

/**
 * 訂單表單的規則：開啟、關閉、儲存與衝突；欄位與新增選項由其他檔案處理
 *
 * @property seed 開啟表單的方式
 * @property dependencies 副作用使用的介面
 */
internal class OrderEditReducer(private val seed: OrderEditSeed, private val dependencies: OrderEditDependencies) :
    Reducer<OrderEditState, OrderEditIntent, OrderEditOutput> {

    /**
     * 讀取內容之前的狀態
     *
     * @return 讀取中的狀態
     */
    override fun initialState(): OrderEditState = render(OrderEditModel(seed))

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新狀態、副作用與輸出
     */
    override fun reduce(
        state: OrderEditState,
        intent: OrderEditIntent,
    ): Next<OrderEditState, OrderEditIntent, OrderEditOutput> {
        val step = handle(state.model, intent)
        val model = step.model.rememberingPaymentMethod()
        val next = if (model === state.model) state else render(model)
        return Next(next, step.effects, step.outputs)
    }

    /**
     * 由資料算出畫面狀態
     *
     * @param model reducer 保存的資料
     * @return 畫面狀態
     */
    private fun render(model: OrderEditModel): OrderEditState =
        OrderEditState(model.toContent(dependencies.nameCollator), model)

    /**
     * 記下目前付款方式的分類；選擇、換主檔與還原草稿都會經過這裡，不用各自記錄
     *
     * @return 更新後的資料；沒有改變時是原本的資料
     */
    private fun OrderEditModel.rememberingPaymentMethod(): OrderEditModel {
        val remembered = session?.rememberingPaymentMethod(reference.catalog)
        return if (remembered === session) this else copy(session = remembered)
    }

    /**
     * 依意圖的種類處理
     *
     * @param model 目前的資料
     * @param intent 要處理的意圖
     * @return 處理後的結果
     */
    private fun handle(model: OrderEditModel, intent: OrderEditIntent): OrderEditStep = when (intent) {
        Started -> OrderEditStep(
            model,
            effects = listOf(dependencies.openForm(model.seed)) + dependencies.observeReferences(),
        )

        is Opened -> opened(model, intent)

        OpenFailed -> model.whileLoading(OrderEditPhase.LoadFailed)

        OpenFoundMissing -> model.whileLoading(OrderEditPhase.Missing)

        OpenFoundSourcesChanged -> model.whileLoading(OrderEditPhase.SourcesChanged)

        OpenFoundAlreadySaved -> alreadySaved(model)

        OrderEditIntent.RetryRequested -> retry(model)

        is CatalogReceived -> model.withReference { it.readingCatalog(intent.result) }

        is UsedNamesReceived -> model.withReference {
            it.copy(usedNames = intent.names, isOrdersLoadFailed = false)
        }

        OrdersLoadFailed -> model.withReference { it.copy(isOrdersLoadFailed = true) }

        is CampaignsReceived -> model.withReference {
            it.copy(campaignNames = intent.ongoingNames, isCampaignsLoadFailed = false)
        }

        CampaignsLoadFailed -> model.withReference { it.copy(isCampaignsLoadFailed = true) }

        is CurrencyCodesReceived -> model.withReference { it.copy(currencyCodes = intent.codes) }

        OrderEditIntent.CancelTapped -> cancel(model)

        OrderEditIntent.DiscardConfirmed ->
            if (model.isDiscardConfirmationPresented && model.phase == OrderEditPhase.Editing) {
                close(model)
            } else {
                model.unchanged()
            }

        OrderEditIntent.DiscardCancelled -> model.copy(isDiscardConfirmationPresented = false).step()

        OrderEditIntent.SaveTapped -> save(model)

        SaveSucceeded -> saved(model)

        is SaveFailed -> saveFailed(model, intent)

        is SaveConflicted -> conflicted(model, intent.current)

        SaveFoundDeleted -> model.whileSaving(OrderEditPhase.Deleted)

        SaveFoundSourcesChanged -> model.whileSaving(OrderEditPhase.SourcesChanged)

        OrderEditIntent.ProblemDismissed -> model.copy(problem = null).step()

        OrderEditIntent.ConflictContinueTapped -> continueOnCurrent(model)

        OrderEditIntent.ConflictDiscardTapped ->
            if (model.phase is OrderEditPhase.Conflict) close(model) else model.unchanged()

        is OrderEditIntent.AddOptionTapped,
        is OrderEditIntent.AddOptionNameChanged,
        is OrderEditIntent.AddOptionCardlessChanged,
        is OrderEditIntent.AddOptionBankTransferChanged,
        OrderEditIntent.AddOptionSubmitted,
        OrderEditIntent.AddOptionCancelTapped,
        OrderEditIntent.AddOptionLeft,
        OrderEditIntent.AddOptionDiscardConfirmed,
        OrderEditIntent.AddOptionDiscardCancelled,
        is OptionAdded,
        AddOptionFailed,
        -> dependencies.reduceAddOption(model, intent)

        else -> dependencies.reduceForm(model, intent)
    }

    /**
     * 套用讀到的內容
     *
     * @param model 目前的資料
     * @param intent 讀到的內容
     * @return 可以編輯的表單；已經關閉時忽略
     */
    private fun opened(model: OrderEditModel, intent: Opened): OrderEditStep {
        if (model.phase != OrderEditPhase.Loading) return model.unchanged()
        return model
            .copy(
                phase = OrderEditPhase.Editing,
                session = intent.session,
                reference = model.reference.readingCatalog(intent.catalog),
                unavailablePhotoCount = intent.unavailablePhotoCount,
            ).step()
    }

    /**
     * 重新讀取失敗的內容
     *
     * @param model 目前的資料
     * @return 重新讀取的副作用；沒有失敗時是原本的資料
     */
    private fun retry(model: OrderEditModel): OrderEditStep = when {
        model.phase == OrderEditPhase.LoadFailed -> OrderEditStep(
            model.copy(phase = OrderEditPhase.Loading),
            effects = listOf(dependencies.openForm(model.seed), dependencies.reloadReferences()),
        )

        model.phase == OrderEditPhase.Editing && model.reference.isInitialLoadFailed ->
            OrderEditStep(model, effects = listOf(dependencies.reloadReferences()))

        else -> model.unchanged()
    }

    /**
     * 使用者要求關閉表單
     *
     * @param model 目前的資料
     * @return 關閉、顯示捨棄確認，或存檔與衝突時不動作
     */
    private fun cancel(model: OrderEditModel): OrderEditStep = when (model.phase) {
        OrderEditPhase.Loading,
        OrderEditPhase.LoadFailed,
        OrderEditPhase.Missing,
        OrderEditPhase.Deleted,
        OrderEditPhase.SourcesChanged,
        -> close(model)

        OrderEditPhase.Editing -> when {
            model.isAddingOption || model.isDiscardConfirmationPresented -> model.unchanged()
            model.session?.isDirty == true -> model.copy(isDiscardConfirmationPresented = true).step()
            else -> close(model)
        }

        OrderEditPhase.Saving,
        OrderEditPhase.Saved,
        OrderEditPhase.Closed,
        is OrderEditPhase.Conflict,
        -> model.unchanged()
    }

    /**
     * 關閉表單並刪除暫存照片
     *
     * @param model 目前的資料
     * @return 已關閉的表單
     */
    private fun close(model: OrderEditModel): OrderEditStep {
        val closed = model.copy(
            phase = OrderEditPhase.Closed,
            presentedPicker = null,
            addOption = null,
            isDiscardConfirmationPresented = false,
            problem = null,
            conflictCurrent = null,
        )
        return OrderEditStep(
            closed,
            effects = dependencies.discardPhotos(
                model.currentSession
                    ?.input
                    ?.stagedPaths
                    .orEmpty(),
            ),
            outputs = listOf(OrderEditOutput.CloseRequested),
        )
    }

    /**
     * 儲存訂單；缺少必填欄位、折抵超過收款金額或照片還在處理時不寫入
     *
     * @param model 目前的資料
     * @return 寫入的副作用；不能儲存時是原本的資料
     */
    private fun save(model: OrderEditModel): OrderEditStep {
        val session = model.session
        val canSave = model.phase == OrderEditPhase.Editing &&
            session != null &&
            !model.isAddingOption &&
            !model.isDiscardConfirmationPresented &&
            !model.isImportingPhotos &&
            session.canSave(model.reference.catalog)
        if (!canSave) return model.unchanged()
        val request = session.saveRequest(model.reference.catalog)
        return OrderEditStep(
            model.copy(
                phase = OrderEditPhase.Saving,
                presentedPicker = null,
                problem = null,
                unsavedStagedPaths = emptyList(),
            ),
            effects = listOf(dependencies.saveForm(request)),
        )
    }

    /**
     * 寫入成功；這次寫入沒有帶到的暫存照片不會再用到
     *
     * @param model 目前的資料
     * @return 結束的表單；不在存檔中時是原本的資料
     */
    private fun saved(model: OrderEditModel): OrderEditStep {
        val session = model.session
        if (model.phase != OrderEditPhase.Saving || session == null) return model.unchanged()
        return finishSaved(model, session.mode, model.unsavedStagedPaths)
    }

    /**
     * 還原的草稿已經寫入，和寫入成功時一樣結束；寫進訂單的照片已經移走，草稿裡其餘的暫存照片不會再用到
     *
     * @param model 目前的資料
     * @return 結束的表單；已經關閉時是原本的資料
     */
    private fun alreadySaved(model: OrderEditModel): OrderEditStep {
        val session = model.currentSession
        if (model.phase != OrderEditPhase.Loading || session == null) return model.unchanged()
        return finishSaved(model, session.mode, session.input.stagedPaths)
    }

    /**
     * 結束已經寫入的表單
     *
     * @param model 目前的資料
     * @param mode 寫入的方式
     * @param unusedStagedPaths 不會再用到的暫存照片
     * @return 不能再送出的表單、寫入的輸出，以及刪除暫存照片的副作用
     */
    private fun finishSaved(
        model: OrderEditModel,
        mode: OrderEditMode,
        unusedStagedPaths: List<String>,
    ): OrderEditStep {
        val output = when (mode) {
            is OrderEditMode.New -> OrderEditOutput.OrderCreated(mode.orderId)
            is OrderEditMode.Existing -> OrderEditOutput.OrderUpdated(mode.base.id)
            is OrderEditMode.Merge -> OrderEditOutput.OrdersMerged(mode.orderId, mode.sources.map { it.id })
        }
        return OrderEditStep(
            model.copy(phase = OrderEditPhase.Saved),
            effects = dependencies.discardPhotos(unusedStagedPaths),
            outputs = listOf(output),
        )
    }

    /**
     * 寫入失敗，保留表單與輸入
     *
     * @param model 目前的資料
     * @param failure 失敗的原因，與編號已被使用時的新編號
     * @return 可以再次儲存的表單
     */
    private fun saveFailed(model: OrderEditModel, failure: SaveFailed): OrderEditStep {
        val session = model.session
        if (model.phase != OrderEditPhase.Saving || session == null) return model.unchanged()
        val mode = session.mode
        val replacementOrderId = failure.replacementOrderId
        val nextMode = when {
            replacementOrderId == null -> mode
            mode is OrderEditMode.New -> mode.copy(orderId = replacementOrderId)
            mode is OrderEditMode.Merge -> mode.copy(orderId = replacementOrderId)
            else -> mode
        }
        val problem = when {
            failure.isPhotoUnavailable -> OrderEditProblem.PHOTO_UNAVAILABLE
            mode is OrderEditMode.Merge -> OrderEditProblem.MERGE_FAILED
            else -> OrderEditProblem.SAVE_FAILED
        }
        return model
            .copy(
                phase = OrderEditPhase.Editing,
                session = session.copy(mode = nextMode),
                problem = problem,
            ).step()
    }

    /**
     * 訂單在開啟表單之後改過
     *
     * @param model 目前的資料
     * @param current 目前的訂單
     * @return 列出不同欄位的衝突狀態
     */
    private fun conflicted(model: OrderEditModel, current: OrderSnapshot): OrderEditStep {
        val session = model.session
        if (model.phase != OrderEditPhase.Saving || session == null) return model.unchanged()
        return model
            .copy(
                phase = OrderEditPhase.Conflict(session.conflictFields(current)),
                conflictCurrent = current,
            ).step()
    }

    /**
     * 以目前的內容為基底繼續，只保留使用者改過的欄位
     *
     * @param model 目前的資料
     * @return 可以再次儲存的表單
     */
    private fun continueOnCurrent(model: OrderEditModel): OrderEditStep {
        val session = model.session
        val current = model.conflictCurrent
        if (model.phase !is OrderEditPhase.Conflict || session == null || current == null) return model.unchanged()
        val rebased = session.continuing(current, model.reference.catalog, dependencies.nameCollator)
        return model
            .copy(
                phase = OrderEditPhase.Editing,
                session = rebased.session,
                conflictCurrent = null,
                unavailablePhotoCount = rebased.unavailablePhotoCount,
            ).step()
    }

    /**
     * 讀取中才切換階段
     *
     * @param phase 讀取的結果
     * @return 切換後的結果
     */
    private fun OrderEditModel.whileLoading(phase: OrderEditPhase): OrderEditStep =
        if (this.phase == OrderEditPhase.Loading) copy(phase = phase).step() else unchanged()

    /**
     * 存檔中才切換階段
     *
     * @param phase 寫入的結果
     * @return 切換後的結果
     */
    private fun OrderEditModel.whileSaving(phase: OrderEditPhase): OrderEditStep =
        if (this.phase == OrderEditPhase.Saving) copy(phase = phase).step() else unchanged()

    /**
     * 更新參考資料，不動使用者的輸入
     *
     * @param change 對參考資料的修改
     * @return 更新後的結果
     */
    private fun OrderEditModel.withReference(change: (OrderEditReference) -> OrderEditReference): OrderEditStep =
        copy(reference = change(reference)).step()
}
