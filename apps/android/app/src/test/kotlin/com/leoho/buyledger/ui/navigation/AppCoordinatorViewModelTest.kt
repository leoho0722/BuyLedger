@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.ui.navigation

import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.customers.CustomersOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionOutput
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import kotlin.test.AfterTest
import kotlin.test.BeforeTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試 Activity 結束時，根畫面的 Store 比每一層畫面都晚關閉 */
class AppCoordinatorViewModelTest {

    /** 主執行緒的工作，由測試決定什麼時候執行 */
    private val mainDispatcher = StandardTestDispatcher()

    /** Activity 的 ViewModel 保存處，結束時依建立的順序清除 */
    private val viewModelStore = ViewModelStore()

    /** 代替四個根畫面的 Store */
    private val rootStores = MockRootStores()

    /** 代替 App 層級的 Store，帳本已經可以使用 */
    private val session = MockStore<AppSessionState, AppSessionIntent, AppSessionOutput>(
        initialState = MockAppSession().state.value,
        trigger = AppSessionIntent.UnlockRequested,
    )

    /** 代替客戶名單的 Store */
    private val customers = MockStore<Unit, Unit, CustomersOutput>(initialState = Unit, trigger = Unit)

    /** 代替訂單表單的 Store */
    private val orderForm = MockStore<Unit, Unit, OrderEditOutput>(initialState = Unit, trigger = Unit)

    /** 以測試的派送器代替主執行緒 */
    @BeforeTest
    fun setUp() {
        Dispatchers.setMain(mainDispatcher)
    }

    /** 還原主執行緒的派送器 */
    @AfterTest
    fun tearDown() {
        Dispatchers.resetMain()
    }

    // spectra-scenario: android-app / Leaving a screen with an output that was not taken
    /** 驗證 Activity 結束時，較晚清除的畫面還沒取走的輸出仍送達根畫面，之後根畫面才關閉 */
    @Test
    fun onCleared_畫面較晚清除而且有沒取走的輸出_送達根畫面之後才關閉() = runTest(mainDispatcher) {
        // Given
        val coordinator = openApp()
        put("customers") { StoreViewModel(customers.store) { coordinator.more.handle(it) } }
        val destination = Destination.OrdersOfCustomer("王小明")
        customers.emit(CustomersOutput.Navigate(destination))

        // When
        viewModelStore.clear()
        val closedInSameTurn = rootStores.closedStates
        val receivedInSameTurn = rootStores.orderListRequests
        runCurrent()

        // Then
        assertEquals(List(closedInSameTurn.size) { false }, closedInSameTurn)
        assertEquals(
            listOf<OrderListIntent>(OrderListIntent.CustomerOrdersRequested(destination.customerName)),
            receivedInSameTurn,
        )
        assertEquals(List(closedInSameTurn.size) { true }, rootStores.closedStates)
        assertNull(coordinator.rootStores)
    }

    // spectra-scenario: android-app / Closing the app while a form is open
    /** 驗證開著訂單表單時 Activity 結束，表單的 Store 關閉後處理輸出一次，之後四個根畫面的 Store 才關閉 */
    @Test
    fun onCleared_開著訂單表單而且有沒取走的輸出_處理之後才關閉根畫面() = runTest(mainDispatcher) {
        // Given
        val coordinator = openApp()
        coordinator.navigate(Destination.OrderForm(OrderEditSeed.New(campaignName = null)))
        val entries = coordinator.navigation.selectedBackStack.entries
        val formEntryId = entries.last().id
        val storesAtOutput = mutableListOf<Pair<Boolean, List<Boolean>>>()
        put("orderForm") {
            StoreViewModel(orderForm.store) {
                storesAtOutput += orderForm.isClosed to rootStores.closedStates
                coordinator.orders.handleEdit(formEntryId, it)
            }
        }
        orderForm.emit(OrderEditOutput.CloseRequested)

        // When
        viewModelStore.clear()
        runCurrent()

        // Then
        val rootStoreCount = rootStores.createdCount
        assertEquals(listOf(true to List(rootStoreCount) { false }), storesAtOutput)
        assertEquals(entries.dropLast(1), coordinator.navigation.selectedBackStack.entries)
        assertEquals(List(rootStoreCount) { true }, rootStores.closedStates)
        assertNull(coordinator.rootStores)
    }

    /**
     * 建立 Activity 的導覽；和 App 相同，比每一層畫面早建立，所以先清除
     *
     * @receiver 使用 [mainDispatcher] 的測試
     * @return 已經建立根畫面 Store 的導覽
     */
    private fun TestScope.openApp(): AppCoordinator {
        val coordinator = put("app") {
            AppCoordinatorViewModel(session.store, rootStores.factories, SavedStateHandle())
        }.coordinator
        runCurrent()
        return coordinator
    }

    /**
     * 在 [viewModelStore] 建立一個 ViewModel
     *
     * @param VM ViewModel 的型別
     * @param key 保存的名稱
     * @param create 建立 ViewModel
     * @return 新的 ViewModel
     */
    private inline fun <reified VM : ViewModel> put(key: String, crossinline create: () -> VM): VM {
        val factory = viewModelFactory { initializer { create() } }
        return ViewModelProvider.create(viewModelStore, factory)[key, VM::class]
    }
}
