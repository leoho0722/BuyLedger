package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice

/**
 * 訂單來源管理畫面的狀態
 *
 * [form] 與 [deletionCandidate] 不會同時有值。[notice] 在 [form] 開著時保留在這裡，由平台在 sheet 關閉後才顯示
 *
 * @property content 清單要顯示的內容
 * @property form 開啟中的表單；沒有時是 `null`
 * @property deletionCandidate 正在確認刪除的訂單來源名稱；沒有時是 `null`
 * @property notice 還沒關閉的失敗通知；沒有時是 `null`
 */
public data class OrderSourceManagementState(
    val content: OrderSourceManagementContent,
    val form: OrderSourceManagementForm?,
    val deletionCandidate: String?,
    val notice: LookupNotice?,
)

/** 清單顯示的內容 */
public sealed interface OrderSourceManagementContent {

    /** 第一次讀取還沒有結果 */
    public data object Loading : OrderSourceManagementContent

    /** 還沒有讀到任何內容就失敗了；重試途中也是，讀取成功後才離開 */
    public data object Failed : OrderSourceManagementContent

    /**
     * 讀到的訂單來源
     *
     * @property items 依主檔順序排列的名稱；沒有項目時是空清單
     * @property isRefreshFailed 最近一次讀取是否失敗；失敗時 [items] 是之前讀到的內容
     */
    public data class Loaded(val items: List<String>, val isRefreshFailed: Boolean) : OrderSourceManagementContent
}

/** 畫面上開啟的表單 */
public sealed interface OrderSourceManagementForm {

    /**
     * 新增訂單來源
     *
     * @property form 新增表單
     */
    public data class Add(val form: LookupAddForm) : OrderSourceManagementForm

    /**
     * 編輯訂單來源
     *
     * @property form 編輯表單
     */
    public data class Edit(val form: OrderSourceEditForm) : OrderSourceManagementForm
}

/**
 * 編輯表單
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
