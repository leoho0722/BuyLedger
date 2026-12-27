package com.leoho.buyledger.ui.settings

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.FakeAiSummaryGenerator
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.testing.openSettings
import com.leoho.buyledger.ui.components.BLTestTags
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import org.junit.Rule

/** 驗證 AI 摘要揭露的欄位和實際送出的提示相同；提示多送或少送內容時，逐字比對會失敗 */
class AiSummaryDisclosureTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "AiSummaryDisclosureTest")

    // spectra-scenario: telemetry-transparency / The setting names the recipient before it is turned on
    /** 驗證還沒開啟 AI 摘要時，設定頁已經寫明會送出的欄位與供應商 */
    @Test
    fun openSettings_還沒開啟AI摘要_寫明送出的欄位與供應商() {
        // Given
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.setAppLanguage("zh-Hant-TW")

        // When
        screen.openSettings()

        // Then
        assertTrue(screen.isShown(SETTING_NOTE), "沒有顯示說明：${screen.texts}")
    }

    // spectra-scenario: telemetry-transparency / The disclosure enumerates the actual fields
    // spectra-scenario: telemetry-transparency / Changing the payload requires changing the disclosure
    /** 驗證揭露寫明類別、品名、數量、單價與幣別，提示也只帶有這些欄位，沒有客戶姓名與開團 */
    @Test
    fun requestSummary_訂單有客戶與開團_提示只有揭露寫明的欄位() {
        // Given
        val generator = FakeAiSummaryGenerator()
        val screen = app.launch(
            SeedProfile.CAMPAIGNS_WITH_ORDERS,
            preferences = mapOf(PreferencesCodec.AI_SUMMARY_ENABLED_KEY to true),
            aiSummary = generator,
        )
        screen.setAppLanguage("zh-Hant-TW")
        screen.openOrders()
        screen.scrollListToTag(BLTestTags.order(SeedFixtures.Orders.FULL_LATEST))

        // When
        screen.clickDescription(screen.string(R.string.orders_detail_label_more_actions))
        screen.click(screen.string(R.string.orders_list_label_ai_summary))
        screen.waitForText(DISCLOSURE)
        screen.waitUntil { generator.requests.size == 1 }

        // Then
        assertTrue(screen.isShown(DISCLOSURE), "沒有顯示揭露：${screen.texts}")
        assertEquals(EXPECTED_PROMPT, generator.requests.single().prompt)
    }

    /** 預期的文字 */
    private companion object {

        /** 摘要畫面寫明會送出的欄位 */
        const val DISCLOSURE = "目前列表的商品明細 (類別、品名、數量、單價、幣別) 會送往第三方雲端服務；不含客戶姓名。"

        /** 設定頁的開關下方寫明會送出的欄位與供應商 */
        const val SETTING_NOTE = "開啟後，在「訂單」分頁點「AI 總結」，會把目前篩選的商品明細 (類別、品名、數量、單價、幣別) " +
            "傳給 Anthropic 產生總結；不含客戶姓名、備註和照片。"

        /** `CAMPAIGNS_WITH_ORDERS` 的清單由新到舊的商品明細，每行只有揭露的五個欄位 */
        val ITEM_LINES = listOf(
            "- [美妝] Tamburins 香水 Chamo 50ml x1 @ 95000 KRW",
            "- [美妝] Gentle Monster Her 02 x1 @ 295000 KRW",
            "- [服飾] Snidel 春季針織外套 (M) x1 @ 18700 JPY",
            "- [精品] Polène Numéro Un Nano 米色 x1 @ 390 EUR",
            "- [美妝] Sulwhasoo 滋陰生 60ml x1 @ 27000 JPY",
            "- [美妝] Innisfree 綠茶精華 80ml x1 @ 4500 JPY",
            "- [美妝] Le Labo Santal 33 50ml x1 @ 218 USD",
            "- [服飾] Adererror 標準 Logo Tee 黑 x2 @ 89000 KRW",
            "- [美妝、服飾] Hince 絲絨唇釉 #07 x1 @ 22000 KRW",
            "- [美妝、服飾] Matin Kim 寬版牛仔褲 (S) x1 @ 79000 KRW",
            "- [美妝] Aesop Rōzu Eau de Parfum 50ml x1 @ 220000 KRW",
            "- [美妝] Hera Black Cushion #21 x2 @ 68000 KRW",
        )

        /** 完整的提示 */
        val EXPECTED_PROMPT =
            "你是個人代購 App 的分析助理。以下是目前訂單列表的商品明細(涵蓋目前列表所有類別)，" +
                "每行格式為「- [類別] 商品名稱 x數量 @ 單價 幣別」：\n\n" +
                ITEM_LINES.joinToString("\n") +
                "\n\n請用正體中文、以 Markdown 格式總結這些商品明細，內容包含：\n" +
                "- 一個 `##` 層級的標題\n" +
                "- 各品項的品名以及購買的總數量 (如果品名有編號的話，請照編號排序；如果沒有編號的話，請照字母順序排序)\n\n" +
                "請以條列與粗體強調重點，全文控制在約 200–300 字。只根據上面提供的資料作答，不要杜撰未出現的商品、數字或結論。"
    }
}
