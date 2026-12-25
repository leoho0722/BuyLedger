package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.shared.presentation.lookups.firstNamed

// 費用項目管理畫面只改狀態的規則

/** 是否可以開啟表單或刪除確認：畫面上還沒有其中任何一個 */
internal val FeeItemManagementState.canPresent: Boolean
    get() = form == null && deletionCandidate == null

/** 表單能不能載入最新內容 */
internal val FeeItemForm.isReloadable: Boolean
    get() = problem == LookupFormProblem.CHANGED_ELSEWHERE || problem == LookupFormProblem.RELOAD_FAILED

/**
 * 套用訂閱讀到的主檔，開啟中的表單也換成最新的主檔；費用項目讀取失敗時保留已顯示的內容
 *
 * @param result 讀到的主檔與讀取失敗的種類
 * @param collator 名稱的排序規則
 * @return 新的狀態
 */
internal fun FeeItemManagementState.receiving(
    result: LookupCatalogReadResult,
    collator: NameCollator,
): FeeItemManagementState {
    if (LookupCatalogKind.FEE_ITEM in result.failures) return copy(hasLoadFailed = true)
    return copy(
        items = rows(result.catalog, collator),
        hasLoaded = true,
        hasLoadFailed = false,
        form = form?.let { it.copy(catalog = it.catalog.updated(result)) },
        catalog = catalog.updated(result),
    )
}

/**
 * 以讀到的主檔開啟編輯表單
 *
 * @param name 要編輯的費用項目名稱
 * @param result 讀到的主檔與讀取失敗的種類
 * @return 開啟表單的狀態；讀不到或項目已經不在時改顯示通知；已經有表單或刪除確認時不變
 */
internal fun FeeItemManagementState.opening(name: String, result: LookupCatalogReadResult): FeeItemManagementState {
    if (!canPresent) return this
    if (LookupCatalogKind.FEE_ITEM in result.failures) return noticing(FeeItemNotice.CANNOT_OPEN)
    val base = result.catalog.feeItems.firstNamed(name) { it.name }
        ?: return noticing(FeeItemNotice.REMOVED_ELSEWHERE)
    return copy(form = editingFeeItemForm(base, result.catalog))
}

/**
 * 以最新內容取代表單的基底與輸入
 *
 * @param name 表單編輯前的名稱
 * @param result 讀到的主檔與讀取失敗的種類
 * @return 讀取失敗時保留輸入，項目已經不在時只能關閉
 */
internal fun FeeItemManagementState.replacingBase(
    name: String,
    result: LookupCatalogReadResult,
): FeeItemManagementState {
    val current = form?.takeIf { it.isReloadable && it.originalName == name } ?: return this
    if (LookupCatalogKind.FEE_ITEM in result.failures) {
        return copy(form = current.copy(problem = LookupFormProblem.RELOAD_FAILED))
    }
    val base = result.catalog.feeItems.firstNamed(name) { it.name }
        ?: return copy(form = current.copy(problem = LookupFormProblem.REMOVED_ELSEWHERE))
    return copy(form = editingFeeItemForm(base, result.catalog))
}

/**
 * 修改表單的欄位並清掉上次的拒絕原因
 *
 * @param change 欄位的修改
 * @return 沒有表單或存檔途中時不變
 */
internal fun FeeItemManagementState.editingForm(change: FeeItemForm.() -> FeeItemForm): FeeItemManagementState =
    updatingForm { if (isSaving) this else change().copy(rejection = null) }

/**
 * 套用輸入的預設值
 *
 * @param text 輸入的十進位字串
 * @return 讀不懂時不變
 */
internal fun FeeItemManagementState.typingValue(text: String): FeeItemManagementState {
    val parsed = CanonicalDecimal.parse(text) ?: return this
    return editingForm { copy(input = parsed) }
}

/**
 * 修改開啟中的表單
 *
 * @param change 表單的修改
 * @return 沒有表單時不變
 */
internal fun FeeItemManagementState.updatingForm(change: FeeItemForm.() -> FeeItemForm): FeeItemManagementState =
    form?.let { copy(form = it.change()) } ?: this

/**
 * 套用寫入的結果
 *
 * @param change 寫入結束後的表單；`null` 代表關閉
 * @return 沒有正在存檔的表單時不變
 */
internal fun FeeItemManagementState.finishingSave(change: FeeItemForm.() -> FeeItemForm?): FeeItemManagementState {
    val saving = form?.takeIf { it.isSaving } ?: return this
    return copy(form = saving.change())
}

/**
 * 衝突後的表單
 *
 * @param isRemoved 費用項目是否已經刪除
 * @return 停止存檔並標示衝突的表單
 */
internal fun FeeItemForm.conflicted(isRemoved: Boolean): FeeItemForm = copy(
    isSaving = false,
    problem = if (isRemoved) LookupFormProblem.REMOVED_ELSEWHERE else LookupFormProblem.CHANGED_ELSEWHERE,
)

/**
 * 加上一則失敗通知；已經有通知時保留原本的
 *
 * @param notice 要告知的失敗
 * @return 有通知的狀態
 */
internal fun FeeItemManagementState.noticing(notice: FeeItemNotice): FeeItemManagementState =
    copy(notice = this.notice ?: notice)

/**
 * 換成訂閱讀到的主檔
 *
 * @param result 讀到的主檔與讀取失敗的種類，費用項目要讀取成功
 * @return 最新的主檔；訂單來源讀取失敗時保留原本的，預檢才看得到引用費用項目的訂單來源
 */
private fun LookupCatalog.updated(result: LookupCatalogReadResult): LookupCatalog =
    if (LookupCatalogKind.ORDER_SOURCE in result.failures) {
        result.catalog.copy(orderSourceInfos = orderSourceInfos)
    } else {
        result.catalog
    }

/**
 * 清單的列
 *
 * @param catalog 讀到的主檔
 * @param collator 名稱的排序規則
 * @return 依名稱排序的列
 */
private fun rows(catalog: LookupCatalog, collator: NameCollator): List<FeeItemRow> = catalog.feeItems
    .sortedWith(compareBy(LookupNameOrdering(collator)) { it.name })
    .map { FeeItemRow(it.name, it.calculation, CanonicalDecimal.format(it.defaultValue)) }
