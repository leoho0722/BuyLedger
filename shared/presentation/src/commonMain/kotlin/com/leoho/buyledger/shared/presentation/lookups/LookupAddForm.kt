package com.leoho.buyledger.shared.presentation.lookups

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.LookupItemAddition

/**
 * 三個主檔管理畫面共用的新增表單
 *
 * @property hasClassification 是否包含付款方式的分類
 * @property name 輸入中的名稱，保留使用者輸入的空白
 * @property isCardless 是否為無卡付款方式
 * @property isBankTransfer 是否為銀行轉帳
 * @property isSaving 是否正在存檔；存檔途中不能修改、關閉或再次送出
 * @property isDiscardConfirmationPresented 是否正在確認捨棄輸入
 * @property problem 上次存檔失敗的原因；沒有失敗或重新送出後是 `null`
 */
public data class LookupAddForm(
    val hasClassification: Boolean,
    val name: String,
    val isCardless: Boolean,
    val isBankTransfer: Boolean,
    val isSaving: Boolean,
    val isDiscardConfirmationPresented: Boolean,
    val problem: LookupFormProblem?,
) {

    /** 是否可以送出 */
    public val canSubmit: Boolean
        get() = !isSaving && name.trimmedWhitespace().isNotEmpty()

    /** 是否有還沒儲存的輸入；付款方式只要輸入過任何字元或分類就算，其他主檔不計只有空白的名稱 */
    public val hasUnsavedChanges: Boolean
        get() = if (hasClassification) {
            name.isNotEmpty() || isCardless || isBankTransfer
        } else {
            name.trimmedWhitespace().isNotEmpty()
        }

    /** 要新增的內容，名稱已去掉前後空白；沒有分類的主檔不帶分類 */
    internal val addition: LookupItemAddition
        get() = LookupItemAddition(
            name = name.trimmedWhitespace(),
            flags = PaymentMethodFlags(
                isCardless = hasClassification && isCardless,
                isBankTransfer = hasClassification && isBankTransfer,
            ),
        )

    /**
     * 開始存檔
     *
     * @return 存檔中的表單，清掉上次失敗的原因並收起捨棄確認
     */
    internal fun saving(): LookupAddForm =
        copy(isSaving = true, isDiscardConfirmationPresented = false, problem = null)

    /**
     * 存檔失敗，保留輸入
     *
     * @param problem 失敗的原因
     * @return 可以再次送出的表單
     */
    internal fun failed(problem: LookupFormProblem): LookupAddForm = copy(isSaving = false, problem = problem)

    /**
     * 使用者要求關閉表單
     *
     * @return 還不能關閉時的表單：存檔途中不變，有未儲存的輸入時顯示確認；可以關閉時是 `null`
     */
    internal fun closing(): LookupAddForm? = when {
        isSaving -> this
        hasUnsavedChanges -> copy(isDiscardConfirmationPresented = true)
        else -> null
    }
}

/**
 * 剛開啟的新增表單
 *
 * @param hasClassification 是否包含付款方式的分類
 * @return 沒有任何輸入的表單
 */
public fun emptyLookupAddForm(hasClassification: Boolean): LookupAddForm = LookupAddForm(
    hasClassification = hasClassification,
    name = "",
    isCardless = false,
    isBankTransfer = false,
    isSaving = false,
    isDiscardConfirmationPresented = false,
    problem = null,
)
