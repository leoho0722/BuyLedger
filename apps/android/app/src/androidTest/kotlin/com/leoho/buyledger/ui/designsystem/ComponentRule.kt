package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.DeviceConfigurationOverride
import androidx.compose.ui.test.FontScale
import androidx.compose.ui.test.junit4.ComposeTestRule
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import io.github.leoho0722.leokit.LKTheme
import org.junit.rules.ExternalResource

/**
 * 在空的畫面單獨顯示一個元件，測試結束時關閉
 *
 * @property composeRule 讀取畫面內容的規則，順序要在這個規則外面
 */
class ComponentRule(private val composeRule: ComposeTestRule) : ExternalResource() {

    /** 顯示元件的 Activity */
    private var host: TestContentHost? = null

    /** 目前的畫面 */
    private var screen: ScreenDriver? = null

    /**
     * 顯示元件，一個測試只能呼叫一次
     *
     * @param fontScale 字級的倍率；對話框與 sheet 是另一個視窗，不受影響
     * @param content 要測試的元件，內容避開系統列與鍵盤
     * @return 操作畫面的物件
     */
    fun show(fontScale: Float = 1f, content: @Composable () -> Unit): ScreenDriver {
        val openedHost = TestContentHost {
            LKTheme {
                Box(Modifier.fillMaxSize().safeDrawingPadding()) {
                    // 標準字級時和正式的畫面一樣，不另外包一層
                    if (fontScale == 1f) {
                        content()
                    } else {
                        DeviceConfigurationOverride(DeviceConfigurationOverride.FontScale(fontScale), content)
                    }
                }
            }
        }
        host = openedHost
        return openedHost.launch(composeRule).also { screen = it }
    }

    /** 關閉畫面 */
    override fun after() {
        screen?.close()
        host?.close()
    }
}
