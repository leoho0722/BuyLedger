package com.leoho.buyledger.ui.customers

import android.icu.text.Collator
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.assertCenteredAtMaxWidth
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.app.showCustomers
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.navigation.AppCoordinator
import com.leoho.buyledger.ui.navigation.AppTab
import com.leoho.buyledger.ui.orders.orderSearchLabel
import com.leoho.buyledger.ui.orders.waitForOrderCount
import io.github.leoho0722.leokit.tokens.lkDarkColorScheme
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import java.time.ZoneId
import java.util.concurrent.atomic.AtomicInteger
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試客戶名單顯示帳本的內容、切到客戶的訂單，以及旋轉與切換深色 */
class CustomersFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App；[launchWithCustomers] 不使用種子，只使用它的安裝 */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "CustomersFlowTest")

    /** 比較名稱的次數；消費相同的客戶以名稱排序，每次讀取都會重新比較 */
    private val comparisonCount = AtomicInteger()

    /** [launchWithCustomers] 開始的行程 */
    private lateinit var process: TestProcess

    /** [launchWithCustomers] 開啟的畫面 */
    private var screen: ScreenDriver? = null

    /** 關閉 [launchWithCustomers] 開啟的畫面，其他由 [app] 處理 */
    @AfterTest
    fun tearDown() {
        screen?.close()
    }

    /** 驗證前三名各顯示一張卡片，全部客戶的清單也列出他們 */
    @Test
    fun launch_帳本有四位客戶_顯示前三名與全部客戶() {
        // When
        val screen = launchWithCustomers("Amy", "Bob", "Cat", "Dan")

        // Then
        assertTrue(screen.isShown("#1"), "沒有第一名的卡片：${screen.texts}")
        screen.scrollListTo("#3")
        val customerCount = R.plurals.customers_list_label_customer_count
        screen.scrollListTo(screen.activity.resources.getQuantityString(customerCount, 4, "4"))
        assertFalse(screen.isShown("#4"), "卡片超過三張")
        screen.scrollListTo("Dan")
    }

    // spectra-scenario: android-app / One order in English
    /** 驗證 App 使用英文而且客戶只有一筆訂單時，客戶與訂單的數量都是單數 */
    @Test
    fun orderCount_英文而且只有一筆訂單_顯示單數() {
        // Given
        val screen = launchWithCustomers("Amy")

        // When
        screen.setAppLanguage("en")

        // Then
        screen.waitForText("· 1 order")
        assertFalse(screen.isShown("· 1 orders"), "筆數是複數：${screen.texts}")
        screen.scrollListTo("1 customer")
    }

    // spectra-scenario: customer-summary / Empty state when there are no orders
    /** 驗證沒有訂單時說明還沒有客戶 */
    @Test
    fun launch_沒有訂單_顯示空狀態() {
        // When
        val screen = launchWithSeed(SeedProfile.EMPTY)

        // Then
        screen.waitForText(R.string.customers_list_label_no_customers)
        assertTrue(screen.isShown(screen.string(R.string.customers_list_message_create_order_see)))
    }

    /** 驗證標題列的返回鍵回到更多分頁的入口 */
    @Test
    fun backButton_顯示客戶名單_回到更多的入口() {
        // Given
        val screen = launchWithSeed(SeedProfile.EMPTY)

        // When
        screen.clickDescription(screen.string(R.string.action_back))

        // Then
        screen.waitForText(R.string.settings_more_label_exchange_rates)
        assertFalse(screen.isDescribed(screen.string(R.string.action_back)))
    }

    // spectra-scenario: android-app / Opening the orders of a customer before the orders tab was opened
    /** 驗證還沒開過訂單分頁時點選客戶，訂單分頁只顯示該客戶的訂單，原本的日期篩選不再套用 */
    @Test
    fun click_點選客戶_切到訂單並只看該客戶() {
        // Given
        val screen = launchWithSeed(SeedProfile.CUSTOMER_RANKING)
        val coordinator = screen.coordinator
        screen.onMain {
            checkNotNull(coordinator.rootStores)
                .orderList
                .send(OrderListIntent.DatePeriodSelected(OrderListDatePeriod.LAST_MONTH))
        }

        // When
        screen.scrollListTo(LAST_CUSTOMER)
        screen.click(LAST_CUSTOMER)

        // Then
        val orders = waitForCustomerOrders(screen, coordinator)
        assertEquals(LAST_CUSTOMER, orders.searchText)
        assertEquals(OrderListDatePeriod.ALL, orders.datePeriod)
        assertEquals(listOf(LAST_CUSTOMER), orders.rows.map { it.customerName })
    }

    /** 驗證系統字級放大到兩倍時，仍可以捲動到最後一位客戶，點選後切到這位客戶的訂單 */
    @Test
    fun click_字級兩倍_仍可捲動並點選客戶() {
        // Given
        val screen = launchWithSeed(SeedProfile.CUSTOMER_RANKING)
        screen.setFontScale(2f)

        // When
        screen.scrollListTo(LAST_CUSTOMER)
        screen.click(LAST_CUSTOMER)

        // Then
        val orders = waitForCustomerOrders(screen, screen.coordinator)
        assertEquals(listOf(LAST_CUSTOMER), orders.rows.map { it.customerName })
    }

    // spectra-scenario: navigation-path-integrity / Cross-feature navigation keeps the source tool
    /** 驗證點選客戶之後，更多分頁仍是客戶名單，再回到訂單分頁時，搜尋的客戶與列出的訂單都不變 */
    @Test
    fun selectTab_點選客戶後往返更多與訂單_客戶名單與搜尋都保留() {
        // Given
        val screen = launchWithSeed(SeedProfile.FULL_ORDERS)
        // 卡片與全部客戶的清單都有這位客戶，點選哪一個都相同
        composeRule.onAllNodes(hasText(REPEAT_CUSTOMER) and hasClickAction()).onFirst().performClick()
        screen.waitForOrderCount(2)

        // When
        screen.openTab(AppTab.MORE)
        // 只有客戶名單顯示名次，更多的入口與訂單清單都沒有
        screen.waitForText("#1")
        val showsCustomer = screen.isShown(REPEAT_CUSTOMER)
        val canGoBack = screen.isDescribed(screen.string(R.string.action_back))
        screen.openTab(AppTab.ORDERS)

        // Then
        assertTrue(showsCustomer, "客戶名單沒有剛才點選的客戶")
        assertTrue(canGoBack, "客戶名單沒有返回鍵")
        screen.waitForOrderCount(2)
        assertEquals(REPEAT_CUSTOMER, screen.fieldText(screen.orderSearchLabel))
        screen.scrollListToTag(BLTestTags.order(SeedFixtures.Orders.FULL_LATEST))
        screen.scrollListToTag(BLTestTags.order(SeedFixtures.Orders.FULL_SAME_CUSTOMER))
    }

    /** 驗證視窗比內容的最大寬度還寬時，卡片與全部客戶的每一列都限制寬度，而且在畫面中間 */
    @Test
    fun rotate_橫向比內容寬_限制寬度並置中() {
        // Given
        val screen = launchWithSeed(SeedProfile.CUSTOMER_RANKING)

        // When
        screen.rotate()
        screen.waitForText("#1")
        val cardBounds = customerBounds("#1")
        screen.scrollListTo(LAST_CUSTOMER)
        val rowBounds = customerBounds(LAST_CUSTOMER)

        // Then
        screen.assertCenteredAtMaxWidth(cardBounds)
        screen.assertCenteredAtMaxWidth(rowBounds)
    }

    // spectra-scenario: android-app / Rotating the customer list
    /** 驗證旋轉後沿用同一個 Store，沒有重新讀取 */
    @Test
    fun rotate_顯示客戶名單_沿用同一個Store而且不重新讀取() {
        // Given
        val screen = launchWithCustomers("Amy", "Bob")
        val comparisons = comparisonCount.get()

        // When
        screen.rotate()
        screen.waitForText("Amy")

        // Then
        assertTrue(comparisons > 0, "沒有以名稱排序，測試看不出有沒有重新讀取")
        assertEquals(comparisons, comparisonCount.get())
    }

    // spectra-scenario: leokit-adoption / Switching the system to dark appearance
    /** 驗證系統切換成深色後，背景使用 LeoKit 的深色 token */
    @Test
    fun switchToDark_顯示客戶名單_使用LeoKit的深色() {
        // Given
        val screen = launchWithCustomers("Amy", "Bob")

        // When
        screen.switchToDark()
        screen.waitForText("Amy")

        // Then
        assertEquals(lkDarkColorScheme().bgCanvas, screen.backgroundColor())
    }

    // spectra-scenario: android-app / The user changes the time zone while the customer list is open
    /** 驗證 App 在前景與背景時更改時區，訂單日期都改用新的時區 */
    @Test
    fun timeZone_顯示客戶名單時更改_日期改用新的時區() {
        // Given
        val screen = launchWithCustomers("Amy", "Bob")
        val locale = screen.locale
        val orderTime = TestProcess.DEFAULT_NOW.toEpochMilliseconds()
        // 比台北晚 18 小時，同一筆訂單是前一天
        val honolulu = ZoneId.of("Pacific/Honolulu")
        val taipeiDate = formatDate(orderTime, DateStyle.MONTH_DAY, TestProcess.TIME_ZONE, locale)
        val honoluluDate = formatDate(orderTime, DateStyle.MONTH_DAY, honolulu, locale)
        screen.waitForText(taipeiDate)

        // When
        process.timeZone.value = honolulu
        screen.waitForText(honoluluDate)
        val showsOldDate = screen.isShown(taipeiDate)
        screen.moveToBackground()
        process.timeZone.value = TestProcess.TIME_ZONE
        screen.returnToForeground()

        // Then
        assertFalse(showsOldDate, "還有日期使用原本的時區")
        screen.waitForText(taipeiDate)
        assertFalse(screen.isShown(honoluluDate), "回到前景後仍使用原本的時區")
    }

    /**
     * 建立每位客戶各一筆訂單的帳本，再開啟 App 的客戶名單
     *
     * @param names 客戶名稱，每位的消費相同
     * @return 已經顯示第一位客戶的畫面
     */
    private fun launchWithCustomers(vararg names: String): ScreenDriver {
        val collator = Collator.getInstance()
        process = app.installation.start(
            overrides = {
                withFakePlatform().copy(
                    nameCollator = NameCollator { lhs, rhs ->
                        comparisonCount.incrementAndGet()
                        collator.compare(lhs, rhs)
                    },
                )
            },
        )
        process.openLedger()
        runBlocking { names.forEachIndexed { index, name -> process.addOrder(id = "order-$index", name) } }
        val launched = composeRule.launchMainActivity().also { screen = it }
        launched.showCustomers()
        launched.waitForText(names.first())
        return launched
    }

    /**
     * 以種子資料開啟 App 的客戶名單
     *
     * @param profile 種子的組合
     * @return 顯示著客戶名單的畫面，可能還在讀取
     */
    private fun launchWithSeed(profile: SeedProfile): ScreenDriver {
        val launched = app.launch(profile)
        launched.showCustomers()
        // 種子有客戶時，等到清單可以捲動
        if (profile != SeedProfile.EMPTY) launched.waitForText("#1")
        return launched
    }

    /**
     * 等到切換到訂單分頁，而且畫面上的清單已經換成篩選後的一筆訂單
     *
     * @param screen 剛點選客戶的畫面
     * @param coordinator 畫面使用的導覽
     * @return 訂單清單的狀態
     */
    private fun waitForCustomerOrders(screen: ScreenDriver, coordinator: AppCoordinator): OrderListState {
        screen.waitUntil {
            coordinator.selectedTab == AppTab.ORDERS &&
                coordinator.rootStores
                    ?.orderList
                    ?.state
                    ?.value
                    ?.rows
                    .orEmpty()
                    .size == 1
        }
        // 狀態正確時畫面仍可能停在別處，所以也要等到標題列顯示筆數
        screen.waitForOrderCount(1)
        return screen.onMain { checkNotNull(coordinator.rootStores).orderList.state.value }
    }

    /**
     * 一位客戶的卡片或列的範圍，整個都可以點擊
     *
     * @param text 卡片或列裡的文字，畫面上只有一個
     * @return 在視窗裡的範圍 (像素)
     */
    private fun customerBounds(text: String): Rect =
        composeRule.onNode(hasText(text) and hasClickAction()).fetchSemanticsNode().boundsInWindow

    /** 測試共用的客戶 */
    private companion object {

        /** `CUSTOMER_RANKING` 消費最少的客戶，只有一筆訂單，而且只出現在全部客戶的清單 */
        const val LAST_CUSTOMER = "Iris 楊"

        /** `FULL_ORDERS` 消費最多的客戶，有兩筆訂單 */
        const val REPEAT_CUSTOMER = "林書宇"
    }
}
