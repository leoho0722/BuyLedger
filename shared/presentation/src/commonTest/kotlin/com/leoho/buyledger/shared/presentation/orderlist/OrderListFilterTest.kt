package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試清單條件、篩選面板與類別選擇器的規則，直接呼叫 reducer */
class OrderListFilterTest {

    /** 篩選範例的訂單：三筆分屬不同類別、付款方式與狀態 */
    private val orders = listOf(
        makeListOrder("A", categories = listOf("美妝"), paymentMethod = "Card"),
        makeListOrder("B", categories = listOf("書籍"), paymentMethod = "Cash", status = OrderStatus.PURCHASED),
        makeListOrder("C", categories = listOf("零食"), paymentMethod = "Card", customerName = "Bob"),
    )

    /**
     * 以全新的 reducer 執行一個測試
     *
     * @param body 對 reducer 的操作與驗證
     * @return 測試的結果
     */
    private fun withReducer(body: OrderListReducer.() -> Unit): TestResult = runTest {
        makeListReducer(backgroundScope).body()
    }

    /**
     * 類別分成進行中與其他兩組的清單
     *
     * @return 進行中是文具，其他是三筆範例訂單的類別
     */
    private fun OrderListReducer.twoGroupState(): OrderListState {
        val state = loadedListState(orders)
        val data = makeOrderListData(
            orders + makeListOrder("D", categories = listOf("文具"), campaignNames = listOf("春季團")),
            listOf(makeCampaign("春季團")),
            OrderListCatalog(),
            makeListMoment(),
            state.inputs.data,
            listCollator,
        )
        return state.receivingData(data).state
    }

    /**
     * 列依目前的帳本整理好的狀態
     *
     * @return 帳本和整理用的訂單是同一份
     */
    private fun currentState(): OrderListState {
        val state = loadedListState(orders)
        return state.copy(inputs = state.inputs.copy(ledger = StatisticsLedger(orders, emptyList())))
    }

    /**
     * 帳本換成多了一筆訂單
     *
     * @return 新的帳本內容
     */
    private fun newerLedger(): StatisticsLedger = StatisticsLedger(orders + makeListOrder("D"), emptyList())

    /**
     * 依帳本整理出的內容
     *
     * @param state 提供上一次整理結果的狀態
     * @param ledger 要整理的帳本
     * @param moment 時間與曆法
     * @return 整理好的內容
     */
    private fun derivedData(
        state: OrderListState,
        ledger: StatisticsLedger,
        moment: OrderListMoment = makeListMoment(),
    ): OrderListData = makeOrderListData(
        ledger.orders,
        ledger.campaigns,
        OrderListCatalog(),
        moment,
        state.inputs.data,
        listCollator,
    )

    /** 驗證列依目前的帳本整理時，改條件立刻通知父層 */
    @Test
    fun filtering_列依目前的帳本整理_立刻通知() = withReducer {
        // Given
        val state = currentState()

        // When
        val search = reduceAll(state, OrderListIntent.SearchTextChanged("bob"))
        val customer = reduceAll(state, OrderListIntent.CustomerOrdersRequested("Bob"))

        // Then
        assertEquals(listOf(OrderListOutput.FiltersChanged), search.outputs)
        assertEquals(listOf(OrderListOutput.FiltersChanged), customer.outputs)
        assertFalse(search.state.isFilterResultPending)
        assertFalse(customer.state.isFilterResultPending)
    }

    /** 驗證列還沒跟上帳本時指定客戶，整理好才通知，而且只通知一次 */
    @Test
    fun filtering_列還沒跟上帳本_整理好才通知一次() = withReducer {
        // Given
        val ledger = newerLedger()
        val stale = reduceAll(currentState(), LedgerReceived(ledger, isCampaignReadFailed = false)).state
        val data = derivedData(stale, ledger)

        // When
        val requested = reduceAll(stale, OrderListIntent.CustomerOrdersRequested("Bob"))
        val derived = reduceAll(requested.state, DataDerived(data))
        val again = reduceAll(derived.state, DataDerived(data))

        // Then
        assertEquals(emptyList(), requested.outputs)
        assertTrue(requested.state.isFilterResultPending)
        assertEquals(listOf(OrderListOutput.FiltersChanged), derived.outputs)
        assertFalse(derived.state.isFilterResultPending)
        assertEquals(listOf("C"), derived.state.listedIds())
        assertEquals(emptyList(), again.outputs)
    }

    /** 驗證等待期間又改條件時一併延後，整理好只通知一次 */
    @Test
    fun filtering_等待期間再改條件_整理好只通知一次() = withReducer {
        // Given
        val ledger = newerLedger()
        val stale = reduceAll(currentState(), LedgerReceived(ledger, isCampaignReadFailed = false)).state
        val pending = reduceAll(stale, OrderListIntent.CustomerOrdersRequested("Bob")).state

        // When
        val changed = reduceAll(pending, OrderListIntent.SearchTextChanged("amy"))
        val derived = reduceAll(changed.state, DataDerived(derivedData(stale, ledger)))

        // Then
        assertEquals(emptyList(), changed.outputs)
        assertTrue(changed.state.isFilterResultPending)
        assertEquals(listOf(OrderListOutput.FiltersChanged), derived.outputs)
        assertEquals(listOf("A", "B", "D"), derived.state.listedIds())
    }

    /** 驗證整理失敗時清掉等待的記號，不送出通知 */
    @Test
    fun reduce_等待中整理失敗_清掉記號而且不通知() = withReducer {
        // Given
        val stale = reduceAll(currentState(), LedgerReceived(newerLedger(), isCampaignReadFailed = false)).state
        val pending = reduceAll(stale, OrderListIntent.CustomerOrdersRequested("Bob")).state

        // When
        val failed = reduceAll(pending, DerivationFailed)

        // Then
        assertEquals(emptyList(), failed.outputs)
        assertFalse(failed.state.isFilterResultPending)
    }

    /** 驗證整理失敗之後再改條件時不等待，依目前的列立刻通知；重新整理啟動後恢復等待 */
    @Test
    fun filtering_整理失敗後再改條件_立刻通知() = withReducer {
        // Given
        val failed = reduceAll(
            currentState(),
            LedgerReceived(newerLedger(), isCampaignReadFailed = false),
            DerivationFailed,
        ).state

        // When
        val changed = reduceAll(failed, OrderListIntent.SearchTextChanged("bob"))
        val retried = reduceAll(changed.state, DateContextRead(makeListMoment()))
        val changedAgain = reduceAll(retried.state, OrderListIntent.SearchTextChanged("amy"))

        // Then
        assertEquals(listOf(OrderListOutput.FiltersChanged), changed.outputs)
        assertFalse(changed.state.isFilterResultPending)
        assertEquals(emptyList(), changedAgain.outputs)
        assertTrue(changedAgain.state.isFilterResultPending)
    }

    /** 驗證整理失敗之後離開畫面，回來指定客戶時先等補算完成，不依舊的列通知 */
    @Test
    fun customerOrdersRequested_整理失敗後離開又回來_等補算完才通知() = withReducer {
        // Given
        val ledger = newerLedger()
        val returned = reduceAll(
            currentState(),
            LedgerReceived(ledger, isCampaignReadFailed = false),
            DerivationFailed,
            OrderListIntent.TabVisibilityChanged(isVisible = false),
            LedgerReceived(ledger, isCampaignReadFailed = false),
            OrderListIntent.TabVisibilityChanged(isVisible = true),
        ).state

        // When
        val requested = reduceAll(returned, OrderListIntent.CustomerOrdersRequested("Bob"))
        val derived = reduceAll(requested.state, DataDerived(derivedData(returned, ledger)))

        // Then
        assertEquals(emptyList(), requested.outputs)
        assertTrue(requested.state.isFilterResultPending)
        assertEquals(listOf(OrderListOutput.FiltersChanged), derived.outputs)
        assertFalse(derived.state.isFilterResultPending)
    }

    /** 驗證從來沒有讀到日期脈絡時清掉等待的記號，之後改條件立刻通知 */
    @Test
    fun filtering_讀不到日期脈絡後再改條件_立刻通知() = withReducer {
        // Given
        val pending = reduceAll(
            initialState(),
            LedgerReceived(StatisticsLedger(orders, emptyList()), isCampaignReadFailed = false),
            OrderListIntent.SearchTextChanged("bob"),
        )

        // When
        val missing = reduceAll(pending.state, DateContextUnavailable)
        val changed = reduceAll(missing.state, OrderListIntent.SearchTextChanged("amy"))

        // Then
        assertTrue(pending.state.isFilterResultPending)
        assertEquals(emptyList(), missing.outputs)
        assertFalse(missing.state.isFilterResultPending)
        assertEquals(listOf(OrderListOutput.FiltersChanged), changed.outputs)
        assertFalse(changed.state.isFilterResultPending)
    }

    /** 驗證整理同時多排除訂單又完成等待中的條件改變時兩個輸出都送，排除的在前 */
    @Test
    fun reduce_整理後多排除訂單又有等待中的通知_依序送出兩個() = withReducer {
        // Given
        val thisMonth = reduceAll(currentState(), OrderListIntent.DatePeriodSelected(OrderListDatePeriod.THIS_MONTH))
        val ledger = newerLedger()
        val june = makeListMoment(taipeiTime("2026-06-01T09:00:00"))
        val pending = reduceAll(
            thisMonth.state,
            LedgerReceived(ledger, isCampaignReadFailed = false),
            OrderListIntent.SearchTextChanged("bob"),
            DateContextRead(june),
        ).state

        // When
        val derived = reduceAll(pending, DataDerived(derivedData(pending, ledger, june)))

        // Then
        assertEquals(
            listOf(OrderListOutput.OrdersExcludedByDatePeriod(listOf("C")), OrderListOutput.FiltersChanged),
            derived.outputs,
        )
    }

    /** 驗證讀到帳本但還沒整理出內容時指定類別，整理好才通知 */
    @Test
    fun reduce_還沒整理出內容就指定類別_整理好才通知() = withReducer {
        // Given
        val ledger = StatisticsLedger(orders, emptyList())
        val received = reduceAll(initialState(), LedgerReceived(ledger, isCampaignReadFailed = false)).state

        // When
        val requested = reduceAll(received, OrderListIntent.CategoryOrdersRequested("書籍"))
        val ready = reduceAll(requested.state, DateContextRead(makeListMoment())).state
        val derived = reduceAll(ready, DataDerived(derivedData(ready, ledger)))

        // Then
        assertEquals(emptyList(), requested.outputs)
        assertTrue(requested.state.isFilterResultPending)
        assertEquals(listOf(OrderListOutput.FiltersChanged), derived.outputs)
        assertEquals(listOf("B"), derived.state.listedIds())
    }

    /** 驗證改狀態、日期、付款方式與搜尋文字時重新挑選列並通知父層 */
    @Test
    fun filtering_條件改變_重新挑選並通知() = withReducer {
        // Given
        val state = loadedListState(orders)

        // When
        val status = reduceAll(state, OrderListIntent.StatusFilterSelected(OrderStatus.PURCHASED))
        val payment = reduceAll(state, OrderListIntent.PaymentMethodSelected("Card"))
        val period = reduceAll(state, OrderListIntent.DatePeriodSelected(OrderListDatePeriod.LAST_MONTH))
        val search = reduceAll(state, OrderListIntent.SearchTextChanged("bob"))

        // Then
        assertEquals(listOf("B"), status.state.listedIds())
        assertEquals(listOf("A", "C"), payment.state.listedIds())
        assertEquals(emptyList(), period.state.listedIds())
        assertEquals(listOf("C"), search.state.listedIds())
        for (result in listOf(status, payment, period, search)) {
            assertEquals(listOf(OrderListOutput.FiltersChanged), result.outputs)
        }
    }

    /** 驗證多選中改變篩選或搜尋時，依新列出的訂單重新判斷是不是全選，勾選的訂單不變 */
    @Test
    fun filtering_多選中改變條件_重新判斷全選() = withReducer {
        // Given
        val cardOnly = reduceAll(
            loadedListState(orders),
            OrderListIntent.SelectionModeToggled,
            OrderListIntent.OrderSelectionToggled("A"),
            OrderListIntent.OrderSelectionToggled("C"),
            OrderListIntent.PaymentMethodSelected("Card"),
        ).state

        // When
        val all = reduceAll(cardOnly, OrderListIntent.PaymentMethodSelected(null)).state
        val none = reduceAll(cardOnly, OrderListIntent.SearchTextChanged("找不到")).state

        // Then
        assertEquals(listOf(true, false, false), listOf(cardOnly, all, none).map { it.isAllSelected })
        assertEquals(setOf("A", "C"), all.selectedOrderIds)
    }

    /** 驗證選了原本就在用的值時不通知 */
    @Test
    fun filtering_值沒有改變_不通知() = withReducer {
        // Given
        val state = loadedListState(orders)

        // When
        val result = reduceAll(
            state,
            OrderListIntent.StatusFilterSelected(null),
            OrderListIntent.DatePeriodSelected(OrderListDatePeriod.ALL),
            OrderListIntent.PaymentMethodSelected(null),
            OrderListIntent.SearchTextChanged(""),
            OrderListIntent.FiltersCleared,
        )

        // Then
        assertEquals(state, result.state)
        assertEquals(emptyList(), result.outputs)
    }

    /** 驗證清除篩選只清日期、類別與付款方式，搜尋文字與狀態保留 */
    @Test
    fun filtersCleared_有篩選_保留搜尋與狀態() = withReducer {
        // Given
        val state = reduceAll(
            loadedListState(orders),
            OrderListIntent.SearchTextChanged("a"),
            OrderListIntent.StatusFilterSelected(OrderStatus.CONFIRMED),
            OrderListIntent.PaymentMethodSelected("Card"),
            OrderListIntent.DatePeriodSelected(OrderListDatePeriod.THIS_MONTH),
        ).state

        // When
        val result = reduceAll(state, OrderListIntent.FiltersCleared)

        // Then
        assertEquals(true, state.hasActiveFilters)
        assertEquals(false, result.state.hasActiveFilters)
        assertEquals("a", result.state.searchText)
        assertEquals(OrderStatus.CONFIRMED, result.state.statusFilter)
        assertNull(result.state.selectedPaymentMethod)
        assertEquals(listOf(OrderListOutput.FiltersChanged), result.outputs)
    }

    // spectra-scenario: navigation-path-integrity / Customer navigation uses the existing search result
    /** 驗證其他功能要求只看一位客戶時，搜尋客戶名稱，狀態、日期與類別改回全部，付款方式保留 */
    @Test
    fun customerOrdersRequested_有篩選_改成只看該客戶() = withReducer {
        // Given
        val state = reduceAll(
            loadedListState(orders),
            OrderListIntent.CategoryOrdersRequested("書籍"),
            OrderListIntent.StatusFilterSelected(OrderStatus.PURCHASED),
            OrderListIntent.DatePeriodSelected(OrderListDatePeriod.LAST_MONTH),
            OrderListIntent.PaymentMethodSelected("Card"),
        ).state

        // When
        val result = reduceAll(state, OrderListIntent.CustomerOrdersRequested("Bob"))

        // Then
        assertEquals("Bob", result.state.searchText)
        assertEquals(emptySet(), result.state.selectedCategories)
        assertNull(result.state.statusFilter)
        assertEquals(OrderListDatePeriod.ALL, result.state.datePeriod)
        assertEquals("Card", result.state.selectedPaymentMethod)
        assertEquals(listOf("C"), result.state.listedIds())
        assertEquals(listOf(OrderListOutput.FiltersChanged), result.outputs)
        assertEquals(listOf<Any>(OrderListEffectKey.DATE_CONTEXT), result.effectKeys())
    }

    /** 驗證其他功能要求只看一個類別時，搜尋文字、狀態、日期與原本的類別都換掉；之後搜尋再清空仍保留類別 */
    @Test
    fun categoryOrdersRequested_有搜尋_改成只看該類別() = withReducer {
        // Given
        val state = reduceAll(
            loadedListState(orders),
            OrderListIntent.CategoryOrdersRequested("零食"),
            OrderListIntent.SearchTextChanged("bob"),
            OrderListIntent.StatusFilterSelected(OrderStatus.PURCHASED),
            OrderListIntent.DatePeriodSelected(OrderListDatePeriod.LAST_MONTH),
        ).state

        // When
        val result = reduceAll(state, OrderListIntent.CategoryOrdersRequested("書籍"))
        val searchCleared = reduceAll(
            result.state,
            OrderListIntent.SearchTextChanged("bob"),
            OrderListIntent.SearchTextChanged(""),
        ).state

        // Then
        assertEquals(setOf("書籍"), searchCleared.selectedCategories)
        assertEquals("", result.state.searchText)
        assertNull(result.state.statusFilter)
        assertEquals(OrderListDatePeriod.ALL, result.state.datePeriod)
        assertEquals(setOf("書籍"), result.state.selectedCategories)
        assertEquals(listOf("B"), result.state.listedIds())
        assertEquals(listOf(OrderListOutput.FiltersChanged), result.outputs)
    }

    /** 驗證狀態篩選不含已取消，批次改狀態不含已合併 */
    @Test
    fun statusOptions_固定清單_排除不可選的狀態() {
        // Given
        val state = OrderListState()

        // When
        val filter = state.statusFilterOptions.map { it.status }
        val batch = state.batchTargetStatuses.map { it.status }

        // Then
        assertEquals(OrderStatus.entries - OrderStatus.CANCELLED, filter)
        assertEquals(OrderStatus.entries - OrderStatus.MERGED, batch)
    }

    /** 驗證開啟篩選面板時暫存內容是清單目前的條件，類別選擇器同時關閉；直接套用不改變條件 */
    @Test
    fun filterSheetTapped_有篩選_複製目前條件() = withReducer {
        // Given
        val state = reduceAll(
            loadedListState(orders),
            OrderListIntent.CategoryOrdersRequested("零食"),
            OrderListIntent.PaymentMethodSelected("Card"),
            OrderListIntent.DatePeriodSelected(OrderListDatePeriod.THIS_MONTH),
            OrderListIntent.CategoryPickerTapped,
        ).state

        // When
        val result = reduceAll(state, OrderListIntent.FilterSheetTapped)
        val applied = reduceAll(result.state, OrderListIntent.SheetApplyTapped)

        // Then
        val sheet = requireNotNull(result.state.filterSheet)
        assertNull(result.state.categoryPicker)
        assertEquals("Card", sheet.selectedPaymentMethod)
        assertEquals(setOf("零食"), sheet.selectedCategories)
        assertEquals(OrderListDatePeriod.THIS_MONTH, sheet.datePeriod)
        assertEquals(false, sheet.hasUnappliedChanges)
        assertEquals(true, sheet.hasActiveFilters)
        assertEquals(listOf("書籍", "美妝", "零食"), sheet.categoryGroups.single().visibleCategories)
        assertEquals(setOf("零食"), applied.state.selectedCategories)
        assertEquals(emptyList(), applied.outputs)
    }

    // spectra-scenario: order-category-filter / A selected archived category expands its group
    /** 驗證已選其他分組的類別時，開啟面板與選擇器都展開兩組；收合一組不影響另一組 */
    @Test
    fun openingSheets_已選其他分組的類別_兩組都展開() = withReducer {
        // Given
        val state = reduceAll(twoGroupState(), OrderListIntent.CategoryOrdersRequested("書籍")).state
        val ongoing = OrderListCategoryGroupKind.ONGOING

        // When
        val sheet = reduceAll(state, OrderListIntent.FilterSheetTapped).state
        val picker = reduceAll(state, OrderListIntent.CategoryPickerTapped).state
        val collapsedSheet = reduceAll(sheet, OrderListIntent.SheetCategoryGroupToggled(ongoing)).state
        val collapsedPicker = reduceAll(picker, OrderListIntent.PickerCategoryGroupToggled(ongoing)).state

        // Then
        for (groups in listOf(sheet.filterSheet?.categoryGroups, picker.categoryPicker?.categoryGroups)) {
            assertEquals(listOf(true, true), groups?.map { it.isExpanded })
        }
        for (groups in listOf(
            collapsedSheet.filterSheet?.categoryGroups,
            collapsedPicker.categoryPicker?.categoryGroups,
        )) {
            assertEquals(listOf(false, true), groups?.map { it.isExpanded })
        }
    }

    /** 驗證資料載入前就開啟面板或選擇器時，類別到達後依預設規則展開；之後的收合不受更新影響 */
    @Test
    fun receivingData_載入前開啟面板_類別到達後展開預設的分組() = withReducer {
        // Given
        val data = requireNotNull(twoGroupState().inputs.data)
        val waiting = OrderListState(inputs = OrderListInputs(moment = makeListMoment()))
        val ongoing = OrderListCategoryGroupKind.ONGOING
        val sheet = reduceAll(waiting, OrderListIntent.FilterSheetTapped).state
        val picker = reduceAll(waiting, OrderListIntent.CategoryPickerTapped).state

        // When
        val loadedSheet = sheet.receivingData(data).state
        val loadedPicker = picker.receivingData(data).state
        val collapsedSheet = reduceAll(loadedSheet, OrderListIntent.SheetCategoryGroupToggled(ongoing)).state
        val collapsedPicker = reduceAll(loadedPicker, OrderListIntent.PickerCategoryGroupToggled(ongoing)).state

        // Then
        for (groups in listOf(loadedSheet.filterSheet?.categoryGroups, loadedPicker.categoryPicker?.categoryGroups)) {
            assertEquals(listOf(true, false), groups?.map { it.isExpanded })
        }
        for (groups in listOf(
            collapsedSheet
                .receivingData(data)
                .state.filterSheet
                ?.categoryGroups,
            collapsedPicker
                .receivingData(data)
                .state.categoryPicker
                ?.categoryGroups,
        )) {
            assertEquals(listOf(false, false), groups?.map { it.isExpanded })
        }
    }

    /** 驗證面板的修改在套用前不影響清單，套用後才改變、通知並關閉，搜尋文字與狀態保留 */
    @Test
    fun sheetApplyTapped_暫存修改_套用後才改變清單() = withReducer {
        // Given
        val filtered = reduceAll(
            loadedListState(orders),
            OrderListIntent.SearchTextChanged("a"),
            OrderListIntent.StatusFilterSelected(OrderStatus.CONFIRMED),
        ).state
        val draft = reduceAll(
            filtered,
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.SheetDatePeriodSelected(OrderListDatePeriod.THIS_MONTH),
            OrderListIntent.SheetCategoryToggled("美妝"),
            OrderListIntent.SheetPaymentMethodSelected("Card"),
        )

        // When
        val applied = reduceAll(draft.state, OrderListIntent.SheetApplyTapped)

        // Then
        assertEquals(filtered.listedIds(), draft.state.listedIds())
        assertEquals(emptyList(), draft.outputs)
        assertEquals(true, draft.state.filterSheet?.hasUnappliedChanges)
        assertNull(applied.state.filterSheet)
        assertEquals(listOf("A"), applied.state.listedIds())
        assertEquals(setOf("美妝"), applied.state.selectedCategories)
        assertEquals(OrderListDatePeriod.THIS_MONTH, applied.state.datePeriod)
        assertEquals("Card", applied.state.selectedPaymentMethod)
        assertEquals("a", applied.state.searchText)
        assertEquals(OrderStatus.CONFIRMED, applied.state.statusFilter)
        assertEquals(listOf(OrderListOutput.FiltersChanged), applied.outputs)
    }

    /** 驗證沒有修改時套用只關閉面板，不通知 */
    @Test
    fun sheetApplyTapped_沒有修改_只關閉() = withReducer {
        // Given
        val state = loadedListState(orders)

        // When
        val result = reduceAll(state, OrderListIntent.FilterSheetTapped, OrderListIntent.SheetApplyTapped)

        // Then
        assertEquals(state, result.state)
        assertEquals(emptyList(), result.outputs)
    }

    /** 驗證有修改時取消先詢問；繼續編輯保留暫存，確認捨棄才關閉且清單不變 */
    @Test
    fun sheetCancelTapped_有修改_詢問後才捨棄() = withReducer {
        // Given
        val state = loadedListState(orders)
        val asked = reduceAll(
            state,
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.SheetCategoryToggled("美妝"),
            OrderListIntent.SheetCancelTapped,
        ).state

        // When
        val kept = reduceAll(asked, OrderListIntent.SheetDiscardCancelled).state
        val discarded = reduceAll(asked, OrderListIntent.SheetDiscardConfirmed)
        val dismissed = reduceAll(asked, OrderListIntent.SheetDismissed).state

        // Then
        assertEquals(true, asked.filterSheet?.isDiscardConfirmationShown)
        assertEquals(false, kept.filterSheet?.isDiscardConfirmationShown)
        assertEquals(setOf("美妝"), kept.filterSheet?.selectedCategories)
        assertEquals(state, discarded.state)
        assertEquals(emptyList(), discarded.outputs)
        assertEquals(state, dismissed)
    }

    /** 驗證沒有修改，或改回原本的值時，取消直接關閉 */
    @Test
    fun sheetCancelTapped_沒有修改_直接關閉() = withReducer {
        // Given
        val state = loadedListState(orders)

        // When
        val untouched = reduceAll(state, OrderListIntent.FilterSheetTapped, OrderListIntent.SheetCancelTapped)
        val reverted = reduceAll(
            state,
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.SheetCategoryToggled("美妝"),
            OrderListIntent.SheetCategoryToggled("美妝"),
            OrderListIntent.SheetCancelTapped,
        )

        // Then
        assertNull(untouched.state.filterSheet)
        assertNull(reverted.state.filterSheet)
    }

    /** 驗證面板的清除按鈕與全部類別只改暫存內容 */
    @Test
    fun sheetClearTapped_暫存有值_只清暫存() = withReducer {
        // Given
        val state = reduceAll(
            loadedListState(orders),
            OrderListIntent.PaymentMethodSelected("Card"),
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.SheetCategoryToggled("美妝"),
        ).state

        // When
        val allCategories = reduceAll(state, OrderListIntent.SheetAllCategoriesTapped).state
        val cleared = reduceAll(state, OrderListIntent.SheetClearTapped).state
        val applied = reduceAll(cleared, OrderListIntent.SheetApplyTapped).state
        val fresh = reduceAll(loadedListState(orders), OrderListIntent.FilterSheetTapped).state
        val draftedThenCleared = reduceAll(
            fresh,
            OrderListIntent.SheetDatePeriodSelected(OrderListDatePeriod.THIS_MONTH),
            OrderListIntent.SheetCategoryToggled("美妝"),
            OrderListIntent.SheetPaymentMethodSelected("Card"),
            OrderListIntent.SheetClearTapped,
        ).state

        // Then
        assertEquals(false, fresh.filterSheet?.hasActiveFilters)
        assertEquals(false, draftedThenCleared.filterSheet?.hasUnappliedChanges)
        assertEquals(emptySet(), allCategories.filterSheet?.selectedCategories)
        assertEquals("Card", allCategories.filterSheet?.selectedPaymentMethod)
        assertEquals(false, cleared.filterSheet?.hasActiveFilters)
        assertEquals(true, cleared.filterSheet?.hasUnappliedChanges)
        assertEquals("Card", cleared.selectedPaymentMethod)
        assertEquals(listOf("A", "C"), cleared.listedIds())
        assertNull(applied.selectedPaymentMethod)
        assertEquals(listOf("A", "B", "C"), applied.listedIds())
    }

    // spectra-scenario: order-filter-sheet / The clear button empties the search
    // spectra-scenario: sheet-dismissal-safeguard / Presentation state does not make the sheet dirty
    /** 驗證收合與展開分組只影響該組，搜尋中點分組標題不記錄 */
    @Test
    fun sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作() = withReducer {
        // Given
        val state = reduceAll(loadedListState(orders), OrderListIntent.FilterSheetTapped).state
        val kind = OrderListCategoryGroupKind.CLOSED

        // When
        val collapsed = reduceAll(state, OrderListIntent.SheetCategoryGroupToggled(kind)).state
        val searching = reduceAll(
            collapsed,
            OrderListIntent.SheetSearchChanged("美"),
            OrderListIntent.SheetCategoryGroupToggled(kind),
        ).state
        val afterSearch = reduceAll(searching, OrderListIntent.SheetSearchChanged("")).state
        val toggledWithBlankSearch = reduceAll(
            collapsed,
            OrderListIntent.SheetSearchChanged(" "),
            OrderListIntent.SheetCategoryGroupToggled(kind),
        ).state
        val expanded = reduceAll(afterSearch, OrderListIntent.SheetCategoryGroupToggled(kind)).state
        val reopened = reduceAll(
            collapsed,
            OrderListIntent.SheetDismissed,
            OrderListIntent.FilterSheetTapped,
        ).state

        // Then
        assertEquals(
            true,
            expanded.filterSheet
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(
            true,
            toggledWithBlankSearch.filterSheet
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(
            true,
            reopened.filterSheet
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(
            false,
            collapsed.filterSheet
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(
            listOf("美妝"),
            searching.filterSheet
                ?.categoryGroups
                ?.single()
                ?.visibleCategories,
        )
        assertEquals(
            false,
            afterSearch.filterSheet
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(false, searching.filterSheet?.hasUnappliedChanges)
    }

    /** 驗證面板開著時資料更新，收合的分組與輸入到一半的搜尋文字都保留 */
    @Test
    fun receivingData_收合並搜尋中_保留收合與搜尋文字() = withReducer {
        // Given
        val state = twoGroupState()
        val searching = reduceAll(
            state,
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.SheetCategoryGroupToggled(OrderListCategoryGroupKind.ONGOING),
            OrderListIntent.SheetSearchChanged("書"),
        ).state
        val data = makeOrderListData(
            orders + makeListOrder("D", categories = listOf("文具"), campaignNames = listOf("春季團")),
            listOf(makeCampaign("春季團")),
            OrderListCatalog(categories = listOf("保健")),
            makeListMoment(),
            state.inputs.data,
            listCollator,
        )

        // When
        val updated = searching.receivingData(data).state
        val searchCleared = reduceAll(updated, OrderListIntent.SheetSearchChanged("")).state

        // Then
        assertEquals("書", updated.filterSheet?.searchText)
        assertEquals(listOf(false, false), searchCleared.filterSheet?.categoryGroups?.map { it.isExpanded })
    }

    // spectra-scenario: order-filter-sheet / Searching preserves hidden selections
    /** 驗證選取的類別被搜尋藏起來時仍保持選取，清除搜尋之後選取相同 */
    @Test
    fun sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變() = withReducer {
        // Given
        val state = reduceAll(
            loadedListState(orders),
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.SheetCategoryToggled("美妝"),
            OrderListIntent.SheetCategoryToggled("書籍"),
        ).state

        // When
        val searching = reduceAll(state, OrderListIntent.SheetSearchChanged("食")).state
        val cleared = reduceAll(searching, OrderListIntent.SheetSearchChanged("")).state

        // Then
        assertEquals(
            listOf("零食"),
            searching.filterSheet
                ?.categoryGroups
                ?.single()
                ?.visibleCategories,
        )
        assertEquals(setOf("美妝", "書籍"), searching.filterSheet?.selectedCategories)
        assertEquals(setOf("美妝", "書籍"), cleared.filterSheet?.selectedCategories)
    }

    /** 驗證面板沒有開啟時，面板的意圖沒有作用 */
    @Test
    fun sheetIntents_面板沒有開啟_沒有作用() = withReducer {
        // Given
        val state = loadedListState(orders)

        // When
        val result = reduceAll(
            state,
            OrderListIntent.SheetCategoryToggled("美妝"),
            OrderListIntent.SheetClearTapped,
            OrderListIntent.SheetApplyTapped,
            OrderListIntent.SheetCancelTapped,
            OrderListIntent.PickerCategoryToggled("美妝"),
            OrderListIntent.PickerDoneTapped,
            OrderListIntent.PickerCancelTapped,
        )

        // Then
        assertEquals(state, result.state)
        assertEquals(emptyList(), result.outputs)
    }

    /** 驗證面板開著時清單條件改變，暫存內容不動，和清單不同時視為有修改 */
    @Test
    fun filtering_面板開著時清單改變_暫存不動並重新比較() = withReducer {
        // Given
        val state = reduceAll(loadedListState(orders), OrderListIntent.FilterSheetTapped).state

        // When
        val result = reduceAll(state, OrderListIntent.DatePeriodSelected(OrderListDatePeriod.THIS_MONTH)).state
        val picker = reduceAll(
            loadedListState(orders),
            OrderListIntent.CategoryPickerTapped,
            OrderListIntent.CategoryOrdersRequested("書籍"),
        ).state

        // Then
        assertEquals(OrderListDatePeriod.ALL, result.filterSheet?.datePeriod)
        assertEquals(true, result.filterSheet?.hasUnappliedChanges)
        assertEquals(emptySet(), picker.categoryPicker?.selectedCategories)
        assertEquals(true, picker.categoryPicker?.hasUnappliedChanges)
    }

    /** 驗證面板或選擇器開著時帳本、開團與主檔改變，分組跟著更新，暫存內容保留 */
    @Test
    fun receivingData_面板開著_分組更新暫存保留() = withReducer {
        // Given
        val state = loadedListState(orders)
        val sheetDraft = reduceAll(
            state,
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.SheetCategoryToggled("美妝"),
        ).state
        val pickerDraft = reduceAll(
            state,
            OrderListIntent.CategoryPickerTapped,
            OrderListIntent.PickerCategoryToggled("美妝"),
        ).state
        val data = makeOrderListData(
            orders + makeListOrder("D", categories = listOf("文具"), campaignNames = listOf("春季團")),
            listOf(makeCampaign("春季團")),
            OrderListCatalog(categories = listOf("保健")),
            makeListMoment(),
            state.inputs.data,
            listCollator,
        )

        // When
        val sheet = requireNotNull(sheetDraft.receivingData(data).state.filterSheet)
        val picker = requireNotNull(pickerDraft.receivingData(data).state.categoryPicker)

        // Then
        assertEquals(setOf("美妝"), sheet.selectedCategories)
        assertEquals(setOf("美妝"), picker.selectedCategories)
        for (groups in listOf(sheet.categoryGroups, picker.categoryGroups)) {
            assertEquals(
                listOf(OrderListCategoryGroupKind.ONGOING, OrderListCategoryGroupKind.CLOSED),
                groups.map { it.kind },
            )
            assertEquals(listOf(1, 4), groups.map { it.displayedCount })
            assertEquals(listOf("保健", "書籍", "美妝", "零食"), groups.last().visibleCategories)
        }
    }

    // spectra-scenario: order-category-filter / A selection whose categories disappear is kept until cleared
    /** 驗證勾選的類別從資料消失後仍保留勾選而列不出訂單，清除篩選後列出剩下的訂單 */
    @Test
    fun receivingData_已選類別消失_保留勾選直到清除() = withReducer {
        // Given
        val state = reduceAll(loadedListState(orders), OrderListIntent.CategoryOrdersRequested("零食")).state
        val data = makeOrderListData(
            orders.take(2),
            emptyList(),
            OrderListCatalog(),
            makeListMoment(),
            state.inputs.data,
            listCollator,
        )

        // When
        val updated = state.receivingData(data).state
        val cleared = reduceAll(updated, OrderListIntent.FiltersCleared).state

        // Then
        assertEquals(setOf("零食"), updated.selectedCategories)
        assertEquals(listOf("書籍", "美妝"), updated.options.availableCategories)
        assertEquals(emptyList(), updated.listedIds())
        assertEquals(listOf("A", "B"), cleared.listedIds())
    }

    // spectra-scenario: order-category-filter / Toggling cells does not change the committed set before done
    // spectra-scenario: order-category-filter / Tapping the all row and done clears the filter
    /** 驗證類別選擇器複製目前的類別，完成後套用並通知 */
    @Test
    fun pickerDoneTapped_暫存修改_套用完整集合() = withReducer {
        // Given
        val state = reduceAll(loadedListState(orders), OrderListIntent.CategoryOrdersRequested("零食")).state

        // When
        val draft = reduceAll(
            state,
            OrderListIntent.CategoryPickerTapped,
            OrderListIntent.PickerCategoryToggled("美妝"),
        ).state
        val done = reduceAll(draft, OrderListIntent.PickerDoneTapped)
        val emptied = reduceAll(
            draft,
            OrderListIntent.PickerAllCategoriesTapped,
            OrderListIntent.PickerDoneTapped,
        ).state

        // Then
        assertEquals(setOf("零食"), draft.selectedCategories)
        assertEquals(true, draft.categoryPicker?.hasUnappliedChanges)
        assertNull(done.state.categoryPicker)
        assertEquals(setOf("零食", "美妝"), done.state.selectedCategories)
        assertEquals(listOf("A", "C"), done.state.listedIds())
        assertEquals(listOf(OrderListOutput.FiltersChanged), done.outputs)
        assertEquals(emptySet(), emptied.selectedCategories)
        assertEquals(listOf("A", "B", "C"), emptied.listedIds())
    }

    /** 驗證類別沒有改變時按完成只關閉，不通知 */
    @Test
    fun pickerDoneTapped_沒有修改_只關閉() = withReducer {
        // Given
        val state = loadedListState(orders)

        // When
        val result = reduceAll(state, OrderListIntent.CategoryPickerTapped, OrderListIntent.PickerDoneTapped)

        // Then
        assertEquals(state, result.state)
        assertEquals(emptyList(), result.outputs)
    }

    // spectra-scenario: sheet-dismissal-safeguard / Category picker with a changed pending set resists swipe-to-dismiss
    // spectra-scenario: order-category-filter / Toggling cells does not change the committed set before done
    // spectra-scenario: order-category-filter / Cancelling with pending changes asks before discarding
    /** 驗證類別選擇器有修改時取消先詢問，確認捨棄才關閉 */
    @Test
    fun pickerCancelTapped_有修改_詢問後才捨棄() = withReducer {
        // Given
        val state = loadedListState(orders)
        val asked = reduceAll(
            state,
            OrderListIntent.CategoryPickerTapped,
            OrderListIntent.PickerCategoryToggled("美妝"),
            OrderListIntent.PickerCancelTapped,
        ).state

        // When
        val kept = reduceAll(asked, OrderListIntent.PickerDiscardCancelled).state
        val discarded = reduceAll(asked, OrderListIntent.PickerDiscardConfirmed).state
        val untouched = reduceAll(state, OrderListIntent.CategoryPickerTapped, OrderListIntent.PickerCancelTapped)
        val reverted = reduceAll(
            state,
            OrderListIntent.CategoryPickerTapped,
            OrderListIntent.PickerCategoryToggled("美妝"),
            OrderListIntent.PickerCategoryToggled("美妝"),
            OrderListIntent.PickerCategoryGroupToggled(OrderListCategoryGroupKind.CLOSED),
            OrderListIntent.PickerSearchChanged("書"),
            OrderListIntent.PickerCancelTapped,
        )

        // Then
        assertEquals(true, asked.categoryPicker?.isDiscardConfirmationShown)
        assertEquals(false, kept.categoryPicker?.isDiscardConfirmationShown)
        assertEquals(setOf("美妝"), kept.categoryPicker?.selectedCategories)
        assertEquals(state, discarded)
        assertNull(untouched.state.categoryPicker)
        assertNull(reverted.state.categoryPicker)
    }

    // spectra-scenario: order-category-filter / Picker sheet seeds the pending set and marks selected cells
    // spectra-scenario: order-category-filter / Search in the picker narrows cells and keeps selections
    /** 驗證類別選擇器的搜尋與全部類別只改暫存內容，關閉時丟掉 */
    @Test
    fun pickerSearchChanged_搜尋與全部_只改暫存() = withReducer {
        // Given
        val state = reduceAll(loadedListState(orders), OrderListIntent.CategoryOrdersRequested("零食")).state

        // When
        val searched = reduceAll(
            state,
            OrderListIntent.CategoryPickerTapped,
            OrderListIntent.PickerSearchChanged("美"),
        ).state
        val all = reduceAll(searched, OrderListIntent.PickerAllCategoriesTapped).state
        val dismissed = reduceAll(all, OrderListIntent.PickerDismissed).state

        // Then
        assertEquals(
            listOf("美妝"),
            searched.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.visibleCategories,
        )
        assertEquals(
            1,
            searched.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.selectedCount,
        )
        assertEquals(false, searched.categoryPicker?.hasUnappliedChanges)
        assertEquals(emptySet(), all.categoryPicker?.selectedCategories)
        assertEquals(state, dismissed)
    }

    // spectra-scenario: order-category-filter / Toggling a header collapses and expands a group
    // spectra-scenario: order-category-filter / Header taps during a search do not change the stored expansion
    /** 驗證類別選擇器的分組收合與展開，搜尋中一律展開而且點分組標題不記錄 */
    @Test
    fun pickerCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作() = withReducer {
        // Given
        val state = reduceAll(loadedListState(orders), OrderListIntent.CategoryPickerTapped).state
        val kind = OrderListCategoryGroupKind.CLOSED

        // When
        val collapsed = reduceAll(state, OrderListIntent.PickerCategoryGroupToggled(kind)).state
        val searching = reduceAll(
            collapsed,
            OrderListIntent.PickerSearchChanged("美"),
            OrderListIntent.PickerCategoryGroupToggled(kind),
        ).state
        val afterSearch = reduceAll(searching, OrderListIntent.PickerSearchChanged("")).state
        val toggledWithBlankSearch = reduceAll(
            collapsed,
            OrderListIntent.PickerSearchChanged(" "),
            OrderListIntent.PickerCategoryGroupToggled(kind),
        ).state
        val expanded = reduceAll(afterSearch, OrderListIntent.PickerCategoryGroupToggled(kind)).state

        // Then
        assertEquals(
            false,
            collapsed.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(
            listOf("美妝"),
            searching.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.visibleCategories,
        )
        assertEquals(
            false,
            afterSearch.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(
            true,
            expanded.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
        assertEquals(
            true,
            toggledWithBlankSearch.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
    }

    // spectra-scenario: condition-readability / Existing invalid and boundary inputs remain unchanged
    // spectra-scenario: condition-readability / Existing invalid and boundary inputs remain unchanged / Boundary outputs
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table
    // spectra-scenario: condition-readability / Targeted rules agree with the truth table / Targeted rule truth table
    // spectra-scenario: order-category-filter / A selection whose categories disappear is kept until cleared
    // spectra-scenario: condition-readability / Active filter state is named
    /** 驗證日期、類別與付款方式任一項不是全部時視為有篩選，搜尋與狀態不算 */
    @Test
    fun hasActiveFilters_各個條件_只看日期類別與付款方式() {
        // Given
        val state = OrderListState()

        // When
        val results = listOf(
            state,
            state.copy(searchText = "a", statusFilter = OrderStatus.CONFIRMED),
            state.copy(datePeriod = OrderListDatePeriod.THIS_WEEK),
            state.copy(selectedCategories = setOf("美妝")),
            state.copy(selectedPaymentMethod = "Card"),
        ).map { it.hasActiveFilters }

        // Then
        assertEquals(listOf(false, false, true, true, true), results)
    }

    // spectra-scenario: condition-readability / Active filter state is named
    /** 驗證面板暫存的日期、類別與付款方式任一項不是全部時視為有篩選，搜尋文字與狀態不算 */
    @Test
    fun hasActiveFilters_篩選面板暫存各個條件_只看日期類別與付款方式() = withReducer {
        // Given
        val opened = reduceAll(
            loadedListState(orders),
            OrderListIntent.SearchTextChanged("a"),
            OrderListIntent.StatusFilterSelected(OrderStatus.CONFIRMED),
            OrderListIntent.FilterSheetTapped,
        ).state

        // When
        val results = listOf(
            opened,
            reduceAll(opened, OrderListIntent.SheetSearchChanged("美")).state,
            reduceAll(opened, OrderListIntent.SheetDatePeriodSelected(OrderListDatePeriod.THIS_WEEK)).state,
            reduceAll(opened, OrderListIntent.SheetCategoryToggled("美妝")).state,
            reduceAll(opened, OrderListIntent.SheetPaymentMethodSelected("Card")).state,
        ).map { it.filterSheet?.hasActiveFilters }

        // Then
        assertEquals(listOf<Boolean?>(false, false, true, true, true), results)
    }

    // spectra-scenario: order-category-filter / Expansion resets on the next presentation
    /** 驗證開啟類別選擇器時關閉篩選面板，搜尋、暫存與展開不沿用清單或上一次的內容 */
    @Test
    fun categoryPickerTapped_上次留有暫存_再次開啟重新建立() = withReducer {
        // Given
        val previous = reduceAll(
            loadedListState(orders),
            OrderListIntent.SearchTextChanged("a"),
            OrderListIntent.FilterSheetTapped,
            OrderListIntent.CategoryPickerTapped,
        ).state
        val dismissed = reduceAll(
            previous,
            OrderListIntent.PickerCategoryToggled("美妝"),
            OrderListIntent.PickerCategoryGroupToggled(OrderListCategoryGroupKind.CLOSED),
            OrderListIntent.PickerSearchChanged("書"),
            OrderListIntent.PickerDismissed,
        ).state

        // When
        val result = reduceAll(dismissed, OrderListIntent.CategoryPickerTapped).state

        // Then
        assertNull(previous.filterSheet)
        assertEquals("", previous.categoryPicker?.searchText)
        assertEquals("", result.categoryPicker?.searchText)
        assertEquals(emptySet(), result.categoryPicker?.selectedCategories)
        assertEquals(
            true,
            result.categoryPicker
                ?.categoryGroups
                ?.single()
                ?.isExpanded,
        )
    }
}
