package com.leoho.buyledger.ui.input

import android.view.inputmethod.InputConnection
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import com.leoho.buyledger.testing.MockInputMethod
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.withMockPlatform
import com.leoho.buyledger.ui.navigation.TestNavigationHost
import com.leoho.buyledger.ui.navigation.TestScreenBody
import com.leoho.buyledger.ui.navigation.TestScreenKey
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals

/**
 * 比較兩種文字輸入的寫法：以輸入法使用的介面組字、刪除與移動游標，文字不可以遺失，游標不可以跳動
 *
 * 不經過螢幕鍵盤，所以真正的注音輸入法仍要另外操作一次。兩種都沒有採用，正式的欄位見 `FieldInputState`
 */
class TextBindingAlternativesTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("TextBindingAlternativesTest")

    /** Store 使用的行程 */
    private val process: TestProcess = installation.start(overrides = { withMockPlatform() })

    /** 顯示輸入畫面的導覽 */
    private var openedHost: TestNavigationHost? = null

    /** 顯示 [openedHost] 的 Activity */
    private var contentHost: TestContentHost? = null

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 代替裝置的輸入法 */
    private val inputMethod = MockInputMethod()

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        contentHost?.close()
        openedHost?.close()
        installation.delete()
    }

    /** 驗證送出意圖後立刻讀回文字的寫法；畫面的輸入欄不用這種寫法，改由欄位自己保存文字 */
    @Test
    fun input_立刻從Store讀回_不掉字也不跳游標() {
        assertInputIsKept(TestScreenBody.TEXT_FIELD_READING_BACK)
    }

    /** 驗證由輸入欄位持有文字，再送給 Store 的寫法 */
    @Test
    fun input_輸入欄位持有文字_不掉字也不跳游標() {
        assertInputIsKept(TestScreenBody.TEXT_FIELD_OWNING_TEXT)
    }

    /**
     * 依序組字、修改組字、從中間插入與刪除，每一步都確認 Store 與畫面的文字相同
     *
     * @param body 輸入的寫法
     */
    private fun assertInputIsKept(body: TestScreenBody) {
        // Given
        val host = TestNavigationHost(process.storeRuntime, mapOf("input" to TestScreenKey("輸入", body = body)))
        openedHost = host
        val content = TestContentHost { inputMethod.Content { host.Content() } }
        contentHost = content
        val screen = content.launch(composeRule).also { openedScreen = it }
        val field = composeRule.onNode(hasSetTextAction())
        field.performClick()
        val connection = inputMethod.waitForConnection(screen)

        /** 執行一步輸入，等畫面更新後比較文字 */
        fun type(expected: String, step: InputConnection.() -> Unit) {
            screen.onMain { connection.step() }
            composeRule.waitForIdle()
            assertEquals(
                expected,
                screen.onMain {
                    host.screens
                        .single()
                        .store.state.value.text
                },
                "Store 的文字",
            )
            assertEquals(expected, field.fetchSemanticsNode().config[SemanticsProperties.EditableText].text, "畫面的文字")
        }

        // When／Then
        // 組字遺失時，下一步會接在後面而不是取代
        type("ㄋ") { setComposingText("ㄋ", 1) }
        type("ㄋㄧ") { setComposingText("ㄋㄧ", 1) }
        type("ㄋㄧˇ") { setComposingText("ㄋㄧˇ", 1) }
        type("你") { commitText("你", 1) }

        // 組字期間刪除一個注音，再重新選字
        type("你ㄏㄠ") { setComposingText("ㄏㄠ", 1) }
        type("你ㄏ") { setComposingText("ㄏ", 1) }
        type("你好") { commitText("好", 1) }

        // 從中間插入；游標跳到結尾時，第二個字會接在最後
        type("你好") { setSelection(1, 1) }
        type("你ㄇ好") { setComposingText("ㄇ", 1) }
        type("你們好") { commitText("們", 1) }
        type("你們大好") { commitText("大", 1) }
        assertEquals("你們大", screen.onMain { connection.getTextBeforeCursor(MAX_LENGTH, 0) }.toString())

        // 在游標前刪除，其他文字與游標不變
        type("你們好") { deleteSurroundingText(1, 0) }
        type("你們都好") { commitText("都", 1) }

        // 畫面還沒更新就連續輸入
        type("你們都很好") {
            setComposingText("ㄏ", 1)
            setComposingText("ㄏㄣ", 1)
            commitText("很", 1)
        }
    }

    /** 測試共用的長度 */
    private companion object {

        /** 比測試的文字都長 */
        const val MAX_LENGTH = 100
    }
}
