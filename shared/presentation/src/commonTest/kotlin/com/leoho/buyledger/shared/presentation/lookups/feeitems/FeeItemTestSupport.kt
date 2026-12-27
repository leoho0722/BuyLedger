@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.feeitems

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.FakeLedgerQuerySource
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.lookups.FakeLookupEdits
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult

// 費用項目管理的測試共用的費用項目與執行方式

/** 費用項目管理的 Store 測試工具 */
internal typealias FeeItemTester =
    StoreTester<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput>

/** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
internal val feeItemCollator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

/** 平台手續費：比例 5%，收款金額為基準，無條件進位 */
internal val platformFee =
    makeFeeItemFixture("平台手續費", FeeCalculation.RATE, "0.05", rounding = FeeRounding.ROUND_UP)

/** 包材費：固定金額 30，新訂單自動帶入 */
internal val packagingFee =
    makeFeeItemFixture("包材費", FeeCalculation.FIXED_AMOUNT, "30", appliesToNewOrders = true)

/** 運費：固定金額 15 */
internal val shippingFee = makeFeeItemFixture("運費", FeeCalculation.FIXED_AMOUNT, "15")

/** 引用平台手續費的訂單來源 */
internal val shopee =
    OrderSourceInfo("蝦皮", listOf(FeeItemValue(platformFee.name, decimal("0.05"))), emptyList())

/** 三個費用項目與一個引用平台手續費的訂單來源 */
internal val feeCatalog = LookupCatalog(
    orderSourceInfos = listOf(shopee),
    feeItems = listOf(packagingFee, platformFee, shippingFee),
)

/**
 * 十進位字串換成數值
 *
 * @param text 十進位字串
 * @return 數值
 */
internal fun decimal(text: String): BigDecimal = BigDecimal.parseString(text)

/**
 * 測試用的費用項目，以收款金額為基準
 *
 * @param name 名稱
 * @param calculation 計算方式
 * @param defaultValue 保存的預設值
 * @param rounding 尾數處理
 * @param appliesToNewOrders 新訂單是否自動帶入
 * @return 新的 [FeeItemInfo]
 */
internal fun makeFeeItemFixture(
    name: String,
    calculation: FeeCalculation,
    defaultValue: String,
    rounding: FeeRounding = FeeRounding.UNROUNDED,
    appliesToNewOrders: Boolean = false,
): FeeItemInfo = FeeItemInfo(
    name = name,
    calculation = calculation,
    rateBase = FeeRateBase.CHARGED_AMOUNT,
    rounding = rounding,
    defaultValue = decimal(defaultValue),
    appliesToNewOrders = appliesToNewOrders,
)

/**
 * 成功讀到全部主檔的結果
 *
 * @param catalog 讀到的主檔
 * @return 沒有任何種類失敗的結果
 */
internal fun readResult(catalog: LookupCatalog): LookupCatalogReadResult =
    LookupCatalogReadResult(catalog, emptyMap())

/**
 * 已經讀到主檔、沒有表單的狀態
 *
 * @param catalog 讀到的主檔，費用項目要已經依名稱排序
 * @return 清單和 [catalog] 相同的狀態
 */
internal fun loadedState(catalog: LookupCatalog = feeCatalog): FeeItemManagementState = FeeItemManagementState(
    content = FeeItemManagementContent.Loaded(catalog.feeItems.map { row(it) }, isRefreshFailed = false),
    form = null,
    deletionCandidate = null,
    notice = null,
    catalog = catalog,
)

/**
 * 費用項目在清單上的一列
 *
 * @param feeItem 費用項目
 * @return 清單的列
 */
internal fun row(feeItem: FeeItemInfo): FeeItemRow =
    FeeItemRow(feeItem.name, feeItem.calculation, CanonicalDecimal.format(feeItem.defaultValue))

/**
 * 從指定狀態開始的費用項目管理 reducer
 *
 * @param edits 主檔的寫入與單次讀取
 * @param initial 開始時的狀態
 * @param lookups 主檔的查詢
 * @return 只有初始狀態不同的 reducer
 */
internal fun startingReducer(
    edits: LookupEdits,
    initial: FeeItemManagementState = loadedState(),
    lookups: LedgerQuerySource<LookupCatalogReadResult> = FakeLedgerQuerySource(),
): Reducer<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> =
    StartingReducer(FeeItemManagementReducer(lookups, edits, feeItemCollator), initial)

/**
 * 以窮舉的方式測試費用項目管理的 reducer
 *
 * @param edits 主檔的寫入與單次讀取
 * @param initial 開始時的狀態
 * @param lookups 主檔的查詢
 * @param runningEffects 測試結束時預期還在執行的副作用
 * @param body 送出意圖並說明結果
 * @return 測試的結果
 */
internal fun testFeeItems(
    edits: LookupEdits,
    initial: FeeItemManagementState = loadedState(),
    lookups: LedgerQuerySource<LookupCatalogReadResult> = FakeLedgerQuerySource(),
    runningEffects: Set<EffectKey> = emptySet(),
    body: suspend FeeItemTester.() -> Unit,
): TestResult = testStore(
    makeReducer = { startingReducer(edits, initial, lookups) },
    runningEffects = runningEffects,
    body = body,
)

/**
 * 開啟新增表單
 *
 * @param catalog 目前的主檔
 */
internal fun FeeItemTester.openAddingForm(catalog: LookupCatalog = feeCatalog) {
    send(FeeItemManagementIntent.AddTapped) { withAddForm(addingFeeItemForm(catalog)) }
}

/**
 * 點選編輯並等到表單開啟
 *
 * @param edits 回傳開啟時主檔的操作
 * @param base 要編輯的費用項目
 * @param catalog 開啟表單時讀到的主檔
 */
internal fun FeeItemTester.openEditingForm(
    edits: FakeLookupEdits,
    base: FeeItemInfo,
    catalog: LookupCatalog = feeCatalog,
) {
    edits.catalog = catalog
    send(FeeItemManagementIntent.EditTapped(base.name))
    receive(EditCatalogReceived(base.name, readResult(catalog))) { withEditForm(editingFeeItemForm(base, catalog)) }
}

/**
 * 送出意圖並說明表單的變化
 *
 * @param intent 要送出的意圖
 * @param change 由目前的表單算出預期的表單；不傳代表不變
 * @throws IllegalStateException 沒有開啟中的表單時
 */
internal fun FeeItemTester.sendToForm(
    intent: FeeItemManagementIntent,
    change: FeeItemForm.() -> FeeItemForm = { this },
) {
    send(intent) { changingForm(change) }
}

/**
 * 說明副作用回報的意圖與表單的變化
 *
 * @param intent 預期回報的意圖
 * @param change 由目前的表單算出預期的表單
 * @throws IllegalStateException 沒有開啟中的表單時
 */
internal fun FeeItemTester.receiveOnForm(
    intent: FeeItemManagementIntent,
    change: FeeItemForm.() -> FeeItemForm,
) {
    receive(intent) { changingForm(change) }
}

/**
 * 開著新增表單的狀態
 *
 * @param form 表單的內容
 * @return 其他內容不變的狀態
 */
internal fun FeeItemManagementState.withAddForm(form: FeeItemForm): FeeItemManagementState =
    copy(form = FeeItemManagementForm.Add(form))

/**
 * 開著編輯表單的狀態
 *
 * @param form 表單的內容
 * @return 其他內容不變的狀態
 */
internal fun FeeItemManagementState.withEditForm(form: FeeItemForm): FeeItemManagementState =
    copy(form = FeeItemManagementForm.Edit(form))

/**
 * 修改開啟中的表單，維持是新增或編輯
 *
 * @param change 由目前的表單算出新的表單
 * @return 換好表單的狀態
 * @throws IllegalStateException 沒有開啟中的表單時
 */
internal fun FeeItemManagementState.changingForm(change: FeeItemForm.() -> FeeItemForm): FeeItemManagementState =
    when (val current = form) {
        is FeeItemManagementForm.Add -> withAddForm(current.form.change())
        is FeeItemManagementForm.Edit -> withEditForm(current.form.change())
        null -> error("沒有開啟中的表單")
    }

/**
 * 從指定狀態開始，其他行為和 [base] 相同
 *
 * @property base 受測的 reducer
 * @property initial 開始時的狀態
 */
private class StartingReducer(
    private val base: FeeItemManagementReducer,
    private val initial: FeeItemManagementState,
) : Reducer<FeeItemManagementState, FeeItemManagementIntent, FeeItemManagementOutput> by base {

    /**
     * 指定的狀態
     *
     * @return [initial]
     */
    override fun initialState(): FeeItemManagementState = initial
}
