package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryOutput
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDeleteConfirmation
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterSheet
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeOutput
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

/** 測試訂單分頁裡案例表以外的規則：清單還在讀取、表單的結果與 AI 摘要 */
class OrdersCoordinatorTest {

    /** 訂單分頁的返回堆疊 */
    private val backStack = TabBackStack<AppScreenKey>(root = AppScreenKey.OrderList, restored = null)

    /** 代替訂單清單的 Store */
    private val list = FakeStore<OrderListState, OrderListIntent, OrderListOutput>(
        initialState = orderListState(listOf("A", "B")),
        trigger = OrderListIntent.ScreenAppeared,
    )

    /** 訂單分頁是不是目前的分頁 */
    private var isTabSelected = true

    /** 要求過的目的地 */
    private val destinations = mutableListOf<Destination>()

    /** 受測的導覽 */
    private val coordinator = OrdersCoordinator(
        backStack = backStack,
        list = { StoreHandle(list.store) {} },
        isTabSelected = { isTabSelected },
        navigate = destinations::add,
    )

    /** 清單之上的畫面 */
    private val screens: List<AppScreenKey>
        get() = backStack.entries.drop(1).map { it.key }

    // spectra-scenario: navigation-path-integrity / Customer navigation uses the existing search result
    /** 驗證清單還在讀取時先保留詳情，讀完之後沒有列出才收起 */
    @Test
    fun showOrders_清單還在讀取_讀完之後才收起沒有列出的詳情() {
        // Given
        coordinator.openDetail("A")
        list.respond = { _, _ -> orderListState(loadState = OrderListLoadState.LOADING) }

        // When
        coordinator.showOrders(OrderListIntent.CustomerOrdersRequested("王小明"))
        coordinator.listStateChanged()
        val whileLoading = screens
        list.update(orderListState(listOf("B")))
        coordinator.listStateChanged()

        // Then
        assertEquals(listOf<AppScreenKey>(AppScreenKey.OrderDetail("A")), whileLoading)
        assertEquals(emptyList(), screens)
    }

    /** 驗證讀完之後仍列出的詳情保留原本的那一層，之後清單的內容改變也不收起 */
    @Test
    fun showOrders_讀完之後仍有列出_保留原本的詳情() {
        // Given
        coordinator.openDetail("A")
        val entries = backStack.entries
        list.respond = { _, _ -> orderListState(loadState = OrderListLoadState.LOADING) }

        // When
        coordinator.showOrders(OrderListIntent.CategoryOrdersRequested("服飾"))
        list.update(orderListState(listOf("A")))
        coordinator.listStateChanged()
        list.update(orderListState(listOf("B")))
        coordinator.listStateChanged()

        // Then
        assertEquals(entries, backStack.entries)
    }

    // spectra-scenario: shared-presentation-store / The orders of a customer are opened after a change
    /** 驗證列還沒跟上帳本時保留詳情，清單整理好再送出篩選改變之後才收起沒有列出的詳情 */
    @Test
    fun showOrders_列還沒跟上帳本_整理好之後才收起沒有列出的詳情() {
        // Given
        coordinator.openDetail("A")
        list.respond = { _, _ -> orderListState(listOf("B"), isFilterResultPending = true) }

        // When
        coordinator.showOrders(OrderListIntent.CustomerOrdersRequested("王小明"))
        coordinator.handleList(OrderListOutput.FiltersChanged)
        coordinator.listStateChanged()
        val whilePending = screens
        list.update(orderListState(listOf("B")))
        coordinator.listStateChanged()
        coordinator.handleList(OrderListOutput.FiltersChanged)

        // Then
        assertEquals(listOf<AppScreenKey>(AppScreenKey.OrderDetail("A")), whilePending)
        assertEquals(emptyList(), screens)
    }

    /** 驗證準備 AI 摘要的期間離開訂單分頁時不開啟，回到分頁也不會看到過時的摘要 */
    @Test
    fun handleList_離開分頁之後才準備好AI摘要_不開啟() {
        // Given
        isTabSelected = false

        // When
        coordinator.handleList(OrderListOutput.AISummaryRequested("內容", PROVIDER, MODEL))

        // Then
        assertEquals(emptyList(), screens)
    }

    /** 驗證等待讀取的期間使用者開啟了另一筆訂單時，讀完之後不收起它 */
    @Test
    fun openDetail_清單還在讀取_不受之前的篩選影響() {
        // Given
        list.respond = { _, _ -> orderListState(loadState = OrderListLoadState.LOADING) }
        coordinator.showOrders(OrderListIntent.CustomerOrdersRequested("王小明"))

        // When
        coordinator.openDetail("C")
        list.update(orderListState(listOf("A")))
        coordinator.listStateChanged()

        // Then
        assertEquals(listOf<AppScreenKey>(AppScreenKey.OrderDetail("C")), screens)
    }

    /** 驗證表單開著時不換掉底下的詳情，輸入中的內容不會消失 */
    @Test
    fun openDetail_開著表單_不做事() {
        // Given
        coordinator.openDetail("A")
        coordinator.present(AppScreenKey.OrderForm(OrderFormOpening.Existing("A")))
        val entries = backStack.entries

        // When
        coordinator.openDetail("B")

        // Then
        assertEquals(entries, backStack.entries)
    }

    /** 驗證清單的篩選面板開著時不開啟表單，避免兩個視窗疊在一起 */
    @Test
    fun present_清單開著篩選面板_不做事() {
        // Given
        list.update(orderListState(filterSheet = makeFilterSheet()))

        // When
        coordinator.present(AppScreenKey.OrderForm(OrderFormOpening.New(campaignName = null)))

        // Then
        assertEquals(emptyList(), screens)
    }

    /** 驗證表單儲存或取消之後只關閉自己，底下的詳情保留 */
    @Test
    fun handleEdit_儲存或取消_只關閉表單() {
        val outputs = listOf(
            OrderEditOutput.CloseRequested,
            OrderEditOutput.OrderCreated("C"),
            OrderEditOutput.OrderUpdated("A"),
        )
        for (output in outputs) {
            // Given
            coordinator.openDetail("A")
            coordinator.present(AppScreenKey.OrderForm(OrderFormOpening.Existing("A")))

            // When
            coordinator.handleEdit(backStack.entries.last().id, output)

            // Then
            assertEquals(listOf<AppScreenKey>(AppScreenKey.OrderDetail("A")), screens, "輸出：$output")
        }
    }

    // spectra-scenario: navigation-path-integrity / Deletion invalidates the destination without replacement
    /** 驗證合併儲存之後，來源訂單的詳情跟著關閉 */
    @Test
    fun handleEdit_合併完成_關閉表單與來源訂單的詳情() {
        // Given
        coordinator.openDetail("A")
        coordinator.present(AppScreenKey.OrderForm(OrderFormOpening.Merge("A", "B", keptPhotoHashes = emptyList())))

        // When
        coordinator.handleEdit(backStack.entries.last().id, OrderEditOutput.OrdersMerged("C", listOf("A", "B")))

        // Then
        assertEquals(emptyList(), screens)
    }

    /** 驗證選好要合併的訂單時已經切換到其他分頁，不再開啟確認表單 */
    @Test
    fun handleMerge_選好訂單時不在訂單分頁_只關閉合併流程() {
        // Given
        coordinator.present(AppScreenKey.OrderMerge("A"))
        isTabSelected = false

        // When
        coordinator.handleMerge(
            backStack.entries.last().id,
            OrderMergeOutput.SourcesSelected(OrderEditSeed.Merge("A", "B", keptPhotoHashes = emptyList())),
        )

        // Then
        assertEquals(emptyList(), screens)
    }

    /** 驗證詳情要求的目的地交給 App 層級的導覽 */
    @Test
    fun handleDetail_要求開啟目的地_轉交出去() {
        // Given
        coordinator.openDetail("A")
        val destination = Destination.OrderMerge("A")

        // When
        coordinator.handleDetail(backStack.entries.last().id, OrderDetailOutput.Navigate(destination))

        // Then
        assertEquals(listOf<Destination>(destination), destinations)
    }

    /** 驗證 AI 摘要的內容只放在記憶體，關閉之後清除，再次開啟是另一個編號 */
    @Test
    fun handleAISummary_關閉後再開啟_內容屬於最近一次() {
        // Given
        coordinator.handleList(OrderListOutput.AISummaryRequested("第一次", PROVIDER, MODEL))
        val first = assertNotNull(screens.single() as? AppScreenKey.AISummary)
        val firstRequest = coordinator.aiSummaryRequest(first.requestId)

        // When
        coordinator.handleAISummary(backStack.entries.last().id, AISummaryOutput.CloseRequested)
        val afterClosing = coordinator.aiSummaryRequest(first.requestId)
        coordinator.handleList(OrderListOutput.AISummaryRequested("第二次", PROVIDER, MODEL))
        val second = assertNotNull(screens.single() as? AppScreenKey.AISummary)

        // Then
        assertEquals("第一次", firstRequest?.prompt)
        assertNull(afterClosing)
        assertEquals("第二次", coordinator.aiSummaryRequest(second.requestId)?.prompt)
        assertNull(coordinator.aiSummaryRequest(first.requestId), "舊的編號讀到新的內容")
    }

    /** 驗證準備內容的期間出現確認框、篩選面板或表單時，不開啟 AI 摘要 */
    @Test
    fun handleList_準備好AI摘要時已有其他視窗_不開啟() {
        val request = OrderListOutput.AISummaryRequested("內容", PROVIDER, MODEL)
        val blockedStates = listOf(
            orderListState(deleteConfirmation = OrderListDeleteConfirmation("A", "王小明")),
            orderListState(filterSheet = makeFilterSheet()),
        )
        for (state in blockedStates) {
            // Given
            list.update(state)

            // When
            coordinator.handleList(request)

            // Then
            assertEquals(emptyList(), screens, "狀態：$state")
        }

        // Given
        list.update(orderListState())
        coordinator.present(AppScreenKey.OrderMerge("A"))

        // When
        coordinator.handleList(request)

        // Then
        assertEquals(listOf<AppScreenKey>(AppScreenKey.OrderMerge("A")), screens)
    }

    /**
     * 建立開著的篩選面板
     *
     * @return 沒有修改過的面板
     */
    private fun makeFilterSheet(): OrderListFilterSheet = OrderListFilterSheet(
        datePeriod = OrderListDatePeriod.ALL,
        selectedCategories = emptySet(),
        selectedPaymentMethod = null,
        searchText = "",
        categoryGroups = emptyList(),
        hasUnappliedChanges = false,
        isDiscardConfirmationShown = false,
    )

    /** 測試共用的 AI 設定 */
    private companion object {

        /** 提供 AI 的服務 */
        const val PROVIDER = "anthropic"

        /** 使用的模型 */
        const val MODEL = "claude-haiku-5-5"
    }
}
