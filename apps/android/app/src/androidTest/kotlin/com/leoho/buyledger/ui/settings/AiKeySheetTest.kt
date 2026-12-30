package com.leoho.buyledger.ui.settings

import android.os.Bundle
import android.os.Parcel
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.testing.FakeUserCredentials
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.namesOfFilesContaining
import com.leoho.buyledger.testing.openSettings
import com.leoho.buyledger.testing.simulateProcessDeath
import com.leoho.buyledger.testing.useSavedState
import com.leoho.buyledger.testing.withFakePlatform
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試在設定頁輸入、儲存與清除自填的 AI 摘要金鑰 */
class AiKeySheetTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("AiKeySheetTest")

    /** 只放在記憶體的自填金鑰 */
    private val credentials = FakeUserCredentials()

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        installation.delete()
    }

    /** 驗證儲存後 sheet 關閉、設定頁顯示使用自己的金鑰，再打開時不顯示存著的金鑰 */
    @Test
    fun save_輸入金鑰後儲存_改用自己的金鑰而且不再顯示內容() {
        // Given
        val screen = launch()
        screen.assertKeySource(R.string.settings_preference_label_provided_ai_key)
        screen.openKeySheet()
        screen.type(screen.keyLabel, KEY)
        val typedText = screen.fieldText(screen.keyLabel)

        // When
        screen.click(screen.string(R.string.settings_preference_label_save_ai_key))
        screen.waitUntilSheetClosed(screen.sheetTitle)

        // Then
        assertFalse(KEY in typedText, "輸入中的金鑰沒有隱藏")
        assertEquals(listOf(KEY), savedKeys())
        screen.assertKeySource(R.string.settings_preference_label_own_ai_key)
        screen.openKeySheet()
        assertEquals("", screen.fieldText(screen.keyLabel))
    }

    /** 驗證確認清除後金鑰移除，設定頁顯示使用 BuyLedger 提供的服務 */
    @Test
    fun clear_確認清除_金鑰移除而且改用提供的服務() {
        // Given
        credentials.saved[ACCOUNT] = SecretText(KEY)
        val screen = launch()
        screen.assertKeySource(R.string.settings_preference_label_own_ai_key)
        screen.openKeySheet()

        // When
        screen.click(screen.string(R.string.settings_preference_label_clear_ai_key))
        screen.waitForText(R.string.settings_ai_key_clear_message)
        val keysBeforeConfirm = savedKeys()
        screen.confirmClear()
        screen.waitUntilSheetClosed(screen.sheetTitle)

        // Then
        assertEquals(listOf(KEY), keysBeforeConfirm)
        assertEquals(emptyList(), savedKeys())
        screen.assertKeySource(R.string.settings_preference_label_provided_ai_key)
    }

    // spectra-scenario: api-key-handling / Block Store is unavailable on Android
    // spectra-scenario: api-key-handling / A failed save keeps the entry
    /** 驗證沒有 Google Play 服務時說明沒有儲存，輸入的內容保留，也沒有存到別的地方 */
    @Test
    fun save_沒有GooglePlay服務_顯示原因而且保留輸入() {
        // Given
        credentials.writeFailure = CredentialStorageFailure.UNAVAILABLE
        val screen = launch()
        screen.openKeySheet()
        screen.type(screen.keyLabel, KEY)

        // When
        screen.click(screen.string(R.string.settings_preference_label_save_ai_key))
        screen.waitForText(R.string.settings_ai_key_save_unavailable)

        // Then
        assertEquals(KEY.length, screen.fieldText(screen.keyLabel).length)
        assertEquals(emptyList(), savedKeys())
        assertEquals(emptyList(), installation.directories.files.namesOfFilesContaining(KEY))
        screen.clickDescription(screen.string(R.string.common_action_cancel))
        screen.waitUntilSheetClosed(screen.sheetTitle)
        screen.assertKeySource(R.string.settings_preference_label_provided_ai_key)
    }

    // spectra-scenario: api-key-handling / Blank input is not saved
    /** 驗證只輸入空白時不能儲存 */
    @Test
    fun type_只有空白_不能儲存() {
        // Given
        val screen = launch()
        screen.openKeySheet()

        // When
        screen.type(screen.keyLabel, "   ")

        // Then
        val saveLabel = screen.string(R.string.settings_preference_label_save_ai_key)
        composeRule.onNode(hasText(saveLabel) and hasClickAction()).assertIsNotEnabled()
    }

    /** 驗證輸入後按鍵盤的「完成」和按儲存相同，存好後 sheet 關閉 */
    @Test
    fun imeAction_輸入金鑰後按完成_儲存並關閉() {
        // Given
        val screen = launch()
        screen.openKeySheet()
        screen.type(screen.keyLabel, KEY)

        // When
        screen.pressImeAction(screen.keyLabel)
        screen.waitUntilSheetClosed(screen.sheetTitle)

        // Then
        assertEquals(listOf(KEY), savedKeys())
        screen.assertKeySource(R.string.settings_preference_label_own_ai_key)
    }

    /** 驗證只有空白時按「完成」只收起鍵盤，sheet 與輸入都留著，也沒有儲存 */
    @Test
    fun imeAction_只有空白時按完成_只收起鍵盤() {
        // Given
        val screen = launch()
        screen.openKeySheet()
        screen.type(screen.keyLabel, "   ")

        // When
        screen.finishTyping(screen.keyLabel)

        // Then
        assertFalse(screen.isFocused(screen.keyLabel))
        assertEquals(3, screen.fieldText(screen.keyLabel).length)
        assertEquals(emptyList(), savedKeys())
    }

    /** 驗證旋轉時金鑰沒有寫進保存的畫面狀態，輸入與焦點仍保留，可以直接儲存 */
    @Test
    fun rotate_輸入金鑰後_金鑰沒有保存而且輸入與焦點保留() {
        // Given
        val screen = launch()
        screen.openKeySheet()
        screen.type(screen.keyLabel, KEY)

        // When
        val savedState = screen.rotateReadingSavedState()
        screen.waitForSheet(screen.sheetTitle)
        val isFocusRestored = screen.isFocused(screen.keyLabel)
        screen.click(screen.string(R.string.settings_preference_label_save_ai_key))
        screen.waitUntilSheetClosed(screen.sheetTitle)

        // Then
        assertTrue(savedState.isNotEmpty())
        assertFalse(KEY in savedState, "金鑰寫進了保存的畫面狀態")
        assertTrue(isFocusRestored, "旋轉之後沒有焦點")
        assertEquals(listOf(KEY), savedKeys())
    }

    /** 驗證取消後再打開時輸入是空的 */
    @Test
    fun cancel_輸入金鑰後取消_再打開時是空的() {
        // Given
        val screen = launch()
        screen.openKeySheet()
        screen.type(screen.keyLabel, KEY)

        // When
        screen.clickDescription(screen.string(R.string.common_action_cancel))
        screen.waitUntilSheetClosed(screen.sheetTitle)
        screen.openKeySheet()

        // Then
        assertEquals("", screen.fieldText(screen.keyLabel))
        assertEquals(emptyList(), savedKeys())
    }

    // spectra-scenario: api-key-handling / A typed key after the app process ended on Android
    /** 驗證輸入後行程被系統終止時，保存的畫面狀態沒有金鑰，回到 App 後也看不到 */
    @Test
    fun simulateProcessDeath_輸入金鑰後_金鑰沒有保存也不再顯示() {
        // Given
        val screen = launch()
        screen.openKeySheet()
        screen.type(screen.keyLabel, KEY)
        val savedState = screen.savedStateText()

        // When
        installation.simulateProcessDeath(screen)
        val isSheetShown = screen.isShown(screen.string(R.string.settings_preference_label_save_ai_key))
        if (!isSheetShown) screen.openKeySheet()

        // Then
        assertTrue(savedState.isNotEmpty())
        assertFalse(KEY in savedState, "金鑰寫進了保存的畫面狀態")
        assertEquals("", screen.fieldText(screen.keyLabel))
        assertEquals(emptyList(), savedKeys())
    }

    /**
     * 開啟 App 的設定
     *
     * @return 顯示著設定的畫面，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        installation.start(overrides = { withFakePlatform(userCredentials = credentials) })
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.openSettings()
        return screen
    }

    /** 點「API 金鑰」一列，等到 sheet 出現 */
    private fun ScreenDriver.openKeySheet() {
        scrollAndClick(sheetTitle)
        waitForSheet(sheetTitle)
    }

    /** 確認視窗的按鈕和 sheet 裡的同名，點最後出現的那一個 */
    private fun ScreenDriver.confirmClear() {
        val label = string(R.string.settings_preference_label_clear_ai_key)
        val buttons = composeRule.onAllNodes(hasText(label) and hasClickAction())
        buttons[buttons.fetchSemanticsNodes().lastIndex].performClick()
    }

    /**
     * 等到「API 金鑰」一列顯示使用中的金鑰
     *
     * @param id 目前使用誰的金鑰的文字
     */
    private fun ScreenDriver.assertKeySource(id: Int) {
        waitForText(id)
        composeRule.onNode(hasText(sheetTitle) and hasClickAction()).assert(hasText(string(id)))
    }

    /**
     * 系統在背景保存的畫面狀態
     *
     * @return 序列化之後的內容，字串以原本的文字出現
     */
    private fun ScreenDriver.savedStateText(): String = onMain {
        val state = Bundle()
        InstrumentationRegistry.getInstrumentation().callActivityOnSaveInstanceState(activity, state)
        state.serialized()
    }

    /**
     * 旋轉裝置，並讀取系統交給新的 Activity 的畫面狀態
     *
     * @return 序列化之後的內容，字串以原本的文字出現
     */
    private fun ScreenDriver.rotateReadingSavedState(): String {
        var text = ""
        activity.useSavedState { text = it.serialized() }
        rotate()
        return text
    }

    /**
     * 序列化保存的畫面狀態，用來搜尋裡面的文字
     *
     * @receiver 系統保存的畫面狀態
     * @return 序列化之後的內容，字串以原本的文字出現
     */
    private fun Bundle.serialized(): String {
        val parcel = Parcel.obtain()
        return try {
            writeToParcel(parcel, 0)
            parcel.marshall().toString(Charsets.UTF_16LE)
        } finally {
            parcel.recycle()
        }
    }

    /**
     * 讀取目前存著的金鑰
     *
     * @return 每個帳號的金鑰
     */
    private fun savedKeys(): List<String> = credentials.saved.values.map { it.reveal() }

    /** sheet 的標題，也是設定頁那一列的名稱 */
    private val ScreenDriver.sheetTitle: String
        get() = string(R.string.settings_preference_label_ai_key)

    /** 金鑰欄位朗讀的名稱 */
    private val ScreenDriver.keyLabel: String
        get() = string(
            R.string.settings_preference_label_provider_api_key,
            string(R.string.ai_summary_provider_name),
        )
}

/** 測試輸入的假金鑰 */
private const val KEY = "test-own-key-0001"

/** 預設供應商的帳號名稱 */
private const val ACCOUNT = "anthropic"
