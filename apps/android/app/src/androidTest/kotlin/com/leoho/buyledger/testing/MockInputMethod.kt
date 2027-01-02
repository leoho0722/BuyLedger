package com.leoho.buyledger.testing

import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputConnection
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.InterceptPlatformTextInput
import androidx.compose.ui.platform.PlatformTextInputInterceptor
import kotlinx.coroutines.awaitCancellation
import kotlin.test.assertNotNull

/** 代替裝置的輸入法，用來逐鍵組字；裝置的輸入法看到不是自己產生的組字時會結束它 */
class MockInputMethod {

    /** 和目前的欄位溝通的介面；欄位開始輸入之前為 `null` */
    private var connection: InputConnection? = null

    /** 攔下欄位開始輸入的要求，不開啟螢幕鍵盤 */
    private val interceptor = PlatformTextInputInterceptor { request, _ ->
        connection = request.createInputConnection(EditorInfo())
        awaitCancellation()
    }

    /**
     * 顯示使用這個輸入法的內容；裡面開啟的對話框與 sheet 也會使用
     *
     * @param content 有輸入欄位的內容
     */
    @Composable
    fun Content(content: @Composable () -> Unit) {
        InterceptPlatformTextInput(interceptor, content)
    }

    /**
     * 等到欄位開始輸入
     *
     * @param screen 欄位已經取得焦點的畫面
     * @return 和欄位溝通的介面，要在主執行緒使用
     */
    fun waitForConnection(screen: ScreenDriver): InputConnection {
        screen.waitUntil { connection != null }
        return assertNotNull(connection)
    }
}
