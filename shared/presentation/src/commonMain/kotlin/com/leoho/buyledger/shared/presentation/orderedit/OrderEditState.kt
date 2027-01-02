package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm

/**
 * 訂單表單的狀態
 *
 * @property content 畫面要顯示的內容，由 [model] 算出
 * @property model 使用者的輸入、參考資料與基底，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class OrderEditState internal constructor(
    val content: OrderEditContent,
    internal val model: OrderEditModel,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 畫面要顯示的內容
     */
    public constructor(content: OrderEditContent) : this(content, OrderEditModel(OrderEditSeed.New(null)))

    /** 目前可以保存的草稿；還沒讀到內容，或表單結束後不需要還原時為 `null` */
    public val draft: OrderDraft?
        get() = model.makeDraft()
}

/**
 * 訂單表單顯示的內容
 *
 * @property phase 表單目前的階段
 * @property isNewOrder 標題是否為新增訂單；合併確認也算新增
 * @property editor 表單欄位與選項；還沒讀到內容時為 `null`
 * @property presentedPicker 目前開啟的選擇器，一次只有一個；沒有時為 `null`
 * @property addOption 正在新增的主檔選項；沒有時為 `null`
 * @property isDiscardConfirmationPresented 是否正在確認捨棄修改
 * @property problem 沒有存成功的原因，包含離開之後才新增失敗的選項；沒有失敗或重新儲存後是 `null`
 * @property isReferenceLoadFailed 訂單清單、開團清單或任何一種主檔從未讀取成功，選項可能不完整，畫面提供重試
 */
public data class OrderEditContent(
    val phase: OrderEditPhase,
    val isNewOrder: Boolean,
    val editor: OrderEditEditor?,
    val presentedPicker: OrderEditPicker?,
    val addOption: OrderEditAddOption?,
    val isDiscardConfirmationPresented: Boolean,
    val problem: OrderEditProblem?,
    val isReferenceLoadFailed: Boolean,
)

/**
 * 表單開啟之後的內容
 *
 * @property form 各欄位目前的值
 * @property options 各選擇器可以選的內容
 * @property flags 由欄位算出的畫面狀態
 * @property photos 照片區塊的內容
 * @property originalDisplayId 編輯中的訂單顯示編號；新增與合併確認時為 `null`
 */
public data class OrderEditEditor(
    val form: OrderEditForm,
    val options: OrderEditOptions,
    val flags: OrderEditFlags,
    val photos: OrderEditPhotoSection,
    val originalDisplayId: String?,
)

/** 表單的階段 */
public sealed interface OrderEditPhase {

    /** 正在讀取要編輯的內容 */
    public data object Loading : OrderEditPhase

    /** 使用者可以修改與儲存 */
    public data object Editing : OrderEditPhase

    /** 正在儲存；欄位不能修改，也不能關閉 */
    public data object Saving : OrderEditPhase

    /** 已經儲存，等宿主關閉表單；不能再送出 */
    public data object Saved : OrderEditPhase

    /** 已經要求關閉，等宿主關閉表單 */
    public data object Closed : OrderEditPhase

    /** 開啟時訂單或合併來源已不存在，只能關閉 */
    public data object Missing : OrderEditPhase

    /** 讀取失敗，可以重試或關閉 */
    public data object LoadFailed : OrderEditPhase

    /**
     * 訂單已在別處更新，這次沒有儲存
     *
     * @property fields 目前的訂單和開啟時不同的欄位；只有表單上看不到的內容不同時是空清單
     */
    public data class Conflict(val fields: List<OrderConflictField>) : OrderEditPhase

    /** 儲存時訂單已被刪除，這次沒有儲存，只能關閉 */
    public data object Deleted : OrderEditPhase

    /** 合併的來源訂單已更新，或要保留的照片已不在來源，只能關閉 */
    public data object SourcesChanged : OrderEditPhase
}

/** 沒有存成功的原因 */
public enum class OrderEditProblem {

    /** 訂單沒有儲存 */
    SAVE_FAILED,

    /** 合併後的訂單沒有儲存 */
    MERGE_FAILED,

    /** 要沿用的照片檔案遺失或毀損，訂單沒有儲存；使用者移除無法顯示的照片之後才能儲存 */
    PHOTO_UNAVAILABLE,

    /** 使用者離開新增表單之後才寫入失敗，主檔選項沒有新增；訂單的輸入不變 */
    OPTION_NOT_ADDED,
}

/** 訂單表單的選擇器 */
public enum class OrderEditPicker {

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 商品類別 */
    CATEGORY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,

    /** 開團；合併相關的訂單才使用，可以複選 */
    CAMPAIGN,

    /** 幣別 */
    CURRENCY,

    /** 要加入的其他費用項目 */
    FEE_ITEM,
}

/** 可以在表單裡新增的主檔種類 */
public enum class OrderEditOptionKind {

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 商品類別 */
    CATEGORY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,
}

/**
 * 正在新增的主檔選項
 *
 * @property kind 主檔種類
 * @property form 新增表單的輸入與狀態
 */
public data class OrderEditAddOption(val kind: OrderEditOptionKind, val form: LookupAddForm)
