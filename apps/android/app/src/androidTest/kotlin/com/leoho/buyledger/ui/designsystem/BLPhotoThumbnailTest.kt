package com.leoho.buyledger.ui.designsystem

import android.view.KeyEvent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertHeightIsEqualTo
import androidx.compose.ui.test.assertWidthIsEqualTo
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import io.github.leoho0722.leokit.tokens.LKShapes
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlinx.coroutines.CompletableDeferred
import org.junit.Rule

/** 測試照片縮圖讀取中、讀到與讀不到時朗讀的內容與大小，以及以鍵盤開啟照片 */
class BLPhotoThumbnailTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示縮圖的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 目前的照片 */
    private var photoKey by mutableStateOf("A")

    /** 每張照片讀取的結果，由測試決定何時完成 */
    private val results = mapOf(
        "A" to CompletableDeferred<ImageBitmap?>(),
        "B" to CompletableDeferred<ImageBitmap?>(),
    )

    /** 每次讀取要求的最長邊 */
    private val requestedSizes = mutableListOf<Int>()

    /** 按過實體按鍵之後回到觸控模式，不影響其他測試 */
    @AfterTest
    fun restoreTouchMode() {
        InstrumentationRegistry.getInstrumentation().setInTouchMode(true)
    }

    /** 驗證讀取中、讀到與讀不到時各自朗讀，而且大小都相同 */
    @Test
    fun load_讀取中讀到與讀不到_朗讀狀態而且大小相同() {
        // Given
        val screen = showThumbnail()
        assertThumbnail(screen.string(R.string.common_action_label_loading))

        // When
        screen.onMain { results.getValue("A").complete(ImageBitmap(4, 3)) }

        // Then
        screen.waitForDescription(PHOTO_DESCRIPTION)
        assertThumbnail(PHOTO_DESCRIPTION)

        // When
        screen.onMain {
            photoKey = "B"
            results.getValue("B").complete(null)
        }

        // Then
        val unavailable = screen.string(R.string.common_ui_label_photo_unavailable)
        screen.waitForDescription(unavailable)
        assertThumbnail(unavailable)
    }

    /** 驗證量到大小之後才讀取，要求的最長邊大於縮圖，裁切後才不會模糊 */
    @Test
    fun load_量到大小之後_依縮圖的大小讀取一次() {
        // Given／When
        val screen = showThumbnail()
        screen.waitForDescription(screen.string(R.string.common_action_label_loading))
        composeRule.waitForIdle()

        // Then
        val thumbnailWidth = screen.activity.resources.displayMetrics.density * THUMBNAIL_SIZE.value
        assertEquals(1, requestedSizes.size)
        assertTrue(requestedSizes.single() > thumbnailWidth)
    }

    // spectra-scenario: control-interaction-feedback / Photo thumbnail is reachable by assistive interaction
    /** 驗證以鍵盤的 Tab 移到可以點的縮圖，按 Enter 開啟照片檢視 */
    @Test
    fun keyboard_Tab移到縮圖按Enter_開啟照片() {
        // Given
        var isViewing by mutableStateOf(false)
        val screen = component.show {
            BLPhotoThumbnail(
                photoKey = photoKey,
                contentDescription = PHOTO_DESCRIPTION,
                load = { ImageBitmap(4, 3) },
                // 和訂單的照片一樣，由呼叫端的 modifier 決定大小與點擊
                modifier = Modifier.size(THUMBNAIL_SIZE).clip(LKShapes.md).clickable { isViewing = true },
            )
            if (isViewing) {
                BLPhotoViewer(count = 1, initialIndex = 0, load = { _, _ -> ImageBitmap(4, 3) }) { isViewing = false }
            }
        }
        screen.waitForDescription(PHOTO_DESCRIPTION)

        // When
        // 離開觸控模式的第一次 Tab 可能只讓視窗取得焦點
        repeat(MAX_TAB_COUNT) { if (!isThumbnailFocused()) pressKey(KeyEvent.KEYCODE_TAB) }
        val wasFocused = isThumbnailFocused()
        pressKey(KeyEvent.KEYCODE_ENTER)

        // Then
        assertTrue(wasFocused, "Tab 沒有移到縮圖")
        screen.waitForText("1/1")
    }

    /**
     * 縮圖目前是否有鍵盤的焦點
     *
     * @return 有焦點時為 `true`
     */
    private fun isThumbnailFocused(): Boolean = composeRule
        .onNode(hasContentDescription(PHOTO_DESCRIPTION))
        .fetchSemanticsNode()
        .config
        .getOrElse(SemanticsProperties.Focused) { false }

    /**
     * 按一下實體按鍵
     *
     * @param keyCode [KeyEvent] 的按鍵
     */
    private fun pressKey(keyCode: Int) {
        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(keyCode)
        composeRule.waitForIdle()
    }

    /**
     * 顯示目前照片的縮圖
     *
     * @return 操作畫面的物件
     */
    private fun showThumbnail(): ScreenDriver = component.show {
        BLPhotoThumbnail(
            photoKey = photoKey,
            contentDescription = PHOTO_DESCRIPTION,
            load = {
                requestedSizes += it
                results.getValue(photoKey).await()
            },
            modifier = Modifier.size(THUMBNAIL_SIZE),
        )
    }

    /**
     * 確認縮圖朗讀的內容與大小
     *
     * @param description 朗讀的內容
     */
    private fun assertThumbnail(description: String) {
        composeRule
            .onNode(hasContentDescription(description))
            .assertWidthIsEqualTo(THUMBNAIL_SIZE)
            .assertHeightIsEqualTo(THUMBNAIL_SIZE)
    }

    /** 測試共用的內容 */
    private companion object {

        /** 照片朗讀的內容 */
        const val PHOTO_DESCRIPTION = "訂單照片，第 1 張"

        /** 縮圖的大小 */
        val THUMBNAIL_SIZE = 96.dp

        /** 移到縮圖最多按幾次 Tab */
        const val MAX_TAB_COUNT = 3
    }
}
