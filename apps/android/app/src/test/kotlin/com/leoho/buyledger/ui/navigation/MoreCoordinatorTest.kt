package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.customers.CustomersOutput
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試更多分頁裡案例表以外的規則 */
class MoreCoordinatorTest {

    /** 更多分頁的返回堆疊 */
    private val backStack = TabBackStack<AppScreenKey>(root = AppScreenKey.More, restored = null)

    /** 要求過的目的地 */
    private val destinations = mutableListOf<Destination>()

    /** 受測的導覽 */
    private val coordinator = MoreCoordinator(backStack = backStack, navigate = destinations::add)

    /** 驗證客戶名單的目的地交給 App 層級的導覽 */
    @Test
    fun handle_客戶名單要求目的地_轉交出去() {
        // Given
        val destination = Destination.OrdersOfCustomer("王小明")

        // When
        coordinator.handle(CustomersOutput.Navigate(destination))

        // Then
        assertEquals(listOf<Destination>(destination), destinations)
    }
}
