package com.leoho.buyledger.ui.navigation

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.withFakePlatform
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotSame
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.seconds

/** 以測試畫面檢查返回堆疊的每一層怎麼持有與關閉 Store */
class StoreLifecycleTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("StoreLifecycleTest")

    /** 提供帳本的行程 */
    private val process: TestProcess = installation.start(overrides = { withFakePlatform() })

    /** Store 的執行環境，計算關閉的次數 */
    private val runtime = CloseCountingRuntime()

    /** 有兩個分頁的測試畫面 */
    private val host = TestNavigationHost(
        runtime.storeRuntime,
        roots = mapOf(FIRST_TAB to TestScreenKey("首頁"), SECOND_TAB to TestScreenKey("第二個分頁")),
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

    // spectra-scenario: android-app / Leaving a screen
    /** 驗證離開畫面時只關閉那一層的 Store */
    @Test
    fun pop_開著第二層_關閉它的Store一次() {
        // Given
        val screen = launchWith(TestScreenKey("明細"))

        // When
        screen.onMain { host.navigation.selectedBackStack.pop() }
        screen.waitUntil { host.screens[1].closedCount > 0 }
        composeRule.waitForIdle()

        // Then
        assertEquals(listOf(0, 1), closedCounts(screen))
        assertTrue(screen.isShown("首頁"))
    }

    // spectra-scenario: android-app / Leaving a screen with an output that was not taken
    /** 驗證被蓋住的畫面還沒取走的輸出，在離開並關閉 Store 之後處理一次 */
    @Test
    fun pop_還有沒取走的輸出_關閉Store之後處理一次() {
        // Given
        val screen = launchWith(TestScreenKey("明細"), TestScreenKey("更上層"))
        screen.onMain { host.screens[1].store.send(TestScreenIntent.OutputRequested("saved")) }
        composeRule.waitForIdle()
        val handledBeforeLeaving = screen.onMain { host.handledOutputs.toList() }

        // When
        screen.onMain { repeat(2) { host.navigation.selectedBackStack.pop() } }
        screen.waitUntil { host.screens[1].closedCount > 0 }
        composeRule.waitForIdle()

        // Then
        assertEquals(emptyList(), handledBeforeLeaving, "被蓋住的畫面不會取走輸出")
        val handled = screen.onMain { host.handledOutputs.toList() }
        assertEquals(listOf(HandledOutput("saved", isStoreClosed = true)), handled)
        assertEquals(listOf(0, 1, 1), closedCounts(screen))
    }

    // spectra-scenario: android-app / A write that finishes after the screen was left
    /** 驗證離開畫面後寫入仍會完成，內容寫進帳本，沒有要告知的失敗 */
    @Test
    fun pop_寫入還沒完成_內容仍寫進帳本() {
        // Given
        process.openLedger()
        val screen = launchWith(TestScreenKey("編輯"))
        val gate = CompletableDeferred<Unit>()
        screen.onMain {
            host.screens[1].store.send(
                TestScreenIntent.WriteRequested {
                    gate.await()
                    process.addOrder(id = "order-1", customerName = "王小明")
                    true
                },
            )
        }

        // When
        screen.onMain { host.navigation.selectedBackStack.pop() }
        screen.waitUntil { host.screens[1].closedCount > 0 }
        val isWrittenBeforeRelease = runBlocking { process.hasOrder("order-1") }
        gate.complete(Unit)
        runBlocking { withTimeout(10.seconds) { runtime.storeRuntime.waitForCommits() } }

        // Then
        assertFalse(isWrittenBeforeRelease, "離開畫面時寫入已經完成，沒有測到離開後的寫入")
        assertTrue(runBlocking { process.hasOrder("order-1") }, "離開畫面後沒有寫入")
        assertEquals(0L, runtime.storeRuntime.lateFailureCount.value)
        assertEquals(listOf(0, 1), closedCounts(screen))
    }

    // spectra-scenario: android-app / Two entries of the same screen type
    /** 驗證同一種畫面的兩層各有自己的 Store，只有上層收到意圖 */
    @Test
    fun push_同一種畫面兩次_各有自己的Store() {
        // Given
        val screen = launchWith(TestScreenKey("訂單一"), TestScreenKey("訂單二"))

        // When
        screen.click("訂單二")
        val tapCounts = screen.onMain { host.screens.map { it.store.state.value.tapCount } }

        // Then
        assertEquals(listOf(0, 0, 1), tapCounts)
        assertNotSame(host.screens[1].store, host.screens[2].store)
    }

    // spectra-scenario: android-app / An output sent while the app is in the background
    /** 驗證在背景送出的輸出，回到前景之後由開著的畫面處理一次 */
    @Test
    fun moveToBackground_期間送出輸出_回到前景後處理一次() {
        // Given
        val screen = launchWith()
        screen.moveToBackground()

        // When
        screen.onMain { host.screens[0].store.send(TestScreenIntent.OutputRequested("background")) }
        composeRule.waitForIdle()
        val handledInBackground = screen.onMain { host.handledOutputs.toList() }
        screen.returnToForeground()
        screen.waitUntil { host.handledOutputs.isNotEmpty() }
        composeRule.waitForIdle()

        // Then
        assertEquals(emptyList(), handledInBackground)
        assertEquals(
            listOf(HandledOutput("background", isStoreClosed = false)),
            screen.onMain { host.handledOutputs.toList() },
        )
    }

    // spectra-scenario: android-app / Switching tabs
    /** 驗證切換分頁再回來，返回堆疊與每一層的 Store 都沒有改變 */
    @Test
    fun selectTab_切換後再回來_保留返回堆疊與Store() {
        // Given
        val screen = launchWith(TestScreenKey("明細"))

        // When
        screen.onMain { host.navigation.selectTab(SECOND_TAB) }
        screen.waitForText("第二個分頁")
        screen.waitUntilGone("明細")
        screen.onMain { host.navigation.selectTab(FIRST_TAB) }
        screen.waitForText("明細")

        // Then
        assertEquals(2, screen.onMain { host.navigation.selectedBackStack.entries.size })
        // 每個畫面只建立過一次，代表沿用原本的 Store
        assertEquals(listOf("首頁", "明細", "第二個分頁"), createdNames(screen))
        assertEquals(listOf(0, 0, 0), closedCounts(screen))
    }

    // spectra-scenario: android-app / Rotating while a sheet is open
    /** 驗證旋轉後 sheet 仍開著，每一層都沿用原本的 Store */
    @Test
    fun rotate_開著sheet_沿用每一層的Store() {
        // Given
        val screen = launchWith(TestScreenKey("篩選", SHEET))

        // When
        screen.rotate()
        screen.waitForText("篩選")
        screen.click("篩選")

        // Then
        assertEquals(listOf("首頁", "篩選"), createdNames(screen))
        assertEquals(
            1,
            screen.onMain {
                host.screens[1]
                    .store.state.value.tapCount
            },
        )
        assertEquals(listOf(0, 0), closedCounts(screen))
    }

    /** 驗證以系統的返回操作關閉 sheet 時移除這一層，並關閉它的 Store 一次 */
    @Test
    fun goBack_開著sheet_移除這一層並關閉Store() {
        assertClosesTopEntryByGoingBack(TestScreenKey("篩選", SHEET))
    }

    /** 驗證對話框也有自己的 Store，以系統的返回操作關閉 */
    @Test
    fun goBack_開著對話框_移除這一層並關閉Store() {
        assertClosesTopEntryByGoingBack(TestScreenKey("確認", ScreenPresentation.Dialog))
    }

    // spectra-scenario: android-app / Closing a sheet with the back gesture
    /** 驗證 sheet 還有沒取走的輸出時以返回操作關閉，輸出處理一次，Store 關閉一次 */
    @Test
    fun pressBack_sheet還有沒取走的輸出_處理一次並關閉Store一次() {
        // Given
        val screen = launchWith(TestScreenKey("篩選", SHEET))

        // When
        val handledBeforeClosing = screen.onMain {
            // 同一個主執行緒區塊，返回時畫面還沒有機會取走輸出
            host.screens[1].store.send(TestScreenIntent.OutputRequested("applied"))
            host.pressBack("篩選")
            host.handledOutputs.toList()
        }
        screen.waitUntil { host.screens[1].closedCount > 0 }
        composeRule.waitForIdle()

        // Then
        assertEquals(emptyList(), handledBeforeClosing)
        assertEquals(listOf("applied"), screen.onMain { host.handledOutputs.map { it.value } })
        assertEquals(listOf(0, 1), closedCounts(screen))
        assertEquals(1, screen.onMain { host.navigation.selectedBackStack.entries.size })
    }

    // spectra-scenario: android-app / A screen that is closing asks to close again
    /** 驗證 sheet 關閉的動畫期間再按一次返回，下層的畫面仍在 */
    @Test
    fun pressBack_連續返回兩次關閉sheet_中間那一層仍在() {
        assertKeepsMiddleEntryAfterPressingBackTwice(TestScreenKey("篩選", SHEET))
    }

    /** 驗證對話框消失之前再按一次返回，下層的畫面仍在 */
    @Test
    fun pressBack_連續返回兩次關閉對話框_中間那一層仍在() {
        assertKeepsMiddleEntryAfterPressingBackTwice(TestScreenKey("確認", ScreenPresentation.Dialog))
    }

    /** 驗證由程式關閉 sheet 之後，動畫期間按返回也不會移除下層的畫面 */
    @Test
    fun pressBack_程式已經關閉sheet_中間那一層仍在() {
        // Given
        val screen = launchWith(TestScreenKey("明細"), TestScreenKey("篩選", SHEET))

        // When
        screen.onMain {
            host.navigation.selectedBackStack.pop()
            host.pressBack("篩選")
        }
        screen.waitUntilGone("篩選")
        screen.waitUntil { host.screens[2].closedCount > 0 }

        // Then
        assertEquals(2, screen.onMain { host.navigation.selectedBackStack.entries.size })
        assertEquals(listOf(0, 0, 1), closedCounts(screen))
        assertTrue(screen.isShown("明細"))
    }

    /** 驗證 sheet 在送出輸出的同時關閉，輸出只處理一次 */
    @Test
    fun pop_sheet送出輸出後立刻關閉_只處理一次() {
        // Given
        val screen = launchWith(TestScreenKey("篩選", SHEET))

        // When
        screen.onMain {
            host.screens[1].store.send(TestScreenIntent.OutputRequested("applied"))
            host.navigation.selectedBackStack.pop()
        }
        screen.waitUntil { host.screens[1].closedCount > 0 }
        composeRule.waitForIdle()

        // Then
        assertEquals(listOf("applied"), screen.onMain { host.handledOutputs.map { it.value } })
        assertEquals(listOf(0, 1), closedCounts(screen))
    }

    /**
     * 確認在首頁與明細之上開啟一層，連續返回兩次只關閉那一層
     *
     * @param key 蓋在明細上的 sheet 或對話框
     */
    private fun assertKeepsMiddleEntryAfterPressingBackTwice(key: TestScreenKey) {
        // Given
        val screen = launchWith(TestScreenKey("明細"), key)

        // When
        screen.onMain { repeat(2) { host.pressBack(key.name) } }
        screen.waitUntilGone(key.name)
        screen.waitUntil { host.screens[2].closedCount > 0 }

        // Then
        val names = screen.onMain {
            host.navigation.selectedBackStack.entries
                .map { it.key.name }
        }
        assertEquals(listOf("首頁", "明細"), names)
        assertEquals(listOf(0, 0, 1), closedCounts(screen))
        assertTrue(screen.isShown("明細"))
    }

    /** 驗證 Activity 結束時，顯示中的畫面還沒取走的輸出在關閉 Store 之後處理一次 */
    @Test
    fun close_顯示中的畫面還有沒取走的輸出_關閉Store之後處理一次() {
        // Given
        val screen = launchWith(TestScreenKey("明細"))
        screen.moveToBackground()
        screen.onMain { host.screens[1].store.send(TestScreenIntent.OutputRequested("saved")) }

        // When
        screen.close()
        screen.waitUntil { host.screens.all { it.closedCount == 1 } }

        // Then
        val handled = screen.onMain { host.handledOutputs.toList() }
        assertEquals(listOf(HandledOutput("saved", isStoreClosed = true)), handled)
    }

    /** 驗證內容隱藏期間看不到也讀不到任何一層，再顯示時沿用原本的 Store */
    @Test
    fun isContentVisible_隱藏後再顯示_沿用每一層的Store() {
        // Given
        val screen = launchWith(TestScreenKey("篩選", SHEET))

        // When
        hideContent(screen)
        val closedWhileHidden = closedCounts(screen)
        screen.onMain { host.isContentVisible = true }
        screen.waitForText("篩選")

        // Then
        assertEquals(listOf(0, 0), closedWhileHidden)
        assertTrue(screen.isShown("首頁"), "下層的畫面沒有留在後面")
        assertEquals(listOf("首頁", "篩選"), createdNames(screen))
        assertEquals(listOf(0, 0), closedCounts(screen))
    }

    /** 驗證內容隱藏期間旋轉，再顯示時仍沿用原本的 Store */
    @Test
    fun rotate_內容隱藏期間_再顯示時沿用每一層的Store() {
        // Given
        val screen = launchWith(TestScreenKey("明細"))
        hideContent(screen)

        // When
        screen.rotate()
        val isShownAfterRotation = screen.isShown("明細")
        screen.onMain { host.isContentVisible = true }
        screen.waitForText("明細")

        // Then
        assertFalse(isShownAfterRotation, "旋轉後顯示了隱藏的內容")
        assertEquals(listOf("首頁", "明細"), createdNames(screen))
        assertEquals(listOf(0, 0), closedCounts(screen))
    }

    /**
     * 隱藏全部的內容，等到畫面上沒有任何一層
     *
     * @param screen 顯示著內容的畫面
     */
    private fun hideContent(screen: ScreenDriver) {
        screen.onMain { host.isContentVisible = false }
        screen
            .onMain {
                host.navigation.selectedBackStack.entries
                    .map { it.key.name }
            }.forEach(screen::waitUntilGone)
    }

    /**
     * 確認以系統的返回操作關閉最上層，下層仍在而且沿用原本的 Store
     *
     * @param key 蓋在首頁上的 sheet 或對話框
     */
    private fun assertClosesTopEntryByGoingBack(key: TestScreenKey) {
        // Given
        val screen = launchWith(key)
        val isRootVisibleBehind = screen.isShown("首頁")

        // When
        screen.goBack()
        screen.waitUntilGone(key.name)
        screen.waitUntil { host.screens[1].closedCount > 0 }

        // Then
        assertTrue(isRootVisibleBehind, "下層的畫面沒有留在後面")
        assertEquals(1, screen.onMain { host.navigation.selectedBackStack.entries.size })
        assertEquals(listOf("首頁", key.name), createdNames(screen))
        assertEquals(listOf(0, 1), closedCounts(screen))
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

    /**
     * 讀取每個 Store 關閉的次數，並確認沒有重複關閉
     *
     * @param screen 開著的畫面
     * @return 依建立的順序
     */
    private fun closedCounts(screen: ScreenDriver): List<Int> = screen.onMain {
        val counts = host.screens.map { it.closedCount }
        // 每個畫面自己的次數最多是 1，重複關閉只會反映在呼叫的次數
        assertEquals(counts.sum(), runtime.closeCallCount, "重複關閉了同一個 Store")
        counts
    }

    /**
     * 讀取建立過的每個畫面的名稱
     *
     * @param screen 開著的畫面
     * @return 依建立的順序
     */
    private fun createdNames(screen: ScreenDriver): List<String> = screen.onMain { host.screens.map { it.key.name } }

    /** 測試共用的設定 */
    private companion object {

        /** 第一個分頁的識別碼 */
        const val FIRST_TAB = "first"

        /** 第二個分頁的識別碼 */
        const val SECOND_TAB = "second"

        /** 顯示成 sheet，標題使用和按鈕不同的文字 */
        val SHEET = ScreenPresentation.Sheet(R.string.settings_more_label_customers)
    }
}
