@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.snapshots.Snapshot
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import com.leoho.buyledger.ui.overlay.PresentationTracker
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent

/**
 * 以正式的 Coordinator 執行一個導覽案例；每一層畫面都有自己的模擬 Store，建立與關閉的時機和顯示導覽的元件相同
 *
 * @param start 一開始的狀態
 * @property scope 執行案例的測試
 */
internal class NavigationCaseRunner(start: NavigationStart, private val scope: TestScope) {

    /** 代替 App 層級的 Store */
    private val session = MockAppSession(
        if (start.isDataAvailable) LaunchPhase.DataAvailable else LaunchPhase.Preparing(isUpdatingData = false),
    )

    /** 代替四個根畫面的 Store */
    private val rootStores = MockRootStores(orderListState(start.listedOrders))

    /** 受測的導覽 */
    private val coordinator = AppCoordinator(
        sessionState = session.state,
        sendToSession = session::send,
        rootStoreFactories = rootStores.factories,
        restored = start.toSnapshot(),
        scope = scope.backgroundScope,
        presentations = PresentationTracker(),
    )

    /** 根畫面的 Store 建立之後收到的顯示與離開，依收到的順序 */
    val visibilityChanges: List<TabVisibility>
        get() = rootStores.visibilityChanges

    /** 目前每一層畫面，不含分頁的第一個畫面 */
    private val openScreens = mutableListOf<CaseScreen<*>>()

    /** 已經關閉的畫面，依關閉的順序 */
    private val closedScreens = mutableListOf<CaseScreen<*>>()

    /** 案例開始之後建立的畫面 */
    private val openedKeys = mutableListOf<AppScreenKey>()

    init {
        settle()
        openedKeys.clear()
    }

    /**
     * 依序執行每一件事，每次都等到畫面不再改變
     *
     * @param events 發生的事
     * @return 全部發生之後的結果
     */
    fun run(events: List<NavigationEvent>): NavigationOutcome {
        events.forEach { event ->
            perform(event)
            settle()
        }
        val stacks = AppTab.entries.associateWith { tab ->
            coordinator.navigation.backStacks
                .getValue(tab.name)
                .entries
                .drop(1)
                .map { it.key }
        }
        return NavigationOutcome(
            selectedTab = coordinator.selectedTab,
            stacks = stacks.mapValues { (_, keys) -> keys.filterNot { it.isForm } },
            form = stacks.values.flatten().singleOrNull { it.isForm },
            opened = openedKeys.sortedByName(),
            closed = closedScreens.map { it.entry.key }.sortedByName(),
            listRequests = rootStores.orderListRequests,
            closedDetailNotice = coordinator.orders.closedDetailNotice,
            isShowingUnpaidOnly = coordinator.campaigns.isShowingUnpaidOnly,
        )
    }

    /**
     * 執行一件事
     *
     * @param event 發生的事
     */
    private fun perform(event: NavigationEvent) {
        when (event) {
            is NavigationEvent.SelectTab -> coordinator.select(parseTab(event.tab))

            is NavigationEvent.Navigate -> {
                rootStores.orderList.respond = { state, intent ->
                    // 只有篩選的要求會改變列出的訂單
                    val listedOrders = event.listedOrders.takeIf { intent !is OrderListIntent.TabVisibilityChanged }
                    listedOrders?.let { orderListState(it) } ?: state
                }
                coordinator.navigate(parseDestination(event.destination))
            }

            is NavigationEvent.OpenTool -> coordinator.more.open(parseScreen(event.screen))

            is NavigationEvent.ScreenOutput -> findScreen(parseScreen(event.screen)).send(event)

            is NavigationEvent.ListFiltersChanged -> {
                event.results.forEach {
                    rootStores.orderList.emit(OrderListOutput.FiltersChanged, state = orderListState(it))
                }
                deliverListOutputs()
            }

            is NavigationEvent.ListContentChanged -> rootStores.orderList.update(orderListState(event.listedOrders))

            is NavigationEvent.OrdersExcludedByDatePeriod -> {
                rootStores.orderList.emit(OrderListOutput.OrdersExcludedByDatePeriod(event.orders))
                deliverListOutputs()
            }

            is NavigationEvent.OrderRemoved -> {
                event.orders.forEach { rootStores.orderList.emit(OrderListOutput.OrderRemoved(it)) }
                deliverListOutputs()
            }

            NavigationEvent.Back -> coordinator.navigation.selectedBackStack.pop()

            NavigationEvent.AcknowledgeNotice -> coordinator.orders.dismissClosedDetailNotice()
        }
    }

    /** 取走訂單清單的輸出，App 在前景時由根畫面的收取工作執行 */
    private fun deliverListOutputs() {
        checkNotNull(coordinator.rootStores) { "帳本還不能使用" }.orderList.deliverOutputs()
    }

    /** 處理導覽的改變，直到沒有畫面再開啟或關閉 */
    private fun settle() {
        do {
            // App 由 Compose 通知狀態改變，單元測試要自己通知
            Snapshot.sendApplyNotifications()
            scope.runCurrent()
        } while (syncScreens())
    }

    /**
     * 為新的每一層建立 Store，並關閉已經移除的
     *
     * @return 有沒有畫面開啟或關閉
     */
    private fun syncScreens(): Boolean {
        val layers = coordinator.navigation.backStacks.flatMap { (tabId, backStack) ->
            backStack.entries.drop(1).map { Layer(tabId, it) }
        }
        val removed = openScreens.filterNot { it.layer in layers }
        val added = layers - openScreens.map { it.layer }.toSet()
        openScreens -= removed.toSet()
        openScreens += added.map(::makeScreen)
        openedKeys += added.map { it.entry.key }
        closedScreens += removed
        removed.forEach { it.close() }
        return removed.isNotEmpty() || added.isNotEmpty()
    }

    /**
     * 找出送出輸出的畫面，開著的優先，其次是最近關閉的
     *
     * @param key 畫面
     * @return 送出輸出的畫面
     * @throws NoSuchElementException 這個畫面沒有開啟過時
     */
    private fun findScreen(key: AppScreenKey): CaseScreen<*> =
        (openScreens + closedScreens.asReversed()).first { it.entry.key == key }

    /**
     * 建立一層的模擬 Store，並接上正式的輸出處理
     *
     * @param layer 新的一層
     * @return 開著的畫面
     */
    private fun makeScreen(layer: Layer): CaseScreen<*> {
        val entryId = layer.entry.id
        return when (layer.entry.key) {
            is AppScreenKey.OrderDetail ->
                CaseScreen(layer, ::parseOrderDetailOutput) { coordinator.orders.handleDetail(entryId, it) }

            is AppScreenKey.OrderMerge ->
                CaseScreen(layer, ::parseOrderMergeOutput) { coordinator.orders.handleMerge(entryId, it) }

            is AppScreenKey.CampaignDetail ->
                CaseScreen(layer, ::parseCampaignDetailOutput) { coordinator.campaigns.handleDetail(entryId, it) }

            else -> CaseScreen<Unit>(layer, { name, _ -> error("案例沒有這個輸出：$name") }) {}
        }
    }

    /**
     * 返回堆疊的一層；編號只在同一個分頁裡不重複
     *
     * @property tabId 所在的分頁
     * @property entry 返回堆疊的內容
     */
    private data class Layer(val tabId: String, val entry: BackStackEntry<AppScreenKey>)

    /**
     * 開啟過的一個畫面
     *
     * @param O 輸出的型別
     * @property layer 所在的一層
     * @property parseOutput 由案例表的名稱與內容讀出輸出
     * @property handleOutput 正式的輸出處理
     */
    private class CaseScreen<O : Any>(
        val layer: Layer,
        private val parseOutput: (String, String?) -> O,
        private val handleOutput: (O) -> Unit,
    ) {

        /** 返回堆疊的內容 */
        val entry: BackStackEntry<AppScreenKey>
            get() = layer.entry

        /** 沒有邏輯的 Store */
        private val mock = MockStore<Unit, Unit, O>(initialState = Unit, trigger = Unit)

        /** 取走輸出與關閉的規則 */
        private val handle = StoreHandle(mock.store, handleOutput)

        /**
         * 送出一個輸出；已經關閉時直接交給輸出處理，代表寫入等工作在離開之後才完成
         *
         * @param event 案例表的輸出
         */
        fun send(event: NavigationEvent.ScreenOutput) {
            val output = parseOutput(event.output, event.value)
            if (mock.isClosed) {
                handleOutput(output)
                return
            }
            mock.emit(output)
            if (event.isTaken) handle.deliverOutputs()
        }

        /** 畫面已經從返回堆疊移除 */
        fun close() {
            handle.close()
        }
    }
}

/** 是不是佔滿視窗的表單 */
private val AppScreenKey.isForm: Boolean
    get() = presentation == ScreenPresentation.Form
