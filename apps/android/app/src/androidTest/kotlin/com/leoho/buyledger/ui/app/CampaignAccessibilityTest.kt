package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openCampaigns
import com.leoho.buyledger.ui.campaigns.editShownCampaign
import com.leoho.buyledger.ui.campaigns.openKoreaCampaign
import com.leoho.buyledger.ui.format.formatTwd
import kotlin.test.Test
import org.junit.Rule

/** 測試開團的每個畫面都點得到、朗讀得出名稱，字級兩倍時金額、狀態與主要按鈕也看得完整 */
class CampaignAccessibilityTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "CampaignAccessibilityTest")

    /** 驗證開團清單的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_開團清單_夠大而且有名稱() {
        // When
        val screen = launchCampaigns()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證開團詳情的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_開團詳情_夠大而且有名稱() {
        // Given
        val screen = launchCampaigns()

        // When
        screen.openKoreaCampaign()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證展開客戶的分貨之後，收款按鈕等每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_展開客戶的分貨_夠大而且有名稱() {
        // Given
        val screen = launchCampaigns()
        screen.openKoreaCampaign()

        // When
        screen.scrollAndClick(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
        screen.waitForText(R.string.orders_filter_status_pending_payment)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證編輯開團的表單每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_編輯開團_夠大而且有名稱() {
        // Given
        val screen = launchCampaigns()
        screen.openKoreaCampaign()

        // When
        screen.editShownCampaign()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證字級兩倍時，清單上的名稱、狀態、筆數與應收都沒有被截斷 */
    @Test
    fun layout_開團清單字級兩倍_狀態與金額沒有被截斷() {
        // Given
        val screen = launchCampaigns()

        // When
        screen.setFontScale(2f)
        screen.waitForText(SeedFixtures.Campaigns.KOREA_NAME)

        // Then
        val receivable = formatTwd("16780", screen.locale)
        val figures = R.plurals.common_general_label_ld_orders2
        screen.assertNotTruncated(SeedFixtures.Campaigns.KOREA_NAME)
        screen.assertNotTruncated(screen.string(R.string.common_general_label_active))
        screen.assertNotTruncated(screen.activity.resources.getQuantityString(figures, 3, "3", receivable))
    }

    /** 驗證字級兩倍時，詳情的狀態、結算的金額與收款按鈕都捲動得到而且沒有被截斷 */
    @Test
    fun layout_開團詳情字級兩倍_狀態金額與按鈕沒有被截斷() {
        // Given
        val screen = launchCampaigns()
        screen.openKoreaCampaign()

        // When
        screen.setFontScale(2f)
        screen.waitForText(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
        screen.scrollAndClick(SeedFixtures.Campaigns.KOREA_UNPAID_CUSTOMER)
        screen.waitForText(R.string.orders_filter_status_pending_payment)

        // Then
        screen.assertNotTruncated(screen.string(R.string.common_general_label_active))
        // 應收、已收與待收
        listOf("16780", "11800", "4980").forEach { amount ->
            screen.assertNotTruncated(formatTwd(amount, screen.locale))
        }
        screen.assertNotTruncated(screen.string(R.string.orders_filter_status_pending_payment))
    }

    /** 驗證字級兩倍時，表單的狀態、提醒開關與儲存按鈕都捲動得到而且沒有被截斷 */
    @Test
    fun layout_編輯開團字級兩倍_狀態與按鈕沒有被截斷() {
        // Given
        val screen = launchCampaigns()
        screen.openKoreaCampaign()
        screen.editShownCampaign()

        // When
        screen.setFontScale(2f)
        screen.waitForDescription(screen.string(R.string.orders_detail_label_campaign_name))

        // Then
        listOf(
            R.string.common_general_label_active,
            R.string.campaigns_detail_label_order_reminder,
            R.string.orders_edit_button_save,
        ).forEach { screen.assertNotTruncated(screen.string(it)) }
    }

    /**
     * 開啟 App 的開團清單，等到開團出現
     *
     * @return 操作畫面的物件
     */
    private fun launchCampaigns(): ScreenDriver {
        val screen = app.launch(SeedProfile.CAMPAIGNS_WITH_ORDERS)
        screen.openCampaigns()
        screen.waitForText(SeedFixtures.Campaigns.KOREA_NAME)
        return screen
    }
}
