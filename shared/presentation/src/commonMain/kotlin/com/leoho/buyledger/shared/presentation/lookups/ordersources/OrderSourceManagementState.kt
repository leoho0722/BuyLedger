package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/**
 * 訂單來源管理畫面的狀態
 *
 * @property names 訂單來源名稱，依主檔讀到的順序
 * @property hasLoaded 是否成功讀到過訂單來源
 * @property hasLoadFailed 最近一次讀取訂單來源是否失敗；失敗時清單仍是上一次讀到的內容
 * @property form 開啟中的新增或編輯表單；沒開啟時為 `null`
 * @property deletionCandidate 正在確認刪除的訂單來源名稱；沒有時為 `null`
 * @property notice 要告知使用者的失敗；沒有時為 `null`。表單開著時保留在這裡，平台等表單與確認框都關閉後才顯示
 */
public data class OrderSourceManagementState(
    val names: List<String>,
    val hasLoaded: Boolean,
    val hasLoadFailed: Boolean,
    val form: OrderSourceForm?,
    val deletionCandidate: String?,
    val notice: OrderSourceNotice?,
)

/** 沒有表單可以顯示原因的失敗 */
public enum class OrderSourceNotice {

    /** 刪除失敗，清單沒有改變 */
    DELETE_FAILED,

    /** 讀不到目前的訂單來源、費用項目或付款方式，沒有開啟編輯表單 */
    CANNOT_OPEN,

    /** 要編輯的訂單來源已經在別處刪除，沒有開啟編輯表單 */
    REMOVED_ELSEWHERE,
}

/** 開啟中的表單 */
public sealed interface OrderSourceForm {

    /**
     * 新增訂單來源
     *
     * @property form 名稱輸入
     */
    public data class Addition(val form: LookupAddForm) : OrderSourceForm

    /**
     * 編輯訂單來源
     *
     * @property form 名稱、費用與接受的付款方式
     */
    public data class Editing(val form: OrderSourceEditForm) : OrderSourceForm
}

/**
 * 編輯訂單來源的表單
 *
 * @property originalName 編輯前的名稱
 * @property name 輸入中的名稱，保留使用者輸入的空白
 * @property fees 訂單來源自身的費用，依加入的順序
 * @property canAddFee 是否還有可以加入自身費用的費用項目
 * @property acceptedPaymentMethods 接受的付款方式與各自的費用，依加入的順序
 * @property canAddAcceptedPaymentMethod 是否還有可以接受的付款方式
 * @property isSaving 是否正在存檔；存檔途中不能修改、關閉或再次送出
 * @property isDiscardConfirmationPresented 是否正在確認捨棄變更
 * @property isMergeConfirmationPresented 是否正在詢問要不要併入同名的訂單來源
 * @property rejection 上次送出被業務規則擋下的原因；修改任一欄位後清掉
 * @property problem 上次存檔沒有成功、而且和業務規則無關的原因
 * @property hasUnsavedChanges 要保存的內容和開啟表單時是否不同
 * @property draft 輸入與開啟表單時的主檔，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class OrderSourceEditForm internal constructor(
    val originalName: String,
    val name: String,
    val fees: List<OrderSourceFeeRow>,
    val canAddFee: Boolean,
    val acceptedPaymentMethods: List<OrderSourcePaymentRow>,
    val canAddAcceptedPaymentMethod: Boolean,
    val isSaving: Boolean,
    val isDiscardConfirmationPresented: Boolean,
    val isMergeConfirmationPresented: Boolean,
    val rejection: OrderSourceFormRejection?,
    val problem: LookupFormProblem?,
    val hasUnsavedChanges: Boolean,
    internal val draft: OrderSourceDraft,
) {

    /** 是否可以送出；衝突之後要先載入最新內容或關閉表單 */
    public val canSubmit: Boolean
        get() = !isSaving && (problem == null || problem == LookupFormProblem.SAVE_FAILED)
}

/**
 * 表單上的一筆費用
 *
 * @property feeItemName 費用項目名稱，同一清單內不重複
 * @property calculation 費用項目的計算方式，決定 [value] 的單位；主檔沒有這個費用項目時是固定金額
 * @property value 正規化十進位字串：比例是百分比 (5 是 5%)，固定金額是新台幣金額
 * @property options 這一列可以改選的費用項目名稱，依名稱排序
 */
public data class OrderSourceFeeRow(
    val feeItemName: String,
    val calculation: FeeCalculation,
    val value: String,
    val options: List<String>,
)

/**
 * 表單上一個接受的付款方式
 *
 * @property paymentMethodName 付款方式名稱，接受清單內不重複
 * @property options 這一列可以改選的付款方式名稱，依名稱排序
 * @property fees 這個付款方式底下的費用，依加入的順序
 * @property canAddFee 是否還有可以加在這個付款方式底下的費用項目
 */
public data class OrderSourcePaymentRow(
    val paymentMethodName: String,
    val options: List<String>,
    val fees: List<OrderSourceFeeRow>,
    val canAddFee: Boolean,
)

/** 訂單來源表單送出被業務規則擋下的原因 */
public sealed interface OrderSourceFormRejection {

    /** 名稱去掉頭尾空白後是空的 */
    public data object EmptyName : OrderSourceFormRejection

    /**
     * 同一個費用項目同時設在訂單來源自身與某個接受的付款方式
     *
     * @property feeItemName 費用項目名稱
     */
    public data class FeeItemOnSourceAndPaymentMethod(val feeItemName: String) : OrderSourceFormRejection

    /**
     * 同一個費用清單裡有重複的費用項目
     *
     * @property feeItemName 費用項目名稱
     */
    public data class DuplicateFeeItem(val feeItemName: String) : OrderSourceFormRejection

    /**
     * 接受清單裡有重複的付款方式
     *
     * @property paymentMethodName 付款方式名稱
     */
    public data class DuplicateAcceptedPaymentMethod(val paymentMethodName: String) : OrderSourceFormRejection

    /**
     * 費用引用了主檔沒有的費用項目
     *
     * @property feeItemName 費用項目名稱
     */
    public data class UnknownFeeItem(val feeItemName: String) : OrderSourceFormRejection

    /**
     * 接受了主檔沒有的付款方式
     *
     * @property paymentMethodName 付款方式名稱
     */
    public data class UnknownPaymentMethod(val paymentMethodName: String) : OrderSourceFormRejection

    /**
     * 費用的數值超出它的計算方式允許的範圍
     *
     * @property feeItemName 費用項目名稱
     */
    public data class InvalidFeeValue(val feeItemName: String) : OrderSourceFormRejection

    /** 改名的新名稱已被另一個訂單來源使用 */
    public data object NameAlreadyUsed : OrderSourceFormRejection
}
