package com.leoho.buyledger.ui.navigation

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.withFakePlatform
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import org.junit.Rule

/** 以測試畫面檢查畫面收到的兩種通知：使用者要求關閉，以及畫面出現 */
class ScreenEventTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("ScreenEventTest")

    /** 有兩個分頁的測試畫面 */
    private val host = TestNavigationHost(
        installation.start(overrides = { withFakePlatform() }).storeRuntime,
        roots = mapOf(FIRST_TAB to TestScreenKey(ROOT_NAME), SECOND_TAB to TestScreenKey("第二個分頁")),
    )

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        host.close()
        installation.delete()
    }

    // spectra-scenario: android-app / A form that does not handle the request
    /** 驗證表單沒有接關閉要求時，系統的返回操作不會移除它 */
    @Test
    fun goBack_表單沒有接關閉要求_不關閉() {
        // Given
        val screen = launchWith(TestScreenKey("表單", ScreenPresentation.Form))

        // When
        screen.goBack()

        // Then
        assertTrue(screen.staysHidden(ROOT_NAME), "返回之後回到首頁")
        assertStaysOpen(screen, "表單")
    }

    /** 驗證表單接了關閉要求時只收到通知，沒有自動移除 */
    @Test
    fun goBack_表單先詢問_只通知表單() {
        assertGoingBackOnlyReports(ScreenPresentation.Form)
    }

    /** 驗證一般畫面接了關閉要求時只收到通知，沒有自動移除 */
    @Test
    fun goBack_一般畫面先詢問_只通知畫面() {
        assertGoingBackOnlyReports(ScreenPresentation.Screen)
    }

    /** 驗證表單收到關閉要求後可以關閉自己 */
    @Test
    fun goBack_表單直接關閉_回到下層() {
        // Given
        val screen = launchWith(TestScreenKey("表單", ScreenPresentation.Form, dismissal = TestDismissal.CLOSING))

        // When
        screen.goBack()
        screen.waitForText(ROOT_NAME)
        screen.waitUntilGone("表單")

        // Then
        assertEquals(listOf("表單"), screen.onMain { host.dismissRequests.toList() })
        assertEquals(1, screen.onMain { host.navigation.selectedBackStack.entries.size })
    }

    /** 驗證 sheet 接了關閉要求時，下滑收起後通知一次 */
    @Test
    fun swipeDownSheet_sheet直接關閉_通知一次並關閉() {
        // Given
        val screen = launchWith(TestScreenKey("篩選", SHEET, dismissal = TestDismissal.CLOSING))

        // When
        screen.swipeDownSheet()
        screen.waitUntilGone("篩選")

        // Then
        assertEquals(listOf("篩選"), screen.onMain { host.dismissRequests.toList() })
        assertEquals(1, screen.onMain { host.navigation.selectedBackStack.entries.size })
    }

    /** 驗證 sheet 沒有接關閉要求時，下滑移除這一層 */
    @Test
    fun swipeDownSheet_sheet沒有接關閉要求_移除這一層() {
        // Given
        val screen = launchWith(TestScreenKey("篩選", SHEET))

        // When
        screen.swipeDownSheet()
        screen.waitUntilGone("篩選")

        // Then
        assertEquals(1, screen.onMain { host.navigation.selectedBackStack.entries.size })
    }

    /** 驗證對話框接了關閉要求時只收到通知，沒有自動移除 */
    @Test
    fun goBack_對話框先詢問_只通知對話框() {
        assertGoingBackOnlyReports(ScreenPresentation.Dialog)
    }

    /** 驗證畫面第一次顯示與從上層返回時各通知一次 */
    @Test
    fun appearances_開啟上層再返回_下層再通知一次() {
        // Given
        val screen = launchWith(TestScreenKey("明細"))

        // When
        screen.onMain { host.navigation.selectedBackStack.pop() }
        screen.waitForText(ROOT_NAME)
        screen.waitUntilGone("明細")

        // Then
        assertEquals(listOf(ROOT_NAME, "明細", ROOT_NAME), screen.onMain { host.appearances.toList() })
    }

    /** 驗證 sheet 蓋在上面時下層沒有離開，關閉後不再通知 */
    @Test
    fun appearances_關閉sheet_下層不再通知() {
        // Given
        val screen = launchWith(TestScreenKey("篩選", SHEET))

        // When
        screen.goBack()
        screen.waitUntilGone("篩選")

        // Then
        assertEquals(listOf(ROOT_NAME, "篩選"), screen.onMain { host.appearances.toList() })
    }

    /** 驗證切換分頁再回來時再通知一次 */
    @Test
    fun appearances_切換分頁再回來_再通知一次() {
        // Given
        val screen = launchWith()

        // When
        screen.onMain { host.navigation.selectTab(SECOND_TAB) }
        screen.waitUntilGone(ROOT_NAME)
        screen.onMain { host.navigation.selectTab(FIRST_TAB) }
        screen.waitUntilGone("第二個分頁")

        // Then
        assertEquals(listOf(ROOT_NAME, "第二個分頁", ROOT_NAME), screen.onMain { host.appearances.toList() })
    }

    /** 驗證隱藏內容再顯示時再通知一次，和 iOS 解鎖之後相同 */
    @Test
    fun appearances_內容隱藏後再顯示_再通知一次() {
        // Given
        val screen = launchWith()

        // When
        screen.onMain { host.isContentVisible = false }
        screen.waitUntilGone(ROOT_NAME)
        screen.onMain { host.isContentVisible = true }
        screen.waitForText(ROOT_NAME)

        // Then
        assertEquals(listOf(ROOT_NAME, ROOT_NAME), screen.onMain { host.appearances.toList() })
    }

    /** 驗證旋轉重建畫面時不通知，之後離開再回來仍會通知 */
    @Test
    fun appearances_旋轉_不通知() {
        // Given
        val screen = launchWith()

        // When
        screen.rotate()
        screen.waitForText(ROOT_NAME)
        val afterRotation = screen.onMain { host.appearances.toList() }
        host.push(screen, TestScreenKey("明細"))
        screen.onMain { host.navigation.selectedBackStack.pop() }
        screen.waitUntilGone("明細")

        // Then
        assertEquals(listOf(ROOT_NAME), afterRotation)
        assertEquals(listOf(ROOT_NAME, "明細", ROOT_NAME), screen.onMain { host.appearances.toList() })
    }

    /**
     * 確認返回操作只通知最上層，它仍開著
     *
     * @param presentation 最上層的顯示方式
     */
    private fun assertGoingBackOnlyReports(presentation: ScreenPresentation) {
        // Given
        val screen = launchWith(TestScreenKey("編輯", presentation, dismissal = TestDismissal.CONFIRMING))

        // When
        screen.goBack()
        screen.waitUntil { host.dismissRequests.isNotEmpty() }
        composeRule.waitForIdle()

        // Then
        assertEquals(listOf("編輯"), screen.onMain { host.dismissRequests.toList() })
        assertStaysOpen(screen, "編輯")
    }

    /**
     * 確認最上層仍開著，Store 也沒有關閉
     *
     * @param screen 開著的畫面
     * @param name 最上層的名稱
     */
    private fun assertStaysOpen(screen: ScreenDriver, name: String) {
        assertTrue(screen.isShown(name), "$name 已經關閉：${screen.texts}")
        assertEquals(2, screen.onMain { host.navigation.selectedBackStack.entries.size })
        val closedCounts = screen.onMain { host.screens.map { it.closedCount } }
        assertEquals(listOf(0, 0), closedCounts)
    }

    /**
     * 開啟 App，再依序開啟每一個畫面，每次都等到顯示
     *
     * @param keys 首頁之上由下而上的畫面
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launchWith(vararg keys: TestScreenKey): ScreenDriver {
        val screen = host.launch(composeRule).also { openedScreen = it }
        host.push(screen, *keys)
        composeRule.waitForIdle()
        return screen
    }

    /** 測試共用的設定 */
    private companion object {

        /** 第一個分頁的識別碼 */
        const val FIRST_TAB = "first"

        /** 第二個分頁的識別碼 */
        const val SECOND_TAB = "second"

        /** 第一個畫面的名稱 */
        const val ROOT_NAME = "首頁"

        /** 顯示成 sheet，標題使用和按鈕不同的文字 */
        val SHEET = ScreenPresentation.Sheet(R.string.settings_more_label_customers)
    }
}
