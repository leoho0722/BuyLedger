package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.customers.CustomersOutput
import com.leoho.buyledger.shared.presentation.settings.SettingsOutput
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

    /** 驗證離開設定之後才送達的目的地不開啟，使用者不會被帶到別的畫面 */
    @Test
    fun handle_設定要求目的地_只在設定還開著時轉交() {
        // Given
        val output = SettingsOutput.Navigate(Destination.AllOrders)

        // When
        coordinator.handle(output)
        val beforeOpening = destinations.toList()
        coordinator.showSettings()
        coordinator.handle(output)

        // Then
        assertEquals(emptyList(), beforeOpening)
        assertEquals(listOf<Destination>(Destination.AllOrders), destinations)
    }
}
