package com.leoho.buyledger.ui.theme

import androidx.compose.material3.FloatingActionButton
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.lkDarkColorScheme
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 LeoKit 沒有提供、直接使用 Material 3 的元件 */
class LeoKitThemeTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 只有一個元件的畫面，元件沒有內容，中心就是底色 */
    private val host = TestContentHost {
        LKTheme { FloatingActionButton(onClick = {}, modifier = Modifier.testTag(COMPONENT_TAG)) {} }
    }

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面，還原系統的外觀 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        host.close()
    }

    // spectra-scenario: leokit-adoption / A Material component inside the LeoKit theme
    /** 驗證系統是深色時，Material 元件的底色來自 LeoKit 的深色 token */
    @Test
    fun materialComponent_系統是深色_使用LeoKit的深色() {
        // Given
        val screen = host.launch(composeRule).also { openedScreen = it }

        // When
        screen.switchToDark()
        val pixels = composeRule.onNodeWithTag(COMPONENT_TAG).captureToImage().toPixelMap()

        // Then
        // LeoKit 把 `primaryContainer` 對應到 `brandSubtle`，這個元件的底色預設使用它
        assertEquals(lkDarkColorScheme().brandSubtle, pixels[pixels.width / 2, pixels.height / 2])
    }

    /** 測試共用的名稱 */
    private companion object {

        /** 辨識受測元件的標籤 */
        const val COMPONENT_TAG = "component"
    }
}
