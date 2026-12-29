package com.leoho.buyledger.ui.app

import androidx.annotation.StringRes
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openFeeItems
import com.leoho.buyledger.testing.openLookups
import com.leoho.buyledger.ui.lookups.editRow
import org.junit.Rule
import kotlin.test.Test

/** 測試五種主檔的清單與表單都點得到，而且朗讀得出名稱 */
class LookupAccessibilityTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "LookupAccessibilityTest")

    /** 驗證訂單來源的清單與有費用的表單，每個觸控目標都夠大而且有名稱 */
    @Test
    fun touchTargets_訂單來源_清單與表單都夠大而且有名稱() {
        assertListAndForm(SeedFixtures.Lookups.SHOPEE) { openLookups(LookupKind.ORDER_SOURCE) }
    }

    /** 驗證商品類別的清單與表單，每個觸控目標都夠大而且有名稱 */
    @Test
    fun touchTargets_商品類別_清單與表單都夠大而且有名稱() {
        assertListAndForm(SeedFixtures.Lookups.CATEGORIES.first(), R.string.orders_lookup_label_rename) {
            openLookups(LookupKind.CATEGORY)
        }
    }

    /** 驗證付款方式的清單與表單，每個觸控目標都夠大而且有名稱 */
    @Test
    fun touchTargets_付款方式_清單與表單都夠大而且有名稱() {
        assertListAndForm(SeedFixtures.Lookups.CREDIT_CARD) { openLookups(LookupKind.PAYMENT_METHOD) }
    }

    /** 驗證對帳狀態的清單與表單，每個觸控目標都夠大而且有名稱 */
    @Test
    fun touchTargets_對帳狀態_清單與表單都夠大而且有名稱() {
        assertListAndForm(SeedFixtures.Lookups.RECONCILIATION_STATUSES.first(), R.string.orders_lookup_label_rename) {
            openLookups(LookupKind.RECONCILIATION_STATUS)
        }
    }

    /** 驗證費用項目的清單與表單，每個觸控目標都夠大而且有名稱 */
    @Test
    fun touchTargets_費用項目_清單與表單都夠大而且有名稱() {
        assertListAndForm(SeedFixtures.Lookups.CARD_FEE) { openFeeItems() }
    }

    /**
     * 確認一種主檔的清單，再確認其中一列的修改表單
     *
     * @param name 要修改的那一列的名稱
     * @param actionId 選單裡修改動作的字串資源
     * @param openList 從更多分頁開啟這種主檔的清單
     */
    private fun assertListAndForm(
        name: String,
        @StringRes actionId: Int = R.string.common_action_button_edit,
        openList: ScreenDriver.() -> Unit,
    ) {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)

        // When
        screen.openList()
        screen.waitForText(name)

        // Then
        screen.assertTouchTargets()

        // When
        screen.editRow(name, actionId)

        // Then
        screen.assertTouchTargets()
    }
}
