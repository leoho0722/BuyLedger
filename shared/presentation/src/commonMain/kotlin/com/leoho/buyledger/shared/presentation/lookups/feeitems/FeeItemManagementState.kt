package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.LookupNotice

/**
 * 費用項目管理畫面的狀態
 *
 * [form] 與 [deletionCandidate] 不會同時有值。[notice] 在 [form] 開著時保留在這裡，由平台在 sheet 關閉後才顯示
 *
 * @property content 清單要顯示的內容
 * @property form 開啟中的表單；沒有時是 `null`
 * @property deletionCandidate 正在確認刪除的費用項目名稱；沒有時是 `null`
 * @property notice 還沒關閉的失敗通知；沒有時是 `null`
 * @property catalog 最近一次成功讀到的主檔，開啟新增表單時帶入；只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class FeeItemManagementState internal constructor(
    val content: FeeItemManagementContent,
    val form: FeeItemManagementForm?,
    val deletionCandidate: String?,
    val notice: LookupNotice?,
    internal val catalog: LookupCatalog,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 清單要顯示的內容
     * @param form 開啟中的表單
     * @param deletionCandidate 正在確認刪除的費用項目名稱
     * @param notice 還沒關閉的失敗通知
     */
    public constructor(
        content: FeeItemManagementContent,
        form: FeeItemManagementForm?,
        deletionCandidate: String?,
        notice: LookupNotice?,
    ) : this(content, form, deletionCandidate, notice, LookupCatalog())
}

/** 清單顯示的內容 */
public sealed interface FeeItemManagementContent {

    /** 第一次讀取還沒有結果 */
    public data object Loading : FeeItemManagementContent

    /** 還沒有讀到任何內容就失敗了；重試途中也是，讀取成功後才離開 */
    public data object Failed : FeeItemManagementContent

    /**
     * 讀到的費用項目
     *
     * @property items 依名稱排列的費用項目；沒有項目時是空清單
     * @property isRefreshFailed 最近一次讀取是否失敗；失敗時 [items] 是之前讀到的內容
     */
    public data class Loaded(val items: List<FeeItemRow>, val isRefreshFailed: Boolean) : FeeItemManagementContent
}

/**
 * 清單的一列
 *
 * @property name 費用項目名稱
 * @property calculation 計算方式，決定 [defaultValue] 的單位
 * @property defaultValue 保存的預設值，正規化十進位字串：比例是小數 (0.05 是 5%)，固定金額是新台幣金額
 */
public data class FeeItemRow(
    val name: String,
    val calculation: FeeCalculation,
    val defaultValue: String,
)

/** 畫面上開啟的表單；新增與編輯的欄位相同，共用 [FeeItemForm] */
public sealed interface FeeItemManagementForm {

    /**
     * 新增費用項目
     *
     * @property form 新增表單
     */
    public data class Add(val form: FeeItemForm) : FeeItemManagementForm

    /**
     * 編輯費用項目
     *
     * @property form 編輯表單
     */
    public data class Edit(val form: FeeItemForm) : FeeItemManagementForm
}

/**
 * 新增與編輯共用的表單
 *
 * @property name 輸入中的名稱，保留使用者輸入的空白
 * @property calculation 計算方式，決定 [value] 的單位
 * @property rateBase 比例的計算基準，只在 [showsRateBase] 時顯示
 * @property rounding 尾數處理
 * @property appliesToNewOrders 新訂單是否自動帶入
 * @property isSaving 是否正在存檔；存檔途中不能修改、關閉或再次送出
 * @property isDiscardConfirmationPresented 是否正在確認捨棄變更
 * @property isMergeConfirmationPresented 是否正在詢問要不要併入同名的費用項目
 * @property rejection 上次送出被業務規則擋下的原因；修改任一欄位後清掉
 * @property problem 上次存檔沒有成功、而且和業務規則無關的原因
 * @property input 預設值輸入的數值：比例是百分比，固定金額是新台幣金額
 * @property base 開啟表單時的費用項目；新增時為 `null`
 * @property catalog 最近一次讀到的主檔，開啟表單後由訂閱更新；撞名與引用的判斷以它為準，內容有沒有改過仍以 [base] 為準
 */
@ConsistentCopyVisibility
public data class FeeItemForm internal constructor(
    val name: String,
    val calculation: FeeCalculation,
    val rateBase: FeeRateBase,
    val rounding: FeeRounding,
    val appliesToNewOrders: Boolean,
    val isSaving: Boolean,
    val isDiscardConfirmationPresented: Boolean,
    val isMergeConfirmationPresented: Boolean,
    val rejection: FeeItemFormRejection?,
    val problem: LookupFormProblem?,
    internal val input: BigDecimal,
    internal val base: FeeItemInfo?,
    internal val catalog: LookupCatalog,
) {

    /** 編輯前的名稱；新增時為 `null` */
    public val originalName: String?
        get() = base?.name

    /** 預設值輸入欄的值，正規化十進位字串：比例是百分比 (5 是 5%)，固定金額是新台幣金額 */
    public val value: String
        get() = CanonicalDecimal.format(input)

    /** 是否顯示比例基準 */
    public val showsRateBase: Boolean
        get() = calculation == FeeCalculation.RATE

    /** 是否可以送出；衝突之後要先載入最新內容或關閉表單 */
    public val canSubmit: Boolean
        get() = !isSaving && (problem == null || problem == LookupFormProblem.SAVE_FAILED)

    /** 是否有還沒儲存的變更；新增時和空白表單比較，編輯時和開啟時的費用項目比較 */
    public val hasUnsavedChanges: Boolean
        get() = if (base == null) {
            name.isNotEmpty() ||
                calculation != FeeCalculation.FIXED_AMOUNT ||
                rateBase != FeeRateBase.CHARGED_AMOUNT ||
                rounding != FeeRounding.UNROUNDED ||
                input != BigDecimal.ZERO ||
                appliesToNewOrders
        } else {
            candidate() != base
        }
}

/** 費用項目表單送出被業務規則擋下的原因 */
public sealed interface FeeItemFormRejection {

    /** 名稱去掉頭尾空白後是空的 */
    public data object EmptyName : FeeItemFormRejection

    /** 比例不在 0% 到 100% 之間 */
    public data object RateOutOfRange : FeeItemFormRejection

    /** 固定金額是負數 */
    public data object NegativeFixedAmount : FeeItemFormRejection

    /** 名稱已被另一個費用項目使用 */
    public data object NameAlreadyUsed : FeeItemFormRejection

    /**
     * 修改或合併會改變被訂單來源引用的計算方式
     *
     * @property referencingOrderSources 引用相關費用項目的訂單來源名稱，依名稱排序
     */
    public data class CalculationLocked(val referencingOrderSources: List<String>) : FeeItemFormRejection
}
