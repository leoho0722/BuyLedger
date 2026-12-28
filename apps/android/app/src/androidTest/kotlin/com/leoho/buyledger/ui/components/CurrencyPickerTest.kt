package com.leoho.buyledger.ui.components

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelected
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currencySearchName
import io.github.leoho0722.leokit.LKTheme
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試幣別選擇器的選取、搜尋與沒有幣別時的說明；名稱依裝置的語言顯示 */
class CurrencyPickerTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 選擇器是否開啟，由呼叫端的狀態決定 */
    private var isPresented by mutableStateOf(true)

    /** 可以選的幣別 */
    private var currencyCodes by mutableStateOf(listOf("TWD", "KRW", "JPY"))

    /** 依序記下選定的幣別 */
    private val selections = mutableListOf<String>()

    /** 使用者沒有選擇就關閉的次數 */
    private var dismissCount = 0

    /** 目前的幣別是韓元的選擇器 */
    private val host = TestContentHost {
        LKTheme {
            if (isPresented) {
                CurrencyPicker(
                    title = PICKER_TITLE,
                    currencyCodes = currencyCodes,
                    selectedCode = "KRW",
                    onSelect = {
                        selections += it
                        isPresented = false
                    },
                    onDismissRequest = {
                        dismissCount += 1
                        isPresented = false
                    },
                )
            }
        }
    }

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面 */
    @AfterTest
    fun tearDown() {
        openedScreen?.close()
        host.close()
    }

    // spectra-scenario: option-picker / Select an option
    // spectra-scenario: option-picker / Selected option is marked
    /** 驗證目前的幣別標成已選取，選定另一個時回報代碼並由呼叫端關閉，不算使用者自己關閉 */
    @Test
    fun select_選擇另一個幣別_回報代碼而且不算關閉() {
        // Given
        val screen = launch()
        screen.waitForText(PICKER_TITLE)
        composeRule.onNode(isSelected()).assert(hasText(screen.nameOf("KRW")))

        // When
        screen.click(screen.nameOf("JPY"))

        // Then
        screen.waitUntilGone(PICKER_TITLE)
        assertEquals(listOf("JPY"), selections)
        assertEquals(0, dismissCount)
    }

    // spectra-scenario: option-picker / Filter options by search text
    /** 驗證輸入部分的名稱時只留下符合的幣別，英文的選項只顯示代碼也找得到 */
    @Test
    fun search_輸入部分名稱_只列出符合的幣別() {
        // Given
        val screen = launch()
        screen.waitForText(screen.nameOf("TWD"))
        // 少一個字，才不會和選項的文字相同
        val query = currencySearchName("TWD", screen.locale).dropLast(1)

        // When
        screen.type(screen.string(R.string.common_action_action_search), query)

        // Then
        screen.waitUntilGone(screen.nameOf("JPY"))
        assertTrue(screen.isShown(screen.nameOf("TWD")))
    }

    // spectra-scenario: option-picker / Empty state when no options match
    /** 驗證還沒有取得幣別時說明需要連線，不顯示預設的幣別 */
    @Test
    fun empty_沒有幣別_說明需要連線() {
        // Given
        currencyCodes = emptyList()

        // When
        val screen = launch()

        // Then
        screen.waitForText(R.string.orders_edit_label_currencies_available)
        assertTrue(screen.isShown(screen.string(R.string.orders_edit_message_internet_connection_required)))
    }

    /** 驗證使用者以返回鍵關閉時只回報關閉，沒有選定任何幣別 */
    @Test
    fun dismiss_按返回鍵_只回報關閉() {
        // Given
        val screen = launch()
        screen.waitForText(PICKER_TITLE)

        // When
        screen.goBack()

        // Then
        screen.waitUntilGone(PICKER_TITLE)
        assertEquals(1, dismissCount)
        assertEquals(emptyList(), selections)
    }

    /**
     * 開啟選擇器
     *
     * @return 操作畫面的物件，測試結束時關閉
     */
    private fun launch(): ScreenDriver = host.launch(composeRule).also { openedScreen = it }

    /**
     * 一個幣別在選項上的文字
     *
     * @receiver 顯示選擇器的畫面
     * @param currencyCode 幣別代碼
     * @return 依裝置的語言顯示的名稱
     */
    private fun ScreenDriver.nameOf(currencyCode: String): String = currencyName(currencyCode, locale)

    /** 測試共用的名稱 */
    private companion object {

        /** 選擇器的標題 */
        const val PICKER_TITLE = "選擇來源幣別"
    }
}
