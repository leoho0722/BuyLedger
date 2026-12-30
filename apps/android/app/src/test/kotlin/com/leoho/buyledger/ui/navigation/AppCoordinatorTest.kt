@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.snapshots.Snapshot
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListOutput
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import com.leoho.buyledger.ui.overlay.PresentationTracker
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds

/** 測試 App 的導覽、四個根畫面的 Store 與寫入失敗的通知 */
class AppCoordinatorTest {

    /** 代替 App 層級的 Store */
    private val session = FakeAppSession()

    /** 代替四個根畫面的 Store */
    private val rootStores = FakeRootStores()

    // spectra-scenario: android-app / Switching tabs
    // spectra-scenario: navigation-path-integrity / Deep link does not stack a second copy
    // spectra-scenario: navigation-path-integrity / Back path reflects the true hierarchy
    // spectra-scenario: navigation-path-integrity / Cross-feature navigation keeps the source tool
    // spectra-scenario: navigation-path-integrity / Customer navigation uses the existing search result
    // spectra-scenario: navigation-path-integrity / Filtering retains or clears the current order deterministically
    // spectra-scenario: navigation-path-integrity / Date context refresh clears an order excluded by a date filter
    // spectra-scenario: navigation-path-integrity / Deletion invalidates the destination without replacement
    // spectra-scenario: android-app / A case of the navigation table
    /** 驗證每一條導覽規則的結果都和兩個平台共用的案例表相同，沒有多開、重建或漏關畫面 */
    @Test
    fun navigate_案例表的每一個案例_結果相同() {
        // Given
        val table = NavigationCaseTable.read()

        // Then
        assertEquals(1, table.formatVersion)
        assertEquals("navigation-cases", table.subject)
        assertEquals((1..NAVIGATION_RULE_COUNT).toSet(), table.cases.map { it.row }.toSet(), "有導覽規則沒有案例")

        for (case in table.cases.filter { ANDROID in it.platforms }) {
            runTest {
                // When
                val runner = NavigationCaseRunner(case.input.start, scope = this)
                val outcome = runner.run(case.input.events)

                // Then
                val label = "案例 ${case.row}：${case.name}"
                assertEquals(case.expectedOutcome(), outcome, label)
                case.expected.tabVisibility?.let { changes ->
                    assertEquals(changes.map(::parseTabVisibility), runner.visibilityChanges, label)
                }
            }
        }
    }

    // spectra-scenario: android-app / No migration entry on Android
    /** 驗證 Android 沒有資料搬移的畫面，要求開啟時不切換分頁也不開啟畫面 */
    @Test
    fun navigate_資料搬移的狀態_不做事() = runTest {
        // Given
        val coordinator = makeCoordinator()
        val snapshot = coordinator.navigation.snapshot()

        // When
        coordinator.navigate(Destination.MigrationStatus)

        // Then
        assertEquals(snapshot, coordinator.navigation.snapshot())
    }

    // spectra-scenario: android-app / Process restoration
    /** 驗證還原的分頁與詳情在帳本開啟之前就保留，開啟之後仍是同一層 */
    @Test
    fun init_有保存的返回堆疊_帳本開啟之後沿用() = runTest {
        // Given
        session.phase = LaunchPhase.Preparing(isUpdatingData = false)
        val start = NavigationStart(tab = "campaigns", stacks = mapOf("campaigns" to listOf("campaignDetail:C1")))
        val coordinator = makeCoordinator(restored = start.toSnapshot())

        // When
        session.phase = LaunchPhase.DataAvailable
        settle(Duration.ZERO)

        // Then
        assertEquals(AppTab.CAMPAIGNS, coordinator.selectedTab)
        assertEquals(start.toSnapshot(), coordinator.navigation.snapshot())
        assertNotNull(coordinator.rootStores)
    }

    /** 驗證帳本可以使用之後才建立四個根畫面的 Store，而且只建立一次 */
    @Test
    fun rootStores_帳本可以使用之後_各建立一次() = runTest {
        // Given
        session.phase = LaunchPhase.Preparing(isUpdatingData = false)
        val coordinator = makeCoordinator()
        val whilePreparing = rootStores.createdCount

        // When
        session.phase = LaunchPhase.DataAvailable
        settle(Duration.ZERO)
        repeat(2) {
            session.isLocked = !session.isLocked
            settle(Duration.ZERO)
        }

        // Then
        assertEquals(0, whilePreparing)
        assertEquals(ROOT_STORE_COUNT, rootStores.createdCount)
        assertEquals(List(ROOT_STORE_COUNT) { false }, rootStores.closedStates)
        assertNotNull(coordinator.rootStores)
    }

    // spectra-scenario: shared-presentation-store / An order changes while another tab is on screen
    // spectra-scenario: interface-consistency / First launch uses the default tab
    /** 驗證根畫面的 Store 剛建立時，只有目前的分頁算在畫面上 */
    @Test
    fun rootStores_剛建立_只有目前的分頁算在畫面上() = runTest {
        // When
        val coordinator = makeCoordinator()

        // Then
        assertEquals(AppTab.DASHBOARD, coordinator.selectedTab)
        assertEquals(
            listOf(AppTab.ORDERS, AppTab.CAMPAIGNS, AppTab.INSIGHTS).map { TabVisibility(it, isVisible = false) },
            rootStores.visibilityChanges,
        )
    }

    // spectra-scenario: shared-presentation-store / The tab returns after a change
    /** 驗證依序看過每個分頁時，先告知離開的分頁再告知顯示的分頁，重選目前的分頁不再告知 */
    @Test
    fun select_依序看過每個分頁_各告知一次離開與顯示() = runTest {
        // Given
        val coordinator = makeCoordinator()
        rootStores.visibilityChanges.clear()

        // When
        listOf(AppTab.ORDERS, AppTab.ORDERS, AppTab.CAMPAIGNS, AppTab.INSIGHTS, AppTab.MORE, AppTab.DASHBOARD)
            .forEach(coordinator::select)

        // Then
        val expected = listOf(
            TabVisibility(AppTab.DASHBOARD, isVisible = false),
            TabVisibility(AppTab.ORDERS, isVisible = true),
            TabVisibility(AppTab.ORDERS, isVisible = false),
            TabVisibility(AppTab.CAMPAIGNS, isVisible = true),
            TabVisibility(AppTab.CAMPAIGNS, isVisible = false),
            TabVisibility(AppTab.INSIGHTS, isVisible = true),
            TabVisibility(AppTab.INSIGHTS, isVisible = false),
            TabVisibility(AppTab.DASHBOARD, isVisible = true),
        )
        assertEquals(expected, rootStores.visibilityChanges)
    }

    /** 驗證帳本不能再使用時，每個分頁回到第一個畫面，四個根畫面的 Store 都關閉 */
    @Test
    fun rootStores_帳本不能再使用_返回堆疊清空而且全部關閉() = runTest {
        // Given
        val coordinator = makeCoordinator()
        coordinator.more.open(AppScreenKey.Customers)
        coordinator.navigate(Destination.CampaignDetail("C1"))
        coordinator.navigate(Destination.OrderDetail("A"))

        // When
        session.phase = LaunchPhase.RelaunchRequired
        settle(Duration.ZERO)

        // Then
        val shownKeys = coordinator.navigation.backStacks.values
            .flatMap { stack -> stack.entries.map { it.key } }
        assertEquals(AppTab.entries.map { it.root }, shownKeys)
        assertNull(coordinator.rootStores)
        assertEquals(List(ROOT_STORE_COUNT) { true }, rootStores.closedStates)
    }

    /** 驗證關閉時處理根畫面還沒取走的輸出，再次關閉時不重複 */
    @Test
    fun close_根畫面有沒取走的輸出_處理一次() = runTest {
        // Given
        val coordinator = makeCoordinator()
        rootStores.orderList.emit(OrderListOutput.Navigate(Destination.CampaignDetail("C1")))

        // When
        repeat(2) { coordinator.close() }

        // Then
        assertEquals(AppTab.CAMPAIGNS, coordinator.selectedTab)
        assertEquals(List(ROOT_STORE_COUNT) { true }, rootStores.closedStates)
    }

    // spectra-scenario: android-app / One write fails after the screen was left
    /** 驗證寫入失敗一秒後顯示一次，使用者看過之後不再顯示 */
    @Test
    fun presentLateFailures_一次失敗_顯示一次而且看過後不再顯示() = runTest {
        // Given
        val coordinator = makeCoordinator()

        // When
        session.addLateFailure()
        settle(999.milliseconds)
        val beforeDelay = coordinator.shownLateFailureCount
        settle(1.milliseconds)
        val afterDelay = coordinator.shownLateFailureCount
        coordinator.dismissLateFailureNotice()
        settle(5.seconds)

        // Then
        assertNull(beforeDelay)
        assertEquals(1L, afterDelay)
        assertNull(coordinator.shownLateFailureCount)
        assertEquals(listOf<AppSessionIntent>(AppSessionIntent.LateFailureNoticeDismissed(1)), session.received)
    }

    // spectra-scenario: android-app / Two writes fail while a sheet is open
    /** 驗證 sheet 開著時不顯示，關閉後兩次失敗合併成一則 */
    @Test
    fun presentLateFailures_sheet開著時兩次失敗_關閉後合併成一則() = runTest {
        // Given
        val coordinator = makeCoordinator()
        coordinator.select(AppTab.MORE)
        coordinator.navigation.selectedBackStack.push(AppScreenKey.AiSummary(requestId = 1))
        repeat(2) { session.addLateFailure() }
        settle(5.seconds)
        val whileSheetIsOpen = coordinator.shownLateFailureCount

        // When
        coordinator.navigation.selectedBackStack.pop()
        settle(1.seconds)

        // Then
        assertNull(whileSheetIsOpen)
        assertEquals(2L, coordinator.shownLateFailureCount)
    }

    /** 驗證表單開在其他分頁時也不顯示，關閉後才顯示 */
    @Test
    fun presentLateFailures_其他分頁開著表單_關閉後才顯示() = runTest {
        // Given
        val coordinator = makeCoordinator()
        coordinator.navigate(Destination.CampaignForm(campaignId = null))
        coordinator.select(AppTab.DASHBOARD)
        session.addLateFailure()
        settle(5.seconds)
        val whileFormIsOpen = coordinator.shownLateFailureCount

        // When
        coordinator.navigation.backStacks
            .getValue(AppTab.CAMPAIGNS.name)
            .pop()
        settle(1.seconds)

        // Then
        assertNull(whileFormIsOpen)
        assertEquals(1L, coordinator.shownLateFailureCount)
    }

    // spectra-scenario: android-app / A write fails while a confirmation is open
    /** 驗證畫面自己的對話框或 sheet 開著時不顯示，全部關閉後才顯示 */
    @Test
    fun presentLateFailures_畫面登記了對話框_全部關閉後才顯示() = runTest {
        // Given
        val coordinator = makeCoordinator()
        repeat(2) { coordinator.presentations.begin() }
        session.addLateFailure()
        coordinator.presentations.end()
        settle(5.seconds)
        val whileOneIsOpen = coordinator.shownLateFailureCount

        // When
        coordinator.presentations.end()
        settle(1.seconds)

        // Then
        assertNull(whileOneIsOpen)
        assertEquals(1L, coordinator.shownLateFailureCount)
    }

    // spectra-scenario: android-app / Another write fails while the notice is shown
    /** 驗證通知顯示期間又發生的失敗，在使用者看過之後另外告知一次 */
    @Test
    fun dismissLateFailureNotice_顯示期間又失敗_再告知一次() = runTest {
        // Given
        val coordinator = makeCoordinator()
        session.addLateFailure()
        settle(1.seconds)
        session.addLateFailure()
        settle(5.seconds)
        val whileShown = coordinator.shownLateFailureCount

        // When
        coordinator.dismissLateFailureNotice()
        val rightAfterDismissal = coordinator.shownLateFailureCount
        settle(1.seconds)

        // Then
        assertEquals(1L, whileShown)
        assertNull(rightAfterDismissal)
        assertEquals(2L, coordinator.shownLateFailureCount)
        assertEquals(listOf<AppSessionIntent>(AppSessionIntent.LateFailureNoticeDismissed(1)), session.received)
    }

    // spectra-scenario: android-app / A write fails while the app is locked
    /** 驗證鎖定期間不顯示，解鎖後才顯示一次 */
    @Test
    fun presentLateFailures_鎖定期間失敗_解鎖後才顯示() = runTest {
        // Given
        session.isLocked = true
        val coordinator = makeCoordinator()
        session.addLateFailure()
        settle(5.seconds)
        val whileLocked = coordinator.shownLateFailureCount

        // When
        session.isLocked = false
        settle(1.seconds)
        val afterUnlock = coordinator.shownLateFailureCount
        coordinator.dismissLateFailureNotice()
        settle(5.seconds)

        // Then
        assertNull(whileLocked)
        assertEquals(1L, afterUnlock)
        assertNull(coordinator.shownLateFailureCount)
    }

    /** 驗證客戶名單要求的訂單由清單搜尋，切換到訂單分頁 */
    @Test
    fun navigate_客戶的訂單_清單收到一次要求() = runTest {
        // Given
        val coordinator = makeCoordinator()

        // When
        coordinator.navigate(Destination.OrdersOfCustomer("王小明"))

        // Then
        assertEquals(AppTab.ORDERS, coordinator.selectedTab)
        assertEquals(
            listOf<OrderListIntent>(OrderListIntent.CustomerOrdersRequested("王小明")),
            rootStores.orderListRequests,
        )
    }

    /**
     * 建立受測的導覽，並處理一開始的啟動階段
     *
     * @param restored 之前保存的返回堆疊
     * @return 正在追蹤啟動階段與通知的導覽
     */
    private fun TestScope.makeCoordinator(restored: TabNavigationSnapshot<AppScreenKey>? = null): AppCoordinator {
        val coordinator = AppCoordinator(
            sessionState = session.state,
            sendToSession = session::send,
            rootStoreFactories = rootStores.factories,
            restored = restored,
            scope = backgroundScope,
            presentations = PresentationTracker(),
        )
        runCurrent()
        return coordinator
    }

    /**
     * 經過一段時間；App 由 Compose 通知狀態改變，單元測試要自己通知
     *
     * @param duration 經過的時間
     */
    private fun TestScope.settle(duration: Duration) {
        Snapshot.sendApplyNotifications()
        runCurrent()
        advanceTimeBy(duration)
        runCurrent()
        Snapshot.sendApplyNotifications()
        runCurrent()
    }

    /** 測試共用的設定 */
    private companion object {

        /** 案例表裡這個平台的名稱 */
        const val ANDROID = "android"

        /** 導覽規則的數量 */
        const val NAVIGATION_RULE_COUNT = 39

        /** 根畫面的數量，不含沒有 Store 的更多分頁 */
        const val ROOT_STORE_COUNT = 4
    }
}
