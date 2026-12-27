package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.TouchInjectionScope
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.doubleClick
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pinch
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.test.swipeRight
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試照片檢視的換頁、縮放、讀不到的照片與關閉 */
class BLPhotoViewerTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示照片檢視的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 檢視是否開啟，由呼叫端決定 */
    private var isOpen by mutableStateOf(true)

    /** 使用者關閉的次數 */
    private var closeCount = 0

    // spectra-scenario: order-photo-attachments / Tapping a thumbnail opens the viewer at that photo
    // spectra-scenario: order-photo-attachments / Swiping navigates between photos in stored order
    // spectra-scenario: order-photo-attachments / Swiping navigates between photos in stored order / swipe boundaries
    /** 驗證由指定的照片開始，左右滑動依順序換頁，停在第一張與最後一張 */
    @Test
    fun swipe_由第二張開始左右滑動_依順序換頁而且停在兩端() {
        // Given
        val screen = showViewer(initialIndex = 1)
        screen.waitForText("2/3")

        // When
        val titles = listOf<TouchInjectionScope.() -> Unit>(
            { swipeLeft() },
            { swipeLeft() },
            { swipeRight() },
            { swipeRight() },
            { swipeRight() },
        ).map { swipe ->
            pager.performTouchInput(swipe)
            composeRule.waitForIdle()
            screen.texts.first()
        }

        // Then
        assertEquals(listOf("3/3", "3/3", "2/3", "1/3", "1/3"), titles)
    }

    // spectra-scenario: gesture-and-target-affordance / Double tap toggles between baseline and magnified
    // spectra-scenario: gesture-and-target-affordance / Paging yields to panning while magnified
    // spectra-scenario: gesture-and-target-affordance / Paging resumes at baseline scale
    /** 驗證點兩下放大，放大時左右拖曳不換頁，再點兩下還原後可以換頁 */
    @Test
    fun doubleTap_放大後拖曳再點兩下_還原之後才能換頁() {
        // Given
        val screen = showViewer(initialIndex = 0)
        screen.waitForText("1/3")
        screen.waitForPhoto()
        val originalHeight = screen.readPhotoHeight()

        // When
        pager.performTouchInput { doubleClick() }
        val magnifiedHeight = screen.readPhotoHeight()
        pager.performTouchInput { swipeLeft() }
        composeRule.waitForIdle()
        val titleWhileMagnified = screen.texts.first()
        pager.performTouchInput { doubleClick() }
        val restoredHeight = screen.readPhotoHeight()
        pager.performTouchInput { swipeLeft() }

        // Then
        assertTrue(magnifiedHeight > originalHeight, "$magnifiedHeight 要大於 $originalHeight")
        assertEquals("1/3", titleWhileMagnified)
        assertEquals(originalHeight, restoredHeight)
        screen.waitForText("2/3")
    }

    // spectra-scenario: gesture-and-target-affordance / Pinch magnifies the photo
    /** 驗證雙指往外撥放大照片，往內捏最小回到原本的大小 */
    @Test
    fun pinch_往外撥再往內捏_放大後回到原本的大小() {
        // Given
        val screen = showViewer(initialIndex = 0)
        screen.waitForText("1/3")
        screen.waitForPhoto()
        val originalHeight = screen.readPhotoHeight()

        // When
        pager.performTouchInput { pinchVertically(from = 0.1f, to = 0.2f) }
        val magnifiedHeight = screen.readPhotoHeight()
        pager.performTouchInput { pinchVertically(from = 0.4f, to = 0.05f) }

        // Then
        assertTrue(magnifiedHeight > originalHeight, "$magnifiedHeight 要大於 $originalHeight")
        assertEquals(originalHeight, screen.readPhotoHeight())
        assertTrue(screen.isShown("1/3"))
    }

    /** 驗證讀不到的照片說明原因，仍然算一張而且可以換頁 */
    @Test
    fun load_照片讀不到_顯示說明而且可以換頁() {
        // Given
        val screen = showViewer(initialIndex = 0) { page, _ -> if (page == 0) null else ImageBitmap(1, 1) }
        val title = screen.string(R.string.common_ui_label_photo_unavailable)
        screen.waitForText(title)

        // When
        pager.performTouchInput { swipeLeft() }

        // Then
        screen.waitForText("2/3")
        screen.waitForPhoto()
    }

    /** 驗證返回鍵與關閉按鈕都只關閉檢視 */
    @Test
    fun close_按返回鍵與關閉按鈕_各回報一次() {
        // Given
        val screen = showViewer(initialIndex = 0)
        screen.waitForText("1/3")

        // When
        screen.goBack()
        screen.waitUntilGone("1/3")
        val countAfterBack = closeCount
        screen.onMain { isOpen = true }
        screen.waitForText("1/3")
        screen.clickDescription(screen.string(R.string.common_action_label_close))
        screen.waitUntilGone("1/3")

        // Then
        assertEquals(1, countAfterBack)
        assertEquals(2, closeCount)
    }

    /** 驗證換頁後旋轉仍停在同一張 */
    @Test
    fun rotate_換到第二張後旋轉_停在同一張() {
        // Given
        val screen = showViewer(initialIndex = 0)
        screen.waitForText("1/3")
        pager.performTouchInput { swipeLeft() }
        screen.waitForText("2/3")

        // When
        screen.rotate()

        // Then
        screen.waitForText("2/3")
        composeRule.onNodeWithText("2/3").assertIsDisplayed()
    }

    /** 可以換頁的範圍；下一頁可能已經先建立，所以不以照片的說明尋找 */
    private val pager: SemanticsNodeInteraction
        get() = composeRule.onNode(SemanticsMatcher.keyIsDefined(SemanticsProperties.HorizontalScrollAxisRange))

    /**
     * 顯示三張照片的檢視
     *
     * @param initialIndex 開啟時顯示第幾張
     * @param load 讀取照片，預設是正方形的照片
     * @return 操作畫面的物件
     */
    private fun showViewer(
        initialIndex: Int,
        load: suspend (Int, Int) -> ImageBitmap? = { _, _ -> ImageBitmap(1, 1) },
    ): ScreenDriver = component.show {
        if (isOpen) {
            BLPhotoViewer(count = 3, initialIndex = initialIndex, load = load) {
                closeCount++
                isOpen = false
            }
        }
    }

    /**
     * 等到目前這一頁顯示照片
     *
     * @receiver 顯示檢視的畫面
     */
    private fun ScreenDriver.waitForPhoto() {
        val description = string(R.string.orders_edit_label_order_photos)
        composeRule.waitUntil(TIMEOUT_MILLIS) {
            composeRule
                .onAllNodes(hasContentDescription(description))
                .fetchSemanticsNodes(atLeastOneRootRequired = false)
                .any { it.boundsInRoot.width > 0 }
        }
    }

    /**
     * 目前這一頁的照片看得到的高度；正方形的照片比頁面矮，所以放大後會變高
     *
     * @receiver 顯示檢視的畫面
     * @return 像素
     */
    private fun ScreenDriver.readPhotoHeight(): Float = composeRule
        .onAllNodes(hasContentDescription(string(R.string.orders_edit_label_order_photos)))
        .fetchSemanticsNodes()
        .single { it.boundsInRoot.width > 0 }
        .boundsInRoot
        .height

    /**
     * 兩指以中央為準，上下對稱地移動
     *
     * @param from 開始時每一指離中央的距離，佔高度的比例
     * @param to 結束時的距離
     */
    private fun TouchInjectionScope.pinchVertically(from: Float, to: Float) {
        val start = Offset(0f, height * from)
        val end = Offset(0f, height * to)
        pinch(start0 = center - start, end0 = center - end, start1 = center + start, end1 = center + end)
    }

    /** 測試共用的時間 */
    private companion object {

        /** 等待照片的上限 */
        const val TIMEOUT_MILLIS = 10_000L
    }
}
