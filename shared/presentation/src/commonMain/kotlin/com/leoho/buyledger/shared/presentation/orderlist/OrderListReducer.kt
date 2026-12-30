package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.statistics.observeEnvironment
import com.leoho.buyledger.shared.presentation.statistics.observeStatisticsLedger
import kotlin.time.Clock

/**
 * 訂單清單處理一個意圖的結果
 */
internal typealias OrderListNext = Next<OrderListState, OrderListIntent, OrderListOutput>

/**
 * 訂單清單的 reducer
 *
 * @property orders 全部訂單的查詢
 * @property campaigns 全部開團的查詢
 * @property lookups 全部主檔的查詢
 * @property edits 訂單的寫入
 * @property preferences AI 摘要偏好的來源
 * @property environmentEvents App 共用的環境事件
 * @property clock 現在時間的來源
 * @property calendarSource 裝置曆法設定的來源
 * @property nameCollator 名稱的排序規則
 */
internal class OrderListReducer(
    private val orders: LedgerQuerySource<List<LedgerOrder>>,
    private val campaigns: LedgerQuerySource<List<Campaign>>,
    private val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    private val edits: OrderEdits,
    private val preferences: PreferencesRepository,
    private val environmentEvents: AppEnvironmentEventBus,
    private val clock: Clock,
    private val calendarSource: LedgerCalendarSource,
    private val nameCollator: NameCollator,
) : Reducer<OrderListState, OrderListIntent, OrderListOutput> {

    /**
     * 還沒有讀到帳本、沒有任何篩選的狀態
     *
     * @return 載入中
     */
    override fun initialState(): OrderListState = OrderListState()

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(state: OrderListState, intent: OrderListIntent): OrderListNext = when (intent) {
        Started -> Next(state, observeEverything())

        is LedgerReceived -> state.receivingLedger(intent, nameCollator)

        LedgerLoadFailed -> Next(state.failingLedger())

        is LookupsReceived -> state.receivingLookups(intent.result, nameCollator)

        LookupsLoadFailed -> Next(state.copy(inputs = state.inputs.copy(isLookupReloadNeeded = true)))

        OrderListIntent.ScreenAppeared -> state.reloadingFailedSources(
            orders,
            campaigns,
            lookups,
            readDateContext(state).takeUnless { state.inputs.tab.isCatchingUp },
        )

        OrderListIntent.RetryRequested ->
            state.reloadingFailedSources(orders, campaigns, lookups, readDateContext(state))

        is OrderListIntent.TabVisibilityChanged ->
            state.changingVisibility(intent.isVisible, readDateContext(state))

        EnvironmentChanged -> state.receivingEnvironmentChange(readDateContext(state))

        is DateContextRead ->
            state
                .copy(inputs = state.inputs.copy(moment = intent.moment))
                .deriving(nameCollator, isContinuingCatchUp = state.inputs.tab.isCatchingUp)

        DateContextUnavailable -> state.missingDateContext(nameCollator)

        DerivationFailed -> Next(state.failingDerivation())

        is DataDerived -> state.receivingData(intent.data)

        is OrderListIntent.SearchTextChanged -> state.filtering { copy(searchText = intent.text) }

        is OrderListIntent.StatusFilterSelected -> state.filtering { copy(statusFilter = intent.status) }

        is OrderListIntent.DatePeriodSelected -> state.filtering { copy(datePeriod = intent.period) }

        is OrderListIntent.PaymentMethodSelected ->
            state.filtering { copy(selectedPaymentMethod = intent.paymentMethod) }

        OrderListIntent.FiltersCleared -> state.clearingFilters()

        is OrderListIntent.CustomerOrdersRequested -> state.showingOnly(
            searchText = intent.customerName,
            categories = emptySet(),
            readDateContext = readDateContext(state),
        )

        is OrderListIntent.CategoryOrdersRequested -> state.showingOnly(
            searchText = "",
            categories = setOf(intent.categoryName),
            readDateContext = readDateContext(state),
        )

        OrderListIntent.SelectionModeToggled -> Next(state.togglingSelectionMode())

        is OrderListIntent.OrderSelectionToggled -> Next(state.togglingSelection(intent.orderId))

        OrderListIntent.SelectAllTapped ->
            Next(state.selecting(state.rows.mapTo(mutableSetOf()) { it.id }))

        OrderListIntent.SelectionCleared -> Next(state.selecting(emptySet()))

        is OrderListIntent.BatchStatusSelected -> state.changingSelectedStatus(intent.status, edits)

        is OrderListIntent.StatusChangeRequested ->
            state.changingStatus(intent.orderId, intent.status, edits)

        is StatusWriteFinished -> state.finishingStatusWrite(intent)

        OrderListIntent.NewOrderTapped ->
            state.navigating(Destination.OrderForm(OrderEditSeed.New(campaignName = null)))

        is OrderListIntent.EditOrderTapped -> state.editingOrder(intent.orderId)

        is OrderListIntent.MergeOrderTapped -> state.mergingOrder(intent.orderId)

        is OrderListIntent.DeleteOrderTapped -> Next(state.askingDeletion(intent.orderId))

        OrderListIntent.DeleteConfirmed -> state.deleting(edits)

        OrderListIntent.DeleteCancelled -> Next(state.copy(deleteConfirmation = null))

        is OrderDeleted -> state.finishingDeletion(intent.orderId)

        is OrderDeleteFailed -> Next(state.failingDeletion(intent.orderId))

        OrderListIntent.NoticeDismissed -> Next(state.copy(notice = null))

        OrderListIntent.AiSummaryTapped -> state.summarizing(preferences, nameCollator)

        is AiSummaryPrepared -> Next(
            state,
            outputs = listOf(
                OrderListOutput.AiSummaryRequested(intent.prompt, intent.providerId, intent.chosenModel),
            ),
        )

        AiSummaryUnavailable -> Next(state.copy(isAiSummaryDisabledAlertShown = true))

        OrderListIntent.AiSummaryAlertDismissed -> Next(state.copy(isAiSummaryDisabledAlertShown = false))

        OrderListIntent.AiSettingsTapped -> Next(
            state.copy(isAiSummaryDisabledAlertShown = false),
            outputs = listOf(OrderListOutput.Navigate(Destination.Settings)),
        )

        OrderListIntent.FilterSheetTapped -> Next(state.openingFilterSheet())

        is OrderListIntent.SheetDatePeriodSelected ->
            Next(state.updatingSheet { copy(datePeriod = intent.period) })

        is OrderListIntent.SheetCategoryToggled ->
            Next(
                state.updatingSheet {
                    copy(selectedCategories = selectedCategories.togglingCategory(intent.category))
                },
            )

        OrderListIntent.SheetAllCategoriesTapped -> Next(state.updatingSheet { copy(selectedCategories = emptySet()) })

        is OrderListIntent.SheetCategoryGroupToggled ->
            Next(state.updatingSheet { togglingGroup(intent.kind) })

        is OrderListIntent.SheetSearchChanged -> Next(state.updatingSheet { copy(searchText = intent.text) })

        is OrderListIntent.SheetPaymentMethodSelected ->
            Next(state.updatingSheet { copy(selectedPaymentMethod = intent.paymentMethod) })

        OrderListIntent.SheetClearTapped -> Next(state.clearingSheet())

        OrderListIntent.SheetApplyTapped -> state.applyingSheet()

        OrderListIntent.SheetCancelTapped -> Next(state.cancellingSheet())

        OrderListIntent.SheetDiscardConfirmed, OrderListIntent.SheetDismissed ->
            Next(state.copy(filterSheet = null))

        OrderListIntent.SheetDiscardCancelled ->
            Next(state.updatingSheet { copy(isDiscardConfirmationShown = false) })

        OrderListIntent.CategoryPickerTapped -> Next(state.openingCategoryPicker())

        is OrderListIntent.PickerCategoryToggled ->
            Next(
                state.updatingPicker {
                    copy(selectedCategories = selectedCategories.togglingCategory(intent.category))
                },
            )

        OrderListIntent.PickerAllCategoriesTapped ->
            Next(state.updatingPicker { copy(selectedCategories = emptySet()) })

        is OrderListIntent.PickerCategoryGroupToggled ->
            Next(state.updatingPicker { togglingGroup(intent.kind) })

        is OrderListIntent.PickerSearchChanged ->
            Next(state.updatingPicker { copy(searchText = intent.text) })

        OrderListIntent.PickerDoneTapped -> state.applyingPicker()

        OrderListIntent.PickerCancelTapped -> Next(state.cancellingPicker())

        OrderListIntent.PickerDiscardConfirmed, OrderListIntent.PickerDismissed ->
            Next(state.copy(categoryPicker = null))

        OrderListIntent.PickerDiscardCancelled ->
            Next(state.updatingPicker { copy(isDiscardConfirmationShown = false) })
    }

    /**
     * 開始時要啟動的訂閱與第一次讀取時間
     *
     * @return 副作用
     */
    private fun observeEverything(): List<Effect<OrderListIntent>> = listOf(
        observeStatisticsLedger<OrderListIntent>(
            key = OrderListEffectKey.OBSERVE_LEDGER,
            orders = orders,
            campaigns = campaigns,
            loadFailed = LedgerLoadFailed,
            received = { ledger, isCampaignReadFailed -> LedgerReceived(ledger, isCampaignReadFailed) },
        ),
        observeOrderListLookups(lookups),
        observeEnvironment<OrderListIntent>(
            key = OrderListEffectKey.OBSERVE_ENVIRONMENT,
            events = environmentEvents,
            changed = EnvironmentChanged,
        ),
        readDateContext(initialState()),
    )

    /**
     * 讀取現在時間與曆法，曆法無效時沿用上一次的
     *
     * @param state 目前的狀態
     * @return 讀取的副作用
     */
    private fun readDateContext(state: OrderListState): Effect<OrderListIntent> =
        readOrderListDateContext(clock, calendarSource, state.inputs.moment?.calendarSettings)
}
