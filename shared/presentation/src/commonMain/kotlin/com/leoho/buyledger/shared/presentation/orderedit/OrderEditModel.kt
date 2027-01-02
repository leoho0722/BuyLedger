package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.OrderSnapshot

/**
 * reducer 保存的全部資料
 *
 * @property seed 開啟表單的方式
 * @property phase 表單的階段
 * @property session 編輯中的輸入與基底；還沒讀到時為 `null`
 * @property reference 主檔、開團、幣別與訂單用過的名稱；重新讀取不影響 [session]
 * @property presentedPicker 目前開啟的選擇器
 * @property addOption 正在新增的主檔選項
 * @property pendingOption 使用者已經離開新增表單、但還在寫入的主檔選項；和 [addOption] 不會同時存在
 * @property isDiscardConfirmationPresented 是否正在確認捨棄修改
 * @property problem 沒有存成功的原因，包含離開之後才新增失敗的選項
 * @property conflictCurrent 衝突時讀到的目前訂單
 * @property failedImportCount 最近一批照片處理失敗的張數
 * @property unavailablePhotoCount 因為已經無法取得而移除的照片張數
 * @property importingBatchCount 還在處理的照片批次數；使用者可以在前一批完成之前再挑一批
 * @property unsavedStagedPaths 存檔途中才加入、這次寫入沒有帶到的暫存照片路徑
 */
internal data class OrderEditModel(
    val seed: OrderEditSeed,
    val phase: OrderEditPhase = OrderEditPhase.Loading,
    val session: OrderEditSession? = null,
    val reference: OrderEditReference = OrderEditReference(),
    val presentedPicker: OrderEditPicker? = null,
    val addOption: OrderEditAddOption? = null,
    val pendingOption: OrderEditAddOption? = null,
    val isDiscardConfirmationPresented: Boolean = false,
    val problem: OrderEditProblem? = null,
    val conflictCurrent: OrderSnapshot? = null,
    val failedImportCount: Int = 0,
    val unavailablePhotoCount: Int = 0,
    val importingBatchCount: Int = 0,
    val unsavedStagedPaths: List<String> = emptyList(),
) {

    /** 是否還有照片在處理；處理完之前不能儲存 */
    val isImportingPhotos: Boolean
        get() = importingBatchCount > 0

    /** 是否還有選項沒有新增完；期間不能儲存或關閉表單，寫入失敗時才有畫面可以說明 */
    val isAddingOption: Boolean
        get() = addOption != null || pendingOption != null

    /** 編輯中的內容；還原中還沒套用時是草稿保存的內容，沒有內容時為 `null` */
    val currentSession: OrderEditSession?
        get() = session ?: (seed as? OrderEditSeed.Restored)?.draft?.session

    /**
     * 目前可以保存的草稿
     *
     * 還原中與讀取失敗時保留原本的草稿，行程再次終止時不會遺失。存好之後宿主可能還沒關閉表單，行程就終止，
     * 所以仍保留草稿，還原時直接結束，不會再寫一次
     *
     * @return 還要保存時是草稿，其他情況是 `null`
     */
    fun makeDraft(): OrderDraft? = when (phase) {
        OrderEditPhase.Editing, is OrderEditPhase.Conflict ->
            session?.let { OrderDraft(it, OrderDraftProgress.EDITING) }

        OrderEditPhase.Saving -> session?.let { OrderDraft(it, OrderDraftProgress.SAVING) }

        OrderEditPhase.Saved -> currentSession?.let { OrderDraft(it, OrderDraftProgress.SAVED) }

        OrderEditPhase.Loading, OrderEditPhase.LoadFailed -> (seed as? OrderEditSeed.Restored)?.draft

        else -> null
    }
}

/**
 * 一次編輯的內容；草稿只保存這些
 *
 * @property mode 儲存的方式與基底
 * @property input 使用者的輸入
 * @property initial 開啟時的輸入，用來判斷哪些欄位改過
 * @property hasEditedPhotos 是否刪除或加入過照片
 * @property needsPaymentMethodSelection 付款方式不被訂單來源接受而清空，重新選擇之前不能儲存
 * @property knownPaymentMethod 目前付款方式最近一次在主檔裡的名稱與分類；主檔之後刪除或改名時沿用
 */
internal data class OrderEditSession(
    val mode: OrderEditMode,
    val input: OrderEditInput,
    val initial: OrderEditInput,
    val hasEditedPhotos: Boolean = false,
    val needsPaymentMethodSelection: Boolean = false,
    val knownPaymentMethod: PaymentMethodInfo? = null,
)

/** 儲存的方式與基底 */
internal sealed interface OrderEditMode {

    /**
     * 新增訂單
     *
     * @property orderId 儲存時使用的訂單編號
     */
    data class New(val orderId: String) : OrderEditMode

    /**
     * 更新現有的訂單
     *
     * @property base 開啟表單時讀到的訂單
     * @property basePhotoHashes 開啟表單時讀到的照片雜湊，依顯示順序
     */
    data class Existing(val base: LedgerOrder, val basePhotoHashes: List<String>) : OrderEditMode

    /**
     * 新增合併後的訂單
     *
     * @property orderId 儲存時使用的訂單編號
     * @property sources 計算草稿時讀到的來源訂單，主訂單在前
     */
    data class Merge(val orderId: String, val sources: List<LedgerOrder>) : OrderEditMode
}

/**
 * 表單的參考資料
 *
 * @property catalog 主檔；開啟表單前是空的
 * @property usedNames 現有訂單用過的名稱；訂單清單還沒成功讀到時為 `null`
 * @property campaignNames 收單中的開團名稱；開團清單還沒成功讀到時為 `null`
 * @property currencyCodes 快取的幣別清單；沒有快取時是空清單
 * @property isOrdersLoadFailed 最近一次讀取訂單清單是否失敗
 * @property isCampaignsLoadFailed 最近一次讀取開團清單是否失敗
 * @property readCatalogKinds 曾經讀取成功的主檔種類
 * @property failedCatalogKinds 最近一次讀取失敗的主檔種類
 */
internal data class OrderEditReference(
    val catalog: LookupCatalog = LookupCatalog(),
    val usedNames: OrderUsedNames? = null,
    val campaignNames: List<String>? = null,
    val currencyCodes: List<String> = emptyList(),
    val isOrdersLoadFailed: Boolean = false,
    val isCampaignsLoadFailed: Boolean = false,
    val readCatalogKinds: Set<LookupCatalogKind> = emptySet(),
    val failedCatalogKinds: Set<LookupCatalogKind> = emptySet(),
) {

    /** 訂單清單、開團清單或任何一種主檔從未讀取成功，而且最近一次失敗 */
    val isInitialLoadFailed: Boolean
        get() = (usedNames == null && isOrdersLoadFailed) ||
            (campaignNames == null && isCampaignsLoadFailed) ||
            failedCatalogKinds.any { it !in readCatalogKinds }
}

/**
 * 現有訂單用過、不重複的名稱
 *
 * @property orderSources 訂單來源
 * @property categories 商品類別
 * @property reconciliationStatuses 對帳狀態
 */
internal data class OrderUsedNames(
    val orderSources: List<String> = emptyList(),
    val categories: List<String> = emptyList(),
    val reconciliationStatuses: List<String> = emptyList(),
)
