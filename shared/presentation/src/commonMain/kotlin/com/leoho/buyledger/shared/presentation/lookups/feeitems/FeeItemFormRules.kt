package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.domain.FeeItemViolation
import com.leoho.buyledger.shared.domain.editorValue
import com.leoho.buyledger.shared.domain.mergeBlockers
import com.leoho.buyledger.shared.domain.orderSourcesBlockingCalculationChange
import com.leoho.buyledger.shared.domain.savedValue
import com.leoho.buyledger.shared.domain.violation

// 費用項目表單的規則：開啟時的內容、要保存的費用項目與送出前的預檢

/** 按下儲存後要做的事 */
internal sealed interface FeeItemSubmission {

    /**
     * 留在表單並顯示原因
     *
     * @property rejection 擋下的原因
     */
    data class Reject(val rejection: FeeItemFormRejection) : FeeItemSubmission

    /** 新名稱和另一個費用項目撞名而且可以合併，先詢問使用者 */
    data object ConfirmMerge : FeeItemSubmission

    /**
     * 新增費用項目
     *
     * @property feeItem 要新增的內容
     */
    data class Add(val feeItem: FeeItemInfo) : FeeItemSubmission

    /**
     * 更新費用項目，沒有撞名
     *
     * @property base 開啟表單時的費用項目
     * @property edited 更新後的內容
     */
    data class Update(val base: FeeItemInfo, val edited: FeeItemInfo) : FeeItemSubmission
}

/**
 * 剛開啟的新增表單
 *
 * @param catalog 目前的主檔
 * @return 固定金額、預設值是 0 的空白表單
 */
internal fun addingFeeItemForm(catalog: LookupCatalog): FeeItemForm = FeeItemForm(
    name = "",
    calculation = FeeCalculation.FIXED_AMOUNT,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = FeeRounding.UNROUNDED,
    appliesToNewOrders = false,
    isSaving = false,
    isDiscardConfirmationPresented = false,
    isMergeConfirmationPresented = false,
    rejection = null,
    problem = null,
    input = BigDecimal.ZERO,
    base = null,
    catalog = catalog,
)

/**
 * 剛開啟的編輯表單
 *
 * @param base 要編輯的費用項目
 * @param catalog 和 [base] 同一次讀到的主檔
 * @return 內容和 [base] 相同的表單，比例以百分比顯示
 */
internal fun editingFeeItemForm(base: FeeItemInfo, catalog: LookupCatalog): FeeItemForm = FeeItemForm(
    name = base.name,
    calculation = base.calculation,
    rateBase = base.rateBase,
    rounding = base.rounding,
    appliesToNewOrders = base.appliesToNewOrders,
    isSaving = false,
    isDiscardConfirmationPresented = false,
    isMergeConfirmationPresented = false,
    rejection = null,
    problem = null,
    input = base.calculation.editorValue(base.defaultValue),
    base = base,
    catalog = catalog,
)

/**
 * 表單組成的費用項目，名稱已去掉前後空白
 *
 * @return 要保存的內容；沒改動的既有費率維持原值
 */
internal fun FeeItemForm.candidate(): FeeItemInfo = FeeItemInfo(
    name = name.trimmedWhitespace(),
    calculation = calculation,
    rateBase = rateBase,
    rounding = rounding,
    defaultValue = calculation.savedValue(
        inputValue = input,
        openedValue = base?.takeIf { it.calculation == FeeCalculation.RATE }?.defaultValue,
    ),
    appliesToNewOrders = appliesToNewOrders,
)

/**
 * 送出前的預檢：依序檢查名稱與數值、撞名與合併、被訂單來源引用的計算方式
 *
 * @param collator 訂單來源名稱的排序規則
 * @return 按下儲存後要做的事
 */
internal fun FeeItemForm.submission(collator: NameCollator): FeeItemSubmission {
    val candidate = candidate()
    candidate.violation()?.let { return FeeItemSubmission.Reject(it.toFormRejection()) }
    val base = base ?: return if (catalog.feeItems.named(candidate.name) == null) {
        FeeItemSubmission.Add(candidate)
    } else {
        FeeItemSubmission.Reject(FeeItemFormRejection.NameAlreadyUsed)
    }

    val isRenamed = nameKey(candidate.name) != nameKey(base.name)
    val collision = if (isRenamed) catalog.feeItems.named(candidate.name) else null
    val blockers = if (collision == null) {
        base.orderSourcesBlockingCalculationChange(candidate, catalog.orderSourceInfos, collator)
    } else {
        base.mergeBlockers(candidate, collision, catalog.orderSourceInfos, collator)
    }
    return when {
        blockers.isNotEmpty() -> FeeItemSubmission.Reject(FeeItemFormRejection.CalculationLocked(blockers))
        collision != null -> FeeItemSubmission.ConfirmMerge
        else -> FeeItemSubmission.Update(base, candidate)
    }
}

/**
 * 寫入時被拒絕的原因換成表單顯示的原因
 *
 * @return 表單的原因
 */
internal fun FeeItemRejection.toFormRejection(): FeeItemFormRejection = when (this) {
    is FeeItemRejection.InvalidValue -> violation.toFormRejection()
    FeeItemRejection.NameAlreadyUsed -> FeeItemFormRejection.NameAlreadyUsed
    is FeeItemRejection.CalculationLocked -> FeeItemFormRejection.CalculationLocked(referencingOrderSources)
}

/**
 * 不合法的值換成表單顯示的原因
 *
 * @return 表單的原因
 */
private fun FeeItemViolation.toFormRejection(): FeeItemFormRejection = when (this) {
    FeeItemViolation.EMPTY_NAME -> FeeItemFormRejection.EmptyName
    FeeItemViolation.RATE_OUT_OF_RANGE -> FeeItemFormRejection.RateOutOfRange
    FeeItemViolation.NEGATIVE_FIXED_AMOUNT -> FeeItemFormRejection.NegativeFixedAmount
}

/**
 * 找出同名的費用項目
 *
 * @param name 費用項目名稱
 * @return [nameKey] 相同的第一個費用項目；沒有時為 `null`
 */
private fun List<FeeItemInfo>.named(name: String): FeeItemInfo? {
    val key = nameKey(name)
    return firstOrNull { nameKey(it.name) == key }
}
