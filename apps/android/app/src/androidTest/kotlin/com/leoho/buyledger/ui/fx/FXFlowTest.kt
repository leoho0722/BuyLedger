package com.leoho.buyledger.ui.fx

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.testing.MockExchangeRates
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.TestProcess
import com.leoho.buyledger.testing.launchMainActivity
import com.leoho.buyledger.testing.openExchangeRates
import com.leoho.buyledger.testing.openTab
import com.leoho.buyledger.testing.withMockPlatform
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatNumber
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.navigation.AppTab
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試從更多分頁開啟的匯率工具：換算、選擇幣別、旋轉與讀取失敗；匯率由替身提供 */
class FXFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule
    val composeRule = createEmptyComposeRule()

    /** 和裝置上的 App 隔離的安裝 */
    private val installation = TestInstallation("FXFlowTest")

    /** 匯率回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 固定的匯率 */
    private val rates = MockExchangeRates(gate = gate)

    /** 目前的畫面 */
    private var openedScreen: ScreenDriver? = null

    /** 關閉畫面並刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        gate.release()
        openedScreen?.close()
        installation.delete()
    }

    // spectra-scenario: text-input-ergonomics / An outside value change replaces the field text
    /** 驗證點選常用的金額時，欄位換成該金額並重新換算 */
    @Test
    fun click_快捷金額_欄位顯示該金額() {
        // Given
        val screen = launch()
        val initialAmount = screen.fieldText(screen.amountLabel)

        // When
        screen.scrollAndClick(formatNumber("50000", fractionDigits = 0..0))

        // Then
        screen.waitForText(formatTwd("1140", screen.locale))
        assertEquals("150000", initialAmount)
        assertEquals("50000", screen.fieldText(screen.amountLabel))
    }

    /** 驗證選擇美元後輸入金額時，以美元的匯率換算 */
    @Test
    fun type_選美元後輸入金額_依固定匯率換算() {
        // Given
        val screen = launch()
        val pickerTitle = screen.openCurrencyPicker()
        screen.revealAndClick(currencyName("USD", screen.locale))
        screen.waitUntilGone(pickerTitle)

        // When
        screen.type(screen.amountLabel, "1000")

        // Then
        screen.waitForText(formatTwd("32468", screen.locale))
        assertTrue(screen.texts.any { it.startsWith("1 USD = ") }, "沒有顯示美元的匯率：${screen.texts}")
    }

    /** 驗證收起鍵盤後再輸入一次相同的金額時取代原值，結果只算一次 */
    @Test
    fun type_輸入兩次相同金額_結果只算一次() {
        // Given
        val screen = launch()

        // When
        repeat(2) {
            screen.type(screen.amountLabel, "1000")
            screen.pressImeAction(screen.amountLabel)
        }

        // Then
        screen.waitForText(formatTwd("23", screen.locale))
        assertEquals("1000", screen.fieldText(screen.amountLabel))
    }

    /** 驗證輸入期間旋轉時焦點與內容都保留，可以接著輸入 */
    @Test
    fun rotate_輸入金額後_焦點與內容保留而且可以續打() {
        // Given
        val screen = launch()
        screen.type(screen.amountLabel, "1")

        // When
        screen.rotate()
        val isFocused = screen.isFocused(screen.amountLabel)
        screen.type(screen.amountLabel, "0")

        // Then
        assertTrue(isFocused, "旋轉後金額欄失去焦點")
        assertEquals("10", screen.fieldText(screen.amountLabel))
    }

    /** 驗證收起鍵盤後旋轉時內容保留，鍵盤不會再彈出 */
    @Test
    fun rotate_收起鍵盤後_鍵盤保持收起而且內容保留() {
        // Given
        val screen = launch()
        screen.type(screen.amountLabel, "1")
        screen.pressImeAction(screen.amountLabel)

        // When
        screen.rotate()

        // Then
        assertEquals("1", screen.fieldText(screen.amountLabel))
        assertFalse(screen.isFocused(screen.amountLabel), "旋轉後金額欄重新取得焦點")
        assertFalse(screen.isKeyboardShown(), "旋轉後鍵盤又彈出")
    }

    /** 驗證沒有選擇幣別就滑掉選擇器時，還能再開啟一次 */
    @Test
    fun openCurrencyPicker_沒有選取就關閉_可以再開啟() {
        // Given
        val screen = launch()
        val pickerTitle = screen.openCurrencyPicker()

        // When
        screen.swipeDownSheet()
        screen.waitUntilGone(pickerTitle)
        screen.openCurrencyPicker()

        // Then
        assertTrue(screen.isShown(currencyName("USD", screen.locale)))
    }

    // spectra-scenario: honest-state-feedback / Switching tabs during a tool's exchange rate read keeps the read result
    /** 驗證讀取期間切到別的分頁再回來時照常顯示失敗，之後可以重試 */
    @Test
    fun selectTab_讀取中切走再切回_顯示失敗而且可以重試() {
        // Given
        rates.failure = NetworkFailure.Transport
        gate.hold()
        val screen = launch()
        val loading = screen.string(R.string.fx_rates_label_updating_exchange_rates)
        val failure = screen.string(R.string.fx_rates_message_network_error_occurred)
        screen.waitForText(loading)

        // When
        screen.openTab(AppTab.DASHBOARD)
        screen.waitUntilGone(screen.string(R.string.settings_more_label_exchange_rates))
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

    /** 驗證還沒有匯率就讀取失敗時，換算結果與每個匯率都是「—」，不顯示任何金額 */
    @Test
    fun launch_沒有匯率而且讀取失敗_不顯示任何金額() {
        // Given
        rates.failure = NetworkFailure.Transport

        // When
        val screen = launch()
        screen.waitForText(R.string.fx_rates_message_network_error_occurred)

        // Then
        assertTrue(screen.isShown("—"), "沒有「—」：${screen.texts}")
        assertTrue(screen.isShown(screen.string(R.string.fx_rates_label_conversion_rate, "KRW", "—")))
        assertTrue(screen.isShown(screen.string(R.string.fx_rates_label_not_connected)))
        assertFalse(screen.texts.any { '$' in it }, "沒有匯率時顯示了金額：${screen.texts}")
    }

    // spectra-scenario: backend-client-access / The backend has moved to another provider
    // spectra-scenario: backend-client-access / The response names no provider
    /** 驗證橫幅與每一列都顯示回應寫的來源與匯率的時間；回應沒有寫來源時只顯示時間 */
    @Test
    fun launch_讀到匯率_有來源才顯示來源() {
        for (source in listOf("Example Rates", null)) {
            // Given
            val screen = launch(MockExchangeRates(source = source))
            val time = formatDate(
                SeedFixtures.NOW.toEpochMilliseconds(),
                DateStyle.RATE_TIME,
                TestProcess.TIME_ZONE,
                screen.locale,
            )

            // Then
            val (message, label) = if (source == null) {
                screen.string(R.string.fx_rates_message_updated_timestamp, time) to time
            } else {
                screen.string(R.string.fx_rates_message_source_timestamp, source, time) to
                    screen.string(R.string.fx_rates_label_source_timestamp, source, time)
            }
            screen.waitForText(message)
            assertTrue(screen.isShown(label), "每一列沒有「$label」：${screen.texts}")
            screen.close()
            openedScreen = null
            installation.stop()
        }
    }

    // spectra-scenario: backend-client-access / An Android app that Google Play did not install
    /** 驗證每一種失敗都說明原因，讀取成功之後才換算 */
    @Test
    fun retry_每次失敗的原因不同_說明跟著改變直到成功() {
        // Given
        rates.failure = NetworkFailure.Transport
        val screen = launch()
        screen.waitForText(R.string.fx_rates_message_network_error_occurred)
        val messages = listOf(
            NetworkFailure.Http(statusCode = 503) to screen.string(R.string.fx_rates_message_http_error_code, 503),
            NetworkFailure.Decoding to screen.string(R.string.fx_rates_message_exchangerate_data_invalid),
            NetworkFailure.AppVerificationFailed to screen.string(R.string.fx_rates_message_app_verification_failed),
            NetworkFailure.Unclassified to screen.string(R.string.fx_rates_message_rates_unavailable),
        )

        // When
        messages.forEach { (failure, message) ->
            rates.failure = failure
            screen.click(screen.string(R.string.common_action_button_retry))
            screen.waitForText(message)
        }
        rates.failure = null
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText(formatTwd("3420", screen.locale))
        assertFalse(screen.isShown(messages.last().second))
    }

    /**
     * 開啟 App 的匯率工具
     *
     * @param provider 匯率的替身
     * @return 顯示著匯率工具的畫面，測試結束時關閉
     */
    private fun launch(provider: MockExchangeRates = rates): ScreenDriver {
        installation.start(overrides = { withMockPlatform(rates = provider) })
        val screen = composeRule.launchMainActivity().also { openedScreen = it }
        screen.openExchangeRates()
        return screen
    }

    /**
     * 開啟來源幣別的選擇器
     *
     * @receiver 顯示著匯率工具的畫面
     * @return 選擇器的標題
     */
    private fun ScreenDriver.openCurrencyPicker(): String {
        scrollAndClick(string(R.string.fx_rates_label_source_currency))
        return string(R.string.fx_rates_label_select_source_currency).also { waitForText(it) }
    }

    /** 金額欄位朗讀的名稱 */
    private val ScreenDriver.amountLabel: String
        get() = string(R.string.fx_rates_action_enter_amount)
}
