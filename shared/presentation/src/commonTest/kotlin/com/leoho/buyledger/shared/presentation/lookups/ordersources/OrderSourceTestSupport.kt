@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.lookups.ordersources

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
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

// 訂單來源管理的測試共用的主檔與執行方式

/** 訂單來源管理的 Store 測試工具 */
internal typealias OrderSourceTester =
    StoreTester<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput>

/** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
internal val orderSourceCollator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

/** 固定金額 30 */
internal val gamma = makeSourceFeeItem("Gamma", FeeCalculation.FIXED_AMOUNT, "30")

/** 比例 5% */
internal val alpha = makeSourceFeeItem("Alpha", FeeCalculation.RATE, "0.05")

/** 固定金額 15 */
internal val delta = makeSourceFeeItem("Delta", FeeCalculation.FIXED_AMOUNT, "15")

/** 比例 2% */
internal val beta = makeSourceFeeItem("Beta", FeeCalculation.RATE, "0.02")

/** 自身有 Alpha 5%，接受 Card 而且底下有 Beta 2% */
internal val shop = OrderSourceInfo(
    name = "Shop",
    fees = listOf(feeValue("Alpha", "0.05")),
    acceptedPaymentMethods = listOf(AcceptedPaymentMethod("Card", listOf(feeValue("Beta", "0.02")))),
)

/** 沒有任何設定 */
internal val insta = OrderSourceInfo("Insta", emptyList(), emptyList())

/** 兩個訂單來源、三個付款方式與四個費用項目 */
internal val sourceCatalog = LookupCatalog(
    orderSourceInfos = listOf(shop, insta),
    paymentMethods = listOf("Card", "Wallet", "Cash").map { PaymentMethodInfo(it, PaymentMethodFlags(false, false)) },
    feeItems = listOf(gamma, alpha, delta, beta),
)

/**
 * 十進位字串換成數值
 *
 * @param text 十進位字串
 * @return 數值
 */
internal fun sourceDecimal(text: String): BigDecimal = BigDecimal.parseString(text)

/**
 * 一筆保存的費用
 *
 * @param name 費用項目名稱
 * @param value 保存的值
 * @return 新的 [FeeItemValue]
 */
internal fun feeValue(name: String, value: String): FeeItemValue = FeeItemValue(name, sourceDecimal(value))

/**
 * 一筆表單上的費用輸入
 *
 * @param name 費用項目名稱
 * @param input 輸入的值，比例是百分比
 * @return 新的 [FeeDraft]
 */
internal fun feeDraft(name: String, input: String): FeeDraft = FeeDraft(name, sourceDecimal(input))

/**
 * 測試用的費用項目
 *
 * @param name 名稱
 * @param calculation 計算方式
 * @param defaultValue 保存的預設值
 * @return 以收款金額為基準、不處理尾數的費用項目
 */
internal fun makeSourceFeeItem(name: String, calculation: FeeCalculation, defaultValue: String): FeeItemInfo =
    FeeItemInfo(
        name = name,
        calculation = calculation,
        rateBase = FeeRateBase.CHARGED_AMOUNT,
        rounding = FeeRounding.UNROUNDED,
        defaultValue = sourceDecimal(defaultValue),
        appliesToNewOrders = false,
    )

/**
 * 成功讀到全部主檔的結果
 *
 * @param catalog 讀到的主檔
 * @return 沒有任何種類失敗的結果
 */
internal fun sourceReadResult(catalog: LookupCatalog): LookupCatalogReadResult =
    LookupCatalogReadResult(catalog, emptyMap())

/**
 * 已經讀到主檔、沒有表單的狀態
 *
 * @param catalog 讀到的主檔
 * @return 清單和 [catalog] 相同的狀態
 */
internal fun loadedSources(catalog: LookupCatalog = sourceCatalog): OrderSourceManagementState =
    OrderSourceManagementState(
        content = OrderSourceManagementContent.Loaded(catalog.orderSources, isRefreshFailed = false),
        form = null,
        deletionCandidate = null,
        notice = null,
    )

/**
 * 正在編輯指定訂單來源的狀態
 *
 * @param base 要編輯的訂單來源
 * @param catalog 開啟表單時的主檔
 * @param change 開啟後的輸入修改
 * @return 開著編輯表單的狀態
 */
internal fun editingSources(
    base: OrderSourceInfo = shop,
    catalog: LookupCatalog = sourceCatalog,
    change: OrderSourceDraft.() -> OrderSourceDraft = { this },
): OrderSourceManagementState {
    val opened = editingOrderSourceForm(base, catalog, orderSourceCollator)
    val form = opened.withDraft(opened.draft.change(), orderSourceCollator)
    return loadedSources(catalog).copy(form = OrderSourceManagementForm.Edit(form))
}

/**
 * 從指定狀態開始的訂單來源管理 reducer
 *
 * @param edits 主檔的寫入與單次讀取
 * @param initial 開始時的狀態
 * @param lookups 主檔的查詢
 * @return 只有初始狀態不同的 reducer
 */
internal fun startingSourceReducer(
    edits: LookupEdits,
    initial: OrderSourceManagementState = loadedSources(),
    lookups: LedgerQuerySource<LookupCatalogReadResult> = FakeLedgerQuerySource(),
): Reducer<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> =
    StartingReducer(OrderSourceManagementReducer(lookups, edits, orderSourceCollator), initial)

/**
 * 以窮舉的方式測試訂單來源管理的 reducer
 *
 * @param edits 主檔的寫入與單次讀取
 * @param initial 開始時的狀態
 * @param lookups 主檔的查詢
 * @param runningEffects 測試結束時預期還在執行的副作用
 * @param body 送出意圖並說明結果
 * @return 測試的結果
 */
internal fun testOrderSources(
    edits: LookupEdits,
    initial: OrderSourceManagementState = loadedSources(),
    lookups: LedgerQuerySource<LookupCatalogReadResult> = FakeLedgerQuerySource(),
    runningEffects: Set<EffectKey> = emptySet(),
    body: suspend OrderSourceTester.() -> Unit,
): TestResult = testStore(
    makeReducer = { startingSourceReducer(edits, initial, lookups) },
    runningEffects = runningEffects,
    body = body,
)

/**
 * 點選編輯並等到表單開啟
 *
 * @param edits 回傳開啟時主檔的操作
 * @param base 要編輯的訂單來源
 * @param catalog 開啟表單時讀到的主檔
 */
internal fun OrderSourceTester.openEditing(
    edits: FakeLookupEdits,
    base: OrderSourceInfo = shop,
    catalog: LookupCatalog = sourceCatalog,
) {
    edits.catalog = catalog
    send(OrderSourceManagementIntent.EditTapped(base.name))
    receive(EditCatalogReceived(base.name, sourceReadResult(catalog))) {
        copy(form = OrderSourceManagementForm.Edit(editingOrderSourceForm(base, catalog, orderSourceCollator)))
    }
}

/**
 * 送出意圖並說明編輯表單的變化
 *
 * @param intent 要送出的意圖
 * @param change 由目前的表單算出預期的表單；不傳代表不變
 * @throws ClassCastException 開啟的不是編輯表單時
 */
internal fun OrderSourceTester.sendToEditForm(
    intent: OrderSourceManagementIntent,
    change: OrderSourceEditForm.() -> OrderSourceEditForm = { this },
) {
    send(intent) { changingEditForm(change) }
}

/**
 * 送出意圖並說明編輯表單輸入的變化
 *
 * @param intent 要送出的意圖
 * @param change 由目前的輸入算出預期的輸入
 */
internal fun OrderSourceTester.sendDraft(
    intent: OrderSourceManagementIntent,
    change: OrderSourceDraft.() -> OrderSourceDraft,
) {
    sendToEditForm(intent) { withDraft(draft.change(), orderSourceCollator).copy(rejection = null) }
}

/**
 * 說明寫入回報的意圖與編輯表單的變化
 *
 * @param intent 預期回報的意圖
 * @param change 由目前的表單算出預期的表單
 * @throws ClassCastException 開啟的不是編輯表單時
 */
internal fun OrderSourceTester.receiveOnEditForm(
    intent: OrderSourceManagementIntent,
    change: OrderSourceEditForm.() -> OrderSourceEditForm,
) {
    receive(intent) { changingEditForm(change) }
}

/**
 * 修改開啟中的編輯表單
 *
 * @param change 由目前的表單算出新的表單
 * @return 換好表單的狀態
 * @throws ClassCastException 開啟的不是編輯表單時
 */
private fun OrderSourceManagementState.changingEditForm(
    change: OrderSourceEditForm.() -> OrderSourceEditForm,
): OrderSourceManagementState =
    copy(form = OrderSourceManagementForm.Edit((form as OrderSourceManagementForm.Edit).form.change()))

/**
 * 從指定狀態開始，其他行為和 [base] 相同
 *
 * @property base 受測的 reducer
 * @property initial 開始時的狀態
 */
private class StartingReducer(
    private val base: OrderSourceManagementReducer,
    private val initial: OrderSourceManagementState,
) : Reducer<OrderSourceManagementState, OrderSourceManagementIntent, OrderSourceManagementOutput> by base {

    /**
     * 指定的狀態
     *
     * @return [initial]
     */
    override fun initialState(): OrderSourceManagementState = initial
}
