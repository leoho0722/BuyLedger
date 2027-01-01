package com.leoho.buyledger.ui.orders

import android.os.Bundle
import android.os.Parcel
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.AICredential
import com.leoho.buyledger.shared.capabilities.AICredentialType
import com.leoho.buyledger.shared.capabilities.AISummaryEmitter
import com.leoho.buyledger.shared.capabilities.AISummaryGenerator
import com.leoho.buyledger.shared.capabilities.AISummaryRequest
import com.leoho.buyledger.shared.capabilities.AISummaryResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.FakeAISummaryGenerator
import com.leoho.buyledger.testing.FakeUserCredentials
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.testing.issuedAICredential
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.AppTab
import org.junit.Rule
import java.util.concurrent.atomic.AtomicInteger
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試從訂單清單開啟 AI 摘要：沒有開啟時的提示、沒有訂單時停用、逐步顯示、取消、重試，以及行程終止後不還原 */
class AISummaryFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "AISummaryFlowTest")

    /** 資料傳送的揭露，摘要的 sheet 開著時一直顯示 */
    private val ScreenDriver.disclosure: String
        get() = string(R.string.ai_summary_message_current_lists_product)

    /** 還在收取文字的說明 */
    private val ScreenDriver.generatingText: String
        get() = string(R.string.ai_summary_label_generating)

    /** 內容由 AI 產生的提醒，完成之後才顯示 */
    private val ScreenDriver.aiNotice: String
        get() = string(R.string.ai_summary_message_content_generated_ai)

    /** 失敗的標題 */
    private val ScreenDriver.failureTitle: String
        get() = string(R.string.ai_summary_label_summary_failed)

    /** 關閉按鈕的文字 */
    private val ScreenDriver.closeLabel: String
        get() = string(R.string.common_action_label_close)

    // spectra-scenario: ai-order-summary / Activate with AI summary disabled
    // spectra-scenario: ai-order-summary / Close the prompt
    /** 驗證沒有開啟 AI 摘要時顯示提示，關閉之後留在清單，而且沒有送出請求 */
    @Test
    fun open_AI未開啟_顯示提示而且可以關閉() {
        // Given
        val generator = FakeAISummaryGenerator()
        val screen = launch(generator, isEnabled = false)
        val message = screen.string(R.string.orders_general_message_enable_ai_item)

        // When
        requestSummary(screen)
        screen.waitForText(message)
        screen.click(screen.closeLabel)

        // Then
        screen.waitUntilGone(message)
        assertTrue(screen.isTagged(BLTestTags.order(SeedFixtures.Orders.FULL_LATEST)))
        assertFalse(screen.isShown(screen.disclosure))
        assertEquals(0, generator.requests.size)
    }

    // spectra-scenario: ai-order-summary / Empty filtered list
    /** 驗證篩選後沒有任何訂單時，AI 摘要的動作停用 */
    @Test
    fun openMenu_篩選後沒有訂單_AI摘要停用() {
        // Given
        val screen = launch(FakeAISummaryGenerator())
        screen.type(screen.orderSearchLabel, "沒有這位客戶")
        screen.waitForText(R.string.orders_list_label_no_matching_orders)

        // When
        screen.clickDescription(screen.string(R.string.orders_detail_label_more_actions))
        val summaryLabel = screen.string(R.string.orders_list_label_ai_summary)
        screen.waitForText(summaryLabel)

        // Then
        composeRule.onNode(hasText(summaryLabel) and hasClickAction()).assertIsNotEnabled()
    }

    // spectra-scenario: ai-order-summary / Activate with AI summary enabled
    // spectra-scenario: ai-order-summary / Stream completion
    /** 驗證開啟 AI 摘要時送出清單的商品明細，顯示完整的摘要，關閉之後回到清單 */
    @Test
    fun open_AI已開啟_顯示摘要而且可以關閉() {
        // Given
        val generator = FakeAISummaryGenerator()
        val screen = launch(generator)

        // When
        requestSummary(screen)
        screen.waitForText(screen.aiNotice)
        val isWholeSummaryShown = screen.isShown(HEADING) && screen.isShown(LAST_ITEM)
        val isGenerating = screen.isShown(screen.generatingText)
        screen.click(screen.closeLabel)

        // Then
        screen.waitUntilGone(screen.disclosure)
        assertTrue(isWholeSummaryShown, "沒有顯示完整的摘要")
        assertFalse(isGenerating, "完成之後仍顯示產生中")
        assertTrue(screen.isTagged(BLTestTags.order(SeedFixtures.Orders.FULL_LATEST)))
        assertEquals(1, generator.requests.size)
        assertTrue(PRODUCT_NAME in generator.requests.single().prompt, "沒有送出清單的商品")
    }

    // spectra-scenario: ai-order-summary / Streaming renders incrementally
    // spectra-scenario: android-app / Streaming a summary
    /** 驗證先顯示收到的第一段與產生中，其餘段落到達之後接在後面 */
    @Test
    fun stream_分段收到文字_逐步接在後面() {
        // Given
        val gate = TestGate().apply { hold() }
        val screen = launch(PausingAISummaryGenerator(gate))
        requestSummary(screen)
        screen.waitForText(HEADING)
        assertTrue(screen.isShown(screen.generatingText))
        assertFalse(screen.isShown(LAST_ITEM))

        // When
        gate.release()

        // Then
        screen.waitForText(LAST_ITEM)
        screen.waitForText(screen.aiNotice)
        assertTrue(screen.isShown(HEADING))
        assertFalse(screen.isShown(screen.generatingText))
    }

    // spectra-scenario: android-app / Closing the sheet cancels the request
    // spectra-scenario: ai-order-summary / Cancel by dismissing the sheet
    /** 驗證產生途中以按鈕、返回鍵或下滑關閉時，請求都會取消，而且不顯示失敗 */
    @Test
    fun close_產生途中以三種方式關閉_取消請求而且不顯示失敗() {
        // Given
        val gate = TestGate().apply { hold() }
        val generator = PausingAISummaryGenerator(gate)
        val screen = launch(generator)
        val dismissals = listOf<() -> Unit>(
            { screen.click(screen.closeLabel) },
            { screen.goBack() },
            { screen.swipeDownSheet() },
        )

        dismissals.forEachIndexed { index, dismiss ->
            requestSummary(screen)
            screen.waitForText(HEADING)
            screen.waitUntil { gate.waitingCount == 1 }

            // When
            dismiss()

            // Then
            screen.waitUntil { gate.waitingCount == 0 }
            screen.waitUntilGone(screen.disclosure)
            assertFalse(screen.isShown(screen.failureTitle))
            assertEquals(index + 1, generator.requestCount)
        }
    }

    /** 驗證產生途中旋轉時保留已經收到的文字，沿用同一個請求直到完成 */
    @Test
    fun rotate_產生途中_沿用同一個請求() {
        // Given
        val gate = TestGate().apply { hold() }
        val generator = PausingAISummaryGenerator(gate)
        val screen = launch(generator)
        requestSummary(screen)
        screen.waitForText(HEADING)

        // When
        screen.rotate()
        screen.waitForText(HEADING)
        gate.release()

        // Then
        screen.waitForText(LAST_ITEM)
        screen.waitForText(screen.aiNotice)
        assertEquals(1, generator.requestCount)
    }

    // spectra-scenario: android-app / The process ended while a summary was open
    /** 驗證摘要開著時行程被系統終止，回來時是訂單清單，不重新產生，保存的狀態也沒有送出的內容 */
    @Test
    fun simulateProcessDeath_摘要開著時行程終止_回到清單而且沒有保存送出的內容() {
        // Given
        val generator = FakeAISummaryGenerator()
        val screen = launch(generator)
        requestSummary(screen)
        screen.waitForText(screen.aiNotice)
        val savedText = savedState(screen)

        // When
        app.simulateProcessDeath()
        screen.waitForDescription(screen.string(R.string.orders_detail_label_more_actions))

        // Then
        assertTrue(screen.staysHidden(screen.disclosure), "又開啟了摘要")
        assertEquals(AppScreenKey.OrderList, screen.topScreen)
        assertEquals(1, generator.requests.size)
        assertTrue(PRODUCT_NAME in generator.requests.single().prompt)
        assertTrue(AppTab.ORDERS.name in savedText, "沒有讀到保存的返回堆疊")
        assertFalse(PRODUCT_NAME in savedText, "保存了送給 AI 的內容")
    }

    /** 驗證連線失敗時說明原因而不顯示收到的部分，重試之後重新產生並顯示摘要 */
    @Test
    fun retry_連線失敗之後_重新產生摘要() {
        // Given
        val generator = FakeAISummaryGenerator(result = AISummaryResult.Failed(NetworkFailure.Transport))
        val screen = launch(generator)
        requestSummary(screen)
        screen.waitForText(R.string.ai_summary_message_connection_problem_occurred)
        assertFalse(screen.isShown(HEADING))

        // When
        generator.result = AISummaryResult.Completed
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText(screen.aiNotice)
        assertTrue(screen.isShown(HEADING))
        assertFalse(screen.isShown(screen.failureTitle))
        assertEquals(2, generator.requests.size)
    }

    // spectra-scenario: api-key-handling / A saved key is used for the summary
    // spectra-scenario: api-key-handling / Clearing the saved key returns to the issued credential
    /** 驗證有自己的金鑰時使用它，清除之後改用後端發放的憑證，不必重新開啟 App */
    @Test
    fun open_清除自己的金鑰前後_依序使用自己的與發放的憑證() {
        // Given
        val generator = FakeAISummaryGenerator()
        val credentials = FakeUserCredentials()
        credentials.saved[OWN_KEY_ACCOUNT] = ownCredential.secret
        val screen = launch(generator, credentials = credentials)

        // When
        requestSummary(screen)
        screen.waitForText(screen.aiNotice)
        screen.click(screen.closeLabel)
        screen.waitUntilGone(screen.disclosure)
        credentials.saved.clear()
        requestSummary(screen)
        screen.waitForText(screen.aiNotice)

        // Then
        assertEquals(listOf(ownCredential, issuedAICredential), generator.requests.map { it.credential })
    }

    // spectra-scenario: api-key-handling / The provider rejects the user's key
    /** 驗證自己的金鑰被拒絕時說明到哪裡更換，不改用後端發放的憑證；換過之後重試就使用新的金鑰 */
    @Test
    fun retry_自己的金鑰被拒絕後更換_使用新的金鑰() {
        // Given
        val generator = FakeAISummaryGenerator(result = AISummaryResult.Failed(NetworkFailure.InvalidKey))
        val credentials = FakeUserCredentials()
        credentials.saved[OWN_KEY_ACCOUNT] = ownCredential.secret
        val screen = launch(generator, credentials = credentials)
        requestSummary(screen)
        screen.waitForText(R.string.ai_summary_message_own_key_rejected)
        val rejectedRequests = generator.requests.map { it.credential }
        val savedAfterRejection = credentials.saved[OWN_KEY_ACCOUNT]

        // When
        val replacement = AICredential(AICredentialType.API_KEY, SecretText("test-own-key-0002"))
        credentials.saved[OWN_KEY_ACCOUNT] = replacement.secret
        generator.result = AISummaryResult.Completed
        screen.click(screen.string(R.string.common_action_button_retry))

        // Then
        screen.waitForText(screen.aiNotice)
        assertEquals(listOf(ownCredential), rejectedRequests)
        assertEquals(ownCredential.secret, savedAfterRejection)
        assertEquals(listOf(ownCredential, replacement), generator.requests.map { it.credential })
    }

    /**
     * 開啟 App 的訂單清單，等到讀完
     *
     * @param generator 產生摘要的替身
     * @param isEnabled 偏好設定是否開啟 AI 摘要
     * @param credentials 自填金鑰的替身，預設沒有金鑰
     * @return 已經列出訂單的畫面，測試結束時關閉
     */
    private fun launch(
        generator: AISummaryGenerator,
        isEnabled: Boolean = true,
        credentials: FakeUserCredentials = FakeUserCredentials(),
    ): ScreenDriver {
        val screen = app.launch(
            SeedProfile.FULL_ORDERS,
            preferences = mapOf(PreferencesCodec.AI_SUMMARY_ENABLED_KEY to isEnabled),
            aiSummary = generator,
            userCredentials = credentials,
        )
        screen.openOrders()
        screen.scrollListToTag(BLTestTags.order(SeedFixtures.Orders.FULL_LATEST))
        return screen
    }

    /**
     * 從清單標題列的選單要求 AI 摘要
     *
     * @param screen 顯示著訂單清單的畫面
     */
    private fun requestSummary(screen: ScreenDriver) {
        screen.clickDescription(screen.string(R.string.orders_detail_label_more_actions))
        screen.click(screen.string(R.string.orders_list_label_ai_summary))
    }

    /**
     * 系統終止行程之前會保存的全部內容
     *
     * @param screen 開著的畫面
     * @return 保存的位元組，字串以 UTF-16 保存，所以照這個編碼轉成可以搜尋的文字
     */
    private fun savedState(screen: ScreenDriver): String {
        val activity = screen.activity
        val bundle = Bundle()
        screen.onMain { InstrumentationRegistry.getInstrumentation().callActivityOnSaveInstanceState(activity, bundle) }
        val parcel = Parcel.obtain()
        try {
            parcel.writeBundle(bundle)
            return parcel.marshall().toString(Charsets.UTF_16LE)
        } finally {
            parcel.recycle()
        }
    }

    /** 測試共用的內容 */
    private companion object {

        /** 清單裡一筆訂單的商品，會送給 AI */
        const val PRODUCT_NAME = "Gentle Monster Her 02"

        /** 預設供應商的帳號名稱 */
        const val OWN_KEY_ACCOUNT = "anthropic"

        /** 自己的金鑰，不是真的 */
        val ownCredential = AICredential(AICredentialType.API_KEY, SecretText("test-own-key-0001"))

        /** 第一段摘要的標題，不含 Markdown 的記號 */
        const val HEADING = "商品明細總結"

        /** 最後一段摘要顯示的文字 */
        const val LAST_ITEM = "金額區間：單價集中在 NT$300–1,200"
    }
}

/**
 * 先送出第一段，等關卡放行再送出其餘段落的 AI 摘要；段落和 [FakeAISummaryGenerator] 相同
 *
 * @property gate 送出第一段之後等待的關卡
 */
private class PausingAISummaryGenerator(private val gate: TestGate) : AISummaryGenerator {

    /** 要求過幾次 */
    val requestCount: Int
        get() = requests.get()

    /** 目前的次數 */
    private val requests = AtomicInteger()

    /**
     * 送出第一段，等關卡放行再送出其餘段落
     *
     * @param request 不使用
     * @param emitter 接收段落的物件
     * @return 一律是完成
     */
    override suspend fun generate(request: AISummaryRequest, emitter: AISummaryEmitter): AISummaryResult {
        requests.incrementAndGet()
        val chunks = FakeAISummaryGenerator.defaultChunks
        emitter.emit(chunks.first())
        gate.await()
        chunks.drop(1).forEach(emitter::emit)
        return AISummaryResult.Completed
    }

    /**
     * 這個平台能不能產生摘要
     *
     * @return 一律為 `true`
     */
    override fun isAvailable(): Boolean = true
}
