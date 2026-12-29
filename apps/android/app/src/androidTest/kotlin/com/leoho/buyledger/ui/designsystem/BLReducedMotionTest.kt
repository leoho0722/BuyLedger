package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.doubleClick
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試系統移除動畫時，照片的縮放與列的展開直接到位 */
class BLReducedMotionTest {

    /** 畫面使用的動畫時間倍率，效果和系統的「移除動畫」設定相同 */
    private val motion = AdjustableMotionScale()

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule(effectContext = motion)

    /** 顯示元件的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    // spectra-scenario: motion-preference-adaptation / Zoom animation honors the preference
    /** 驗證系統移除動畫時，點兩下照片後幾個畫面更新就放大完成 */
    @Test
    fun zoom_系統移除動畫_點兩下直接放大到位() {
        // Given
        motion.scaleFactor = 0f
        val screen = showPhoto()

        // When
        val heights = readZoomProgress(screen)

        // Then
        assertTrue(heights.afterFrames > heights.original, "沒有放大：$heights")
        assertEquals(heights.settled, heights.afterFrames)
    }

    /** 驗證系統沒有移除動畫時，經過同樣次數的畫面更新照片還在放大中 */
    @Test
    fun zoom_系統沒有移除動畫_幾個畫面更新後還在放大() {
        // Given
        motion.scaleFactor = 1f
        val screen = showPhoto()

        // When
        val heights = readZoomProgress(screen)

        // Then
        assertTrue(heights.afterFrames < heights.settled, "沒有播放動畫：$heights")
    }

    /** 驗證系統移除動畫時，展開的列在幾個畫面更新後就完全展開 */
    @Test
    fun expand_系統移除動畫_直接展開到位() {
        // Given
        motion.scaleFactor = 0f
        val screen = showExpandableRow()

        // When
        val tops = readProgress(start = { screen.click(HEADER) }) { screen.bounds(FOLLOWING).top }

        // Then
        assertTrue(tops.afterFrames > tops.original, "沒有展開：$tops")
        assertEquals(tops.settled, tops.afterFrames)
    }

    /** 驗證系統沒有移除動畫時，經過同樣次數的畫面更新列還在展開中 */
    @Test
    fun expand_系統沒有移除動畫_幾個畫面更新後還在展開() {
        // Given
        motion.scaleFactor = 1f
        val screen = showExpandableRow()

        // When
        val tops = readProgress(start = { screen.click(HEADER) }) { screen.bounds(FOLLOWING).top }

        // Then
        assertTrue(tops.afterFrames < tops.settled, "沒有播放動畫：$tops")
    }

    /**
     * 顯示一張正方形照片的檢視，等照片出現
     *
     * @return 操作畫面的物件
     */
    private fun showPhoto(): ScreenDriver {
        val screen = component.show {
            BLPhotoViewer(count = 1, initialIndex = 0, load = { _, _ -> ImageBitmap(1, 1) }, onClose = {})
        }
        val description = screen.string(R.string.orders_edit_label_order_photos)
        composeRule.waitUntil("顯示照片", TIMEOUT_MILLIS) {
            composeRule
                .onAllNodes(hasContentDescription(description))
                .fetchSemanticsNodes(atLeastOneRootRequired = false)
                .any { it.boundsInRoot.width > 0 }
        }
        return screen
    }

    /**
     * 顯示收合的列，下面接一段文字
     *
     * @return 操作畫面的物件
     */
    private fun showExpandableRow(): ScreenDriver {
        var isExpanded by mutableStateOf(false)
        return component.show {
            Column {
                BLExpandableRow(isExpanded, onToggle = { isExpanded = !isExpanded }, header = { Text(HEADER) }) {
                    Text("林書宇", Modifier.padding(vertical = 100.dp))
                }
                Text(FOLLOWING)
            }
        }
    }

    /**
     * 點兩下放大照片，讀取照片高度的變化
     *
     * @param screen 顯示照片的畫面
     * @return 照片看得到的高度
     */
    private fun readZoomProgress(screen: ScreenDriver): Progress {
        val description = screen.string(R.string.orders_edit_label_order_photos)
        val pager = composeRule.onNode(SemanticsMatcher.keyIsDefined(SemanticsProperties.HorizontalScrollAxisRange))
        return readProgress(start = { pager.performTouchInput { doubleClick() } }) {
            composeRule
                .onNode(hasContentDescription(description))
                .fetchSemanticsNode()
                .boundsInRoot.height
        }
    }

    /**
     * 停住時鐘後開始動畫，在固定次數的畫面更新後與動畫結束後各讀一次
     *
     * @param start 開始動畫的操作
     * @param read 讀取目前的數值
     * @return 開始前、固定次數的畫面更新後與結束後的數值
     */
    private fun readProgress(start: () -> Unit, read: () -> Float): Progress {
        val original = read()
        composeRule.mainClock.autoAdvance = false
        start()
        repeat(FRAME_COUNT) { composeRule.mainClock.advanceTimeByFrame() }
        val afterFrames = read()
        composeRule.mainClock.autoAdvance = true
        composeRule.waitForIdle()
        return Progress(original, afterFrames, settled = read())
    }

    /**
     * 動畫前後的數值
     *
     * @property original 開始前
     * @property afterFrames 固定次數的畫面更新後
     * @property settled 結束後
     */
    private data class Progress(
        val original: Float,
        val afterFrames: Float,
        val settled: Float,
    )

    /** 可以在各個測試改變倍率的 [MotionDurationScale] */
    private class AdjustableMotionScale : MotionDurationScale {

        /** 動畫時間的倍率，0 是沒有動畫 */
        override var scaleFactor: Float = 1f
    }

    /** 測試共用的名稱與時間 */
    private companion object {

        /** 展開列的標題 */
        const val HEADER = "可勾選 3 筆"

        /** 展開列下面的文字 */
        const val FOLLOWING = "下一列"

        /** 移除動畫時足夠到位、播放動畫時還沒結束的畫面更新次數 */
        const val FRAME_COUNT = 5

        /** 等待照片的上限 */
        const val TIMEOUT_MILLIS = 10_000L
    }
}
