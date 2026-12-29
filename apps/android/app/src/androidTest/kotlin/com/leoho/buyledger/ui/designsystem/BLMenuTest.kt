package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.overlay.LocalPresentationTracker
import com.leoho.buyledger.ui.overlay.PresentationTracker
import io.github.leoho0722.leokit.components.LKMenuItem
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試選單的登記、收起與執行的順序 */
class BLMenuTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示選單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 記錄選單是否正在顯示 */
    private val tracker = PresentationTracker()

    /** 選單是否展開，由呼叫端決定 */
    private var isExpanded by mutableStateOf(false)

    /** 依序記下使用者的操作，以及動作執行時選單是否還展開 */
    private val events = mutableListOf<String>()

    /** 驗證展開期間登記為顯示中，選了一項先收起再執行，之後解除登記 */
    @Test
    fun menu_選一項_先收起再執行而且解除登記() {
        // Given
        val screen = showMenu()
        val isPresentingBeforeOpening = screen.onMain { tracker.isPresenting }
        open(screen)
        val isPresentingWhileOpen = screen.onMain { tracker.isPresenting }

        // When
        screen.click(EDIT_LABEL)

        // Then
        screen.waitUntilGone(EDIT_LABEL)
        assertEquals(listOf("close", "edit, isExpanded=false"), events)
        assertFalse(isPresentingBeforeOpening, "還沒展開就登記了")
        assertTrue(isPresentingWhileOpen, "展開期間沒有登記")
        assertFalse(screen.onMain { tracker.isPresenting }, "收起之後沒有解除登記")
    }

    /** 驗證按返回鍵只收起選單，不執行任何一項，之後解除登記 */
    @Test
    fun menu_按返回鍵_只收起而且解除登記() {
        // Given
        val screen = showMenu()
        open(screen)

        // When
        screen.goBack()

        // Then
        screen.waitUntilGone(EDIT_LABEL)
        assertEquals(listOf("close"), events)
        assertFalse(screen.onMain { tracker.isPresenting }, "收起之後沒有解除登記")
    }

    /**
     * 顯示一個還沒展開的選單
     *
     * @return 操作畫面的物件
     */
    private fun showMenu(): ScreenDriver = component.show {
        CompositionLocalProvider(LocalPresentationTracker provides tracker) {
            Box {
                BLMenu(
                    isExpanded = isExpanded,
                    items = listOf(
                        LKMenuItem.Group("開團"),
                        LKMenuItem.Action(EDIT_LABEL, onSelect = { events += "edit, isExpanded=$isExpanded" }),
                    ),
                    onClose = {
                        events += "close"
                        isExpanded = false
                    },
                )
            }
        }
    }

    /**
     * 展開選單，等到它的項目顯示
     *
     * @param screen 選單所在的畫面
     */
    private fun open(screen: ScreenDriver) {
        screen.onMain { isExpanded = true }
        screen.waitForText(EDIT_LABEL)
    }

    /** 測試共用的選單內容 */
    private companion object {

        /** 選單裡的動作 */
        const val EDIT_LABEL = "編輯開團"
    }
}
