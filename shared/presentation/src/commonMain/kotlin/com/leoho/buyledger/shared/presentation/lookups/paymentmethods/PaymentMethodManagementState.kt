package com.leoho.buyledger.shared.presentation.lookups.paymentmethods

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/**
 * 付款方式管理畫面的狀態
 *
 * [form] 與 [deletionCandidate] 不會同時有值
 *
 * [correction] 只在編輯表單送出後等待確認時有值，這時 [form] 仍開著並保留輸入，平台在表單上顯示確認
 *
 * 等待確認期間不能修改、關閉或再次送出表單
 *
 * [notice] 在 [form] 開著時保留在這裡，由平台在 sheet 關閉後才顯示
 *
 * @property content 清單要顯示的內容
 * @property form 開啟中的表單；沒有時是 `null`
 * @property correction 等待使用者確認的回溯更正；沒有時是 `null`
 * @property deletionCandidate 正在確認刪除的付款方式名稱；沒有時是 `null`
 * @property notice 還沒關閉的失敗通知；沒有時是 `null`
 */
public data class PaymentMethodManagementState(
    val content: PaymentMethodManagementContent,
    val form: PaymentMethodManagementForm?,
    val correction: PaymentMethodCorrection?,
    val deletionCandidate: String?,
    val notice: PaymentMethodManagementNotice?,
)

/** 清單顯示的內容 */
public sealed interface PaymentMethodManagementContent {

    /** 第一次讀取還沒有結果 */
    public data object Loading : PaymentMethodManagementContent

    /** 還沒有讀到任何內容就失敗了；重試途中也是，讀取成功後才離開 */
    public data object Failed : PaymentMethodManagementContent

    /**
     * 讀到的付款方式
     *
     * @property items 依主檔順序排列的付款方式；沒有項目時是空清單
     * @property isRefreshFailed 最近一次讀取是否失敗；失敗時 [items] 是之前讀到的內容
     */
    public data class Loaded(
        val items: List<PaymentMethodItem>,
        val isRefreshFailed: Boolean,
    ) : PaymentMethodManagementContent
}

/**
 * 清單的一列
 *
 * @property name 付款方式名稱
 * @property isCardless 是否顯示無卡分類；同名時取第一筆
 * @property isBankTransfer 是否顯示銀行匯款分類；同名時取第一筆
 */
public data class PaymentMethodItem(val name: String, val isCardless: Boolean, val isBankTransfer: Boolean)

/** 畫面上開啟的表單 */
public sealed interface PaymentMethodManagementForm {

    /**
     * 新增付款方式
     *
     * @property form 新增表單
     */
    public data class Add(val form: LookupAddForm) : PaymentMethodManagementForm

    /**
     * 編輯付款方式
     *
     * @property form 編輯表單
     */
    public data class Edit(val form: PaymentMethodEditForm) : PaymentMethodManagementForm
}

/**
 * 編輯表單
 *
 * [problem] 是 [LookupFormProblem.CHANGED_ELSEWHERE] 或 [LookupFormProblem.RELOAD_FAILED] 時可以要求載入最新內容
 *
 * @property originalName 開啟表單時讀到的名稱
 * @property originalIsCardless 開啟表單時讀到的無卡分類
 * @property originalIsBankTransfer 開啟表單時讀到的銀行匯款分類
 * @property name 輸入中的名稱，保留使用者輸入的空白
 * @property isCardless 輸入中的無卡分類
 * @property isBankTransfer 輸入中的銀行匯款分類
 * @property isSaving 是否正在存檔；存檔途中不能修改、關閉或再次送出
 * @property isDiscardConfirmationPresented 是否正在確認捨棄輸入
 * @property problem 上次存檔失敗的原因；沒有失敗或重新送出後是 `null`
 */
public data class PaymentMethodEditForm(
    val originalName: String,
    val originalIsCardless: Boolean,
    val originalIsBankTransfer: Boolean,
    val name: String,
    val isCardless: Boolean,
    val isBankTransfer: Boolean,
    val isSaving: Boolean,
    val isDiscardConfirmationPresented: Boolean,
    val problem: LookupFormProblem?,
) {

    /** 是否可以送出：名稱不是空白，而且開啟表單時讀到的內容沒有過期 */
    public val canSubmit: Boolean
        get() = !isSaving &&
            (problem == null || problem == LookupFormProblem.SAVE_FAILED) &&
            name.trimmedWhitespace().isNotEmpty()

    /** 是否有還沒儲存的輸入；名稱多了頭尾空白也算 */
    public val hasUnsavedChanges: Boolean
        get() = nameKey(name) != nameKey(originalName) ||
            isCardless != originalIsCardless ||
            isBankTransfer != originalIsBankTransfer

    /** 寫入時比對用的原本內容 */
    internal val base: PaymentMethodInfo
        get() = PaymentMethodInfo(originalName, PaymentMethodFlags(originalIsCardless, originalIsBankTransfer))

    /** 輸入中的分類 */
    internal val flags: PaymentMethodFlags
        get() = PaymentMethodFlags(isCardless, isBankTransfer)
}

/**
 * 等待使用者確認的回溯更正：分類改變，而且有訂單使用這個付款方式
 *
 * 要寫入的內容就是開啟中的編輯表單
 *
 * @property affectedOrderCount 使用原名稱、要重新計算的訂單筆數
 */
public data class PaymentMethodCorrection(val affectedOrderCount: Int)

/** 沒有表單可以顯示原因的失敗 */
public enum class PaymentMethodManagementNotice {

    /** 刪除失敗，付款方式還在 */
    DELETE_FAILED,

    /** 讀不到付款方式，編輯表單沒有開啟 */
    OPEN_FAILED,

    /** 要編輯的付款方式已經在別處刪除或改名，編輯表單沒有開啟 */
    REMOVED_ELSEWHERE,
}
