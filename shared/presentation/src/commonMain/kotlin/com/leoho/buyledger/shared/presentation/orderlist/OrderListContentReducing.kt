package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.reloadLedger

/**
 * 收下新的帳本內容
 *
 * @param intent 讀到的訂單與開團
 * @param nameCollator 名稱的排序規則
 * @return 時間與曆法已經讀到時啟動整理
 */
internal fun OrderListState.receivingLedger(intent: LedgerReceived, nameCollator: NameCollator): OrderListNext =
    copy(inputs = inputs.copy(ledger = intent.ledger, isLedgerReloadNeeded = intent.isCampaignReadFailed))
        .deriving(nameCollator)

/**
 * 帳本讀取失敗，下次畫面出現或重試時重新讀取
 *
 * @return 還沒有內容時顯示讀取失敗
 */
internal fun OrderListState.failingLedger(): OrderListState =
    copy(inputs = inputs.copy(isLedgerReloadNeeded = true)).failedUnlessLoaded()

/**
 * 讀取失敗時，還沒有內容可以顯示才換成失敗
 *
 * @return 更新讀取進度的狀態
 */
internal fun OrderListState.failedUnlessLoaded(): OrderListState =
    if (loadState == OrderListLoadState.LOADED) this else copy(loadState = OrderListLoadState.FAILED)

/**
 * 換成讀到的類別與付款方式，讀取失敗的種類保留原本的內容
 *
 * @param result 讀到的主檔
 * @param nameCollator 名稱的排序規則
 * @return 主檔有變時重新整理
 */
internal fun OrderListState.receivingLookups(
    result: LookupCatalogReadResult,
    nameCollator: NameCollator,
): OrderListNext {
    val previous = inputs.catalog
    val catalog = OrderListCatalog(
        categories = if (LookupCatalogKind.CATEGORY in result.failures) {
            previous.categories
        } else {
            result.catalog.categories
        },
        paymentMethodNames = if (LookupCatalogKind.PAYMENT_METHOD in result.failures) {
            previous.paymentMethodNames
        } else {
            result.catalog.paymentMethods.map { it.name }
        },
    )
    val updated = copy(
        inputs = inputs.copy(
            catalog = catalog,
            isLookupReloadNeeded = usedCatalogKinds.any { it in result.failures },
        ),
    )
    return if (catalog == previous) Next(updated) else updated.deriving(nameCollator)
}

/**
 * 帳本、時間與曆法都有時重新整理列物件
 *
 * @param nameCollator 名稱的排序規則
 * @param isContinuingCatchUp 是否接續進行中的補算；是的話不在畫面上也整理
 * @return 缺少任何一項時不啟動整理；所在的分頁不在畫面上而且已經有清單時取消進行中的整理並記下略過
 */
internal fun OrderListState.deriving(
    nameCollator: NameCollator,
    isContinuingCatchUp: Boolean = false,
): OrderListNext {
    val ledger = inputs.ledger ?: return Next(this)
    val moment = inputs.moment ?: return Next(this)
    if (!isContinuingCatchUp && isDerivationDeferrable) {
        return Next(deferringDerivation(), listOf(Effect.Cancel(OrderListEffectKey.DERIVE)))
    }
    val derive = deriveOrderListData(ledger, inputs.catalog, moment, inputs.data, nameCollator)
    return Next(copy(inputs = inputs.copy(isDerivationFailed = false)), listOf(derive))
}

/** 所在的分頁不在畫面上而且已經有清單時，整理留到回到畫面 */
private val OrderListState.isDerivationDeferrable: Boolean
    get() = !inputs.tab.isVisible && loadState == OrderListLoadState.LOADED

/**
 * 記下略過一次整理
 *
 * @return 回到畫面時要補算的狀態
 */
private fun OrderListState.deferringDerivation(): OrderListState =
    copy(inputs = inputs.copy(tab = inputs.tab.deferringCalculation(), isDerivationFailed = false))

/**
 * App 回到前景或時間改變：更新日期脈絡
 *
 * @param readDateContext 讀取現在時間與曆法的副作用
 * @return 所在的分頁不在畫面上而且已經有清單時，一併取消進行中的整理並記下略過
 */
internal fun OrderListState.receivingEnvironmentChange(readDateContext: Effect<OrderListIntent>): OrderListNext {
    if (!isDerivationDeferrable) return Next(this, listOf(readDateContext))
    return Next(deferringDerivation(), listOf(Effect.Cancel(OrderListEffectKey.DERIVE), readDateContext))
}

/**
 * 讀不到任何有效的日期脈絡
 *
 * @param nameCollator 名稱的排序規則
 * @return 從來沒有讀到過時無法整理，視為整理失敗；補算中時以上一次的脈絡整理；否則還沒有內容時顯示讀取失敗
 */
internal fun OrderListState.missingDateContext(nameCollator: NameCollator): OrderListNext = when {
    inputs.moment == null -> Next(failingDerivation())
    inputs.tab.isCatchingUp -> deriving(nameCollator, isContinuingCatchUp = true)
    else -> Next(failedUnlessLoaded())
}

/**
 * 整理失敗：下次整理之前不再等待列跟上帳本，也沒有進行中的補算
 *
 * @return 還沒有內容時顯示讀取失敗
 */
internal fun OrderListState.failingDerivation(): OrderListState =
    copy(
        inputs = inputs.copy(
            isFilterResultPending = false,
            isDerivationFailed = true,
            tab = inputs.tab.finishingCatchUp(),
        ),
    ).failedUnlessLoaded()

/**
 * 所在的分頁顯示或離開畫面
 *
 * @param isVisible 分頁是否在畫面上
 * @param readDateContext 讀取現在時間與曆法的副作用
 * @return 回到畫面而且離開期間略過了整理時，先讀取日期脈絡，讀到後整理
 */
internal fun OrderListState.changingVisibility(
    isVisible: Boolean,
    readDateContext: Effect<OrderListIntent>,
): OrderListNext {
    val changed = copy(inputs = inputs.copy(tab = inputs.tab.changingVisibility(isVisible)))
    val isCatchUpNeeded = isVisible && inputs.tab.isCalculationDeferred
    return Next(changed, listOfNotNull(readDateContext.takeIf { isCatchUpNeeded }))
}

/**
 * 換成整理好的內容，保留使用者的條件與勾選
 *
 * @param data 整理好的內容
 * @return 日期區間多排除了訂單時附上輸出；等待中的條件改變可以判斷時再附上一次通知
 */
internal fun OrderListState.receivingData(data: OrderListData): OrderListNext {
    val excluded = newlyExcludedIds(inputs.data, data)
    val isFilterResultSettled = inputs.isFilterResultPending && data.orders === inputs.ledger?.orders
    val updated = copy(
        loadState = OrderListLoadState.LOADED,
        rowsGeneration = data.rowsGeneration,
        timeZoneId = data.moment.calendarSettings.timeZoneId,
        options = data.options,
        inputs = inputs.copy(
            data = data,
            isFilterResultPending = inputs.isFilterResultPending && !isFilterResultSettled,
            tab = inputs.tab.finishingCatchUp(),
        ),
    ).refiltered().withSynchronizedSheets()
    val outputs = buildList<OrderListOutput> {
        if (excluded.isNotEmpty()) add(OrderListOutput.DatePeriodExcluded(excluded))
        if (isFilterResultSettled) add(OrderListOutput.FiltersChanged)
    }
    return Next(updated, outputs = outputs)
}

/**
 * 畫面出現或使用者重試：更新日期脈絡，上次讀取失敗的內容重新讀取
 *
 * @param orders 全部訂單的查詢
 * @param campaigns 全部開團的查詢
 * @param lookups 全部主檔的查詢
 * @param readDateContext 讀取現在時間與曆法的副作用；`null` 代表補算還在進行，不重新整理
 * @return 顯示讀取失敗時回到載入中，否則保留原本的內容
 */
internal fun OrderListState.reloadingFailedSources(
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    lookups: LedgerQuerySource<LookupCatalogReadResult>,
    readDateContext: Effect<OrderListIntent>?,
): OrderListNext {
    val sources = buildList<LedgerQuerySource<*>> {
        if (inputs.isLedgerReloadNeeded) {
            add(orders)
            add(campaigns)
        }
        if (inputs.isLookupReloadNeeded) add(lookups)
    }
    val reload = reloadLedger<OrderListIntent>(
        key = OrderListEffectKey.RELOAD,
        sources = sources,
        loadFailed = LedgerLoadFailed,
    )
    val updated = copy(
        loadState = if (loadState == OrderListLoadState.FAILED) OrderListLoadState.LOADING else loadState,
        inputs = inputs.copy(
            isLedgerReloadNeeded = false,
            isLookupReloadNeeded = false,
            tab = inputs.tab.changingVisibility(isVisible = true),
        ),
    )
    return Next(updated, listOfNotNull(reload.takeIf { sources.isNotEmpty() }, readDateContext))
}
