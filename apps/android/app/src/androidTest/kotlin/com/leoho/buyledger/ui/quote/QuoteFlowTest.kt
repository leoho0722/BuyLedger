package com.leoho.buyledger.ui.quote

import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.testing.FakeExchangeRates
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openQuote
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.testing.withFakePlatform
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.navigation.AppTab
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.Rule

/** 測試從更多分頁開啟的報價試算：輸入、選擇幣別、旋轉與讀取失敗；匯率由替身提供 */
class QuoteFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("QuoteFlowTest")

    /** 匯率回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 固定的匯率 */
    private val rates = FakeExchangeRates(gate = gate)

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        gate.release()
        openedScreen?.close()
        installation.delete()
    }

    // spectra-scenario: text-input-ergonomics / Typing updates dependent results before editing ends
    /** 驗證輸入商品定價時，不必收起鍵盤就更新建議售價 */
    @Test
    fun type_輸入本金還沒失焦_建議售價已經更新() {
        // Given
        val screen = launch()
        val initialPrice = screen.fieldText(screen.itemPriceLabel)

        // When
        screen.type(screen.itemPriceLabel, "1000")
        composeRule.waitForSuggestedPrice(screen, "30")

        // Then
        assertEquals("0", initialPrice)
        assertTrue(screen.isFocused(screen.itemPriceLabel), "商品定價失去焦點")
    }

    // spectra-scenario: text-input-ergonomics / Typing replaces an existing value
    /** 驗證收起鍵盤後點選欄位左側再輸入時取代原值，建議售價跟著更新 */
    @Test
    fun type_重新輸入本金_取代原值並更新建議售價() {
        // Given
        val screen = launch()
        screen.type(screen.itemPriceLabel, "2500")
        screen.pressImeAction(screen.itemPriceLabel)
        composeRule.waitForSuggestedPrice(screen, "60")

        // When
        screen.tapFieldStart(screen.itemPriceLabel)
        screen.type(screen.itemPriceLabel, "1000")

        // Then
        composeRule.waitForSuggestedPrice(screen, "30")
        assertEquals("1000", screen.fieldText(screen.itemPriceLabel))
    }

    /** 驗證選擇美元後選擇器關閉，來源幣別換成美元 */
    @Test
    fun selectCurrency_選美元_關閉選擇器而且來源幣別是美元() {
        // Given
        val screen = launch()
        val pickerTitle = screen.openCurrencyPicker()

        // When
        screen.revealAndClick(currencyName("USD", screen.locale))

        // Then
        screen.waitUntilGone(pickerTitle)
        assertSourceCurrency(screen, "USD")
    }

    /** 驗證沒有選擇幣別就滑掉選擇器時幣別不變，而且還能開啟其他選擇器 */
    @Test
    fun openPicker_幣別沒有選取就關閉_幣別不變而且可以開其他選擇器() {
        // Given
        val screen = launch()
        val pickerTitle = screen.openCurrencyPicker()

        // When
        screen.swipeDownSheet()
        screen.waitUntilGone(pickerTitle)

        // Then
        assertSourceCurrency(screen, "KRW")
        screen.openQuotePicker(
            rowId = R.string.orders_detail_label_order_source,
            titleId = R.string.orders_edit_label_select_order_source,
        )
    }

    /** 驗證輸入期間旋轉時焦點與內容都保留，可以接著輸入 */
    @Test
    fun rotate_輸入本金後_焦點與內容保留而且可以續打() {
        // Given
        val screen = launch()
        screen.type(screen.itemPriceLabel, "1")

        // When
        screen.rotate()
        val isFocused = screen.isFocused(screen.itemPriceLabel)
        screen.type(screen.itemPriceLabel, "0")

        // Then
        assertTrue(isFocused, "旋轉後商品定價失去焦點")
        assertEquals("10", screen.fieldText(screen.itemPriceLabel))
    }

    /** 驗證收起鍵盤後旋轉時內容保留，鍵盤不會再彈出 */
    @Test
    fun rotate_收起鍵盤後_鍵盤保持收起而且內容保留() {
        // Given
        val screen = launch()
        screen.type(screen.itemPriceLabel, "1")
        screen.pressImeAction(screen.itemPriceLabel)

        // When
        screen.rotate()

        // Then
        assertEquals("1", screen.fieldText(screen.itemPriceLabel))
        assertFalse(screen.isFocused(screen.itemPriceLabel), "旋轉後商品定價重新取得焦點")
        assertFalse(screen.isKeyboardShown(), "旋轉後鍵盤又彈出")
    }

    // spectra-scenario: honest-state-feedback / Switching tabs during a tool's exchange rate read keeps the read result
    /** 驗證讀取期間切到別的分頁再回來時照常顯示失敗，之後可以重試 */
    @Test
    fun selectTab_讀取中切走再切回_顯示失敗而且可以重試() {
        // Given
        rates.failure = NetworkFailure.Transport
        gate.hold()
        val screen = launch()
        val loading = screen.string(R.string.quote_calculator_label_loading_exchange_rates)
        val failure = screen.string(R.string.quote_calculator_message_network_error_occurred)
        screen.waitForText(loading)

        // When
        screen.openTab(AppTab.DASHBOARD)
        screen.waitUntilGone(screen.string(R.string.settings_more_label_quote_calculator))
        screen.openTab(AppTab.MORE)
        screen.waitForText(loading)
        gate.release()
        screen.waitForText(failure)
        // 之後再有讀取時會停在關卡，看得出來
        gate.hold()
        val staysFailed = screen.staysHidden(loading)
        val repeatedReadCount = gate.waitingCount
        screen.click(screen.string(R.string.common_action_button_retry))
        screen.waitForText(loading)
        gate.release()

        // Then
        screen.waitForText(failure)
        assertTrue(staysFailed, "顯示失敗之後又回到載入中")
        assertEquals(0, repeatedReadCount, "失敗之後又自己讀了一次")
    }

    /** 驗證還沒有匯率時建議售價是「—」，成本明細說明需要連線；每一種失敗都說明原因，讀取成功之後才算出售價 */
    @Test
    fun retry_沒有匯率而且失敗的原因不同_成功之後才算出售價() {
        // Given
        rates.failure = NetworkFailure.Transport
        val screen = launch()
        screen.waitForText(R.string.quote_calculator_message_network_error_occurred)
        composeRule.waitForSuggestedPrice(screen, price = null)
        val explainsBreakdown =
            screen.isShown(screen.string(R.string.quote_calculator_message_network_connection_needed))
        screen.type(screen.itemPriceLabel, "1000")
        val messages = listOf(
            NetworkFailure.Http(statusCode = 503) to
                screen.string(R.string.quote_calculator_message_http_error_code, 503),
            NetworkFailure.Decoding to screen.string(R.string.quote_calculator_message_exchangerate_data_invalid),
            NetworkFailure.AppVerificationFailed to
                screen.string(R.string.quote_calculator_message_app_verification_failed),
            NetworkFailure.Unclassified to
                screen.string(R.string.quote_calculator_message_suggested_price_unavailable),
        )

        // When
        messages.forEach { (failure, message) ->
            rates.failure = failure
            screen.scrollAndClick(screen.string(R.string.common_action_button_retry))
            screen.waitForText(message)
        }
        composeRule.waitForSuggestedPrice(screen, price = null)
        rates.failure = null
        screen.scrollAndClick(screen.string(R.string.common_action_button_retry))

        // Then
        composeRule.waitForSuggestedPrice(screen, "30")
        assertTrue(explainsBreakdown, "沒有匯率時沒有說明為什麼不能拆解成本")
    }

    /**
     * 開啟 App 的報價試算
     *
     * @return 顯示著報價試算的畫面，測試結束時關閉
     */
    private fun launch(): ScreenDriver {
        installation.start(overrides = { withFakePlatform(rates = rates) })
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.openQuote()
        return screen
    }

    /**
     * 開啟來源幣別的選擇器
     *
     * @receiver 顯示著報價試算的畫面
     * @return 選擇器的標題
     */
    private fun ScreenDriver.openCurrencyPicker(): String = openQuotePicker(
        rowId = R.string.fx_rates_label_source_currency,
        titleId = R.string.fx_rates_label_select_source_currency,
    )

    /**
     * 確認來源幣別那一列目前的幣別
     *
     * @param screen 顯示著報價試算的畫面
     * @param currencyCode 幣別代碼
     */
    private fun assertSourceCurrency(screen: ScreenDriver, currencyCode: String) {
        val label = screen.string(R.string.fx_rates_label_source_currency)
        composeRule
            .onNode(hasText(label) and hasStateDescription(currencyCode))
            .assert(hasText(currencyName(currencyCode, screen.locale)))
    }
}
