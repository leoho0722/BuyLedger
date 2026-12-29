package com.leoho.buyledger.ui.app

import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.openOrder
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.orders.addPhotosElsewhere
import com.leoho.buyledger.ui.orders.chargedAmountLabel
import com.leoho.buyledger.ui.orders.customerNameLabel
import com.leoho.buyledger.ui.orders.enterOrderSelection
import com.leoho.buyledger.ui.orders.openBlankForm
import com.leoho.buyledger.ui.orders.openFilterSheet
import com.leoho.buyledger.ui.orders.openOrderDetail
import com.leoho.buyledger.ui.orders.openOrderForm
import com.leoho.buyledger.ui.orders.present
import com.leoho.buyledger.ui.orders.scrollToPhotos
import com.leoho.buyledger.ui.orders.selectedCountText
import com.leoho.buyledger.ui.orders.tapOrder
import com.leoho.buyledger.ui.orders.thumbnails
import com.leoho.buyledger.ui.orders.waitForFocusedForm
import com.leoho.buyledger.ui.orders.waitForOrderCount
import com.leoho.buyledger.ui.orders.waitForThumbnails
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試訂單的每個畫面都點得到、朗讀得出名稱，字級兩倍時金額、狀態與主要按鈕也看得完整 */
class OrderAccessibilityTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderAccessibilityTest")

    /** 驗證訂單清單的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_訂單清單_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)

        // When
        screen.openOrders()
        screen.waitForOrderCount(8)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證多選並選取一筆時，每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_多選時選取一筆_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        screen.waitForOrderCount(8)
        screen.enterOrderSelection()

        // When
        screen.tapOrder(SeedFixtures.Orders.FULL_LATEST)
        screen.waitForText(screen.selectedCountText(1))

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證篩選面板的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_篩選面板_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        screen.openOrders()
        screen.waitForOrderCount(10)

        // When
        screen.openFilterSheet()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證訂單詳情的每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_訂單詳情_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)

        // When
        screen.openOrder(SeedFixtures.Orders.FULL_LATEST)
        screen.waitForText(CUSTOMER_NAME)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證新增訂單的表單每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_新增訂單_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)

        // When
        screen.openBlankForm()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證編輯有照片的訂單時每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_編輯有照片的訂單_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.PHOTOS)

        // When
        screen.openOrderForm(SeedFixtures.Orders.WITH_PHOTOS)
        composeRule.waitForThumbnails(screen, count = 5)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證檢視照片時每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_檢視照片_夠大而且有名稱() {
        // Given
        val screen = app.launch(SeedProfile.PHOTOS)
        screen.openOrderForm(SeedFixtures.Orders.WITH_PHOTOS)
        composeRule.waitForThumbnails(screen, count = 5)

        // When
        composeRule.scrollToPhotos(screen)
        composeRule.thumbnails(screen)[1].performScrollTo().performClick()
        screen.waitForText("2/5")

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證選擇要合併的訂單時每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_選擇要合併的訂單_夠大而且有名稱() {
        // When
        val screen = launchMerge()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證選擇要保留的照片時每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_選擇要保留的照片_夠大而且有名稱() {
        // When
        val screen = launchPhotoSelection()

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證 AI 摘要完成之後每個觸控目標都夠大，而且朗讀得出名稱 */
    @Test
    fun touchTargets_AI摘要_夠大而且有名稱() {
        // Given
        val screen = app.launch(
            SeedProfile.FULL_ORDERS,
            preferences = mapOf(PreferencesCodec.AI_SUMMARY_ENABLED_KEY to true),
        )
        screen.openOrders()
        screen.waitForOrderCount(8)

        // When
        screen.clickDescription(screen.string(R.string.orders_detail_label_more_actions))
        screen.click(screen.string(R.string.orders_list_label_ai_summary))
        screen.waitForText(R.string.ai_summary_message_content_generated_ai)

        // Then
        screen.assertTouchTargets()
    }

    /** 驗證字級兩倍時，表單的金額、狀態與按鈕都捲動得到而且沒有被截斷 */
    @Test
    fun layout_訂單表單字級兩倍_金額狀態與按鈕沒有被截斷() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.FULL_LATEST)

        // When
        screen.setFontScale(2f)
        screen.waitForDescription(screen.customerNameLabel)

        // Then
        val itemCostLabel = screen.string(R.string.orders_edit_label_item_cost)
        assertEquals("11800", screen.fieldText(screen.chargedAmountLabel))
        screen.assertFieldNotTruncated(screen.chargedAmountLabel)
        assertEquals("8892", screen.fieldText(itemCostLabel))
        screen.assertFieldNotTruncated(itemCostLabel)
        listOf(
            OrderStatus.SHIPPING.titleId,
            R.string.orders_filter_status_pending_payment,
            R.string.orders_general_status_received,
            R.string.orders_lookup_label_add_fee,
            R.string.orders_edit_label_add_item,
            R.string.orders_edit_label_add_photos,
            R.string.orders_edit_button_save,
        ).forEach { screen.assertNotTruncated(screen.string(it)) }
    }

    /** 驗證字級兩倍時，可以合併的訂單顯示完整的客戶與實付的名稱 */
    @Test
    fun layout_選擇要合併的訂單字級兩倍_文字沒有被截斷() {
        // Given
        val screen = launchMerge()

        // When
        screen.setFontScale(2f)
        screen.waitForTag(BLTestTags.order(MERGE_SECONDARY))

        // Then
        screen.assertNotTruncated(CUSTOMER_NAME)
        screen.assertNotTruncated(screen.chargedAmountLabel)
    }

    /** 驗證字級兩倍時，選擇要保留的照片仍看得到完整的標題與繼續按鈕 */
    @Test
    fun layout_選擇要保留的照片字級兩倍_標題與按鈕沒有被截斷() {
        // Given
        val screen = launchPhotoSelection()

        // When
        screen.setFontScale(2f)
        screen.waitForText(R.string.orders_merge_label_keep_photos)

        // Then
        screen.assertNotTruncated(screen.string(R.string.orders_merge_label_keep_photos))
        screen.assertNotTruncated(screen.string(R.string.orders_list_button_continue))
    }

    /** 驗證字級兩倍時，合併的確認表單顯示完整的合計與儲存按鈕 */
    @Test
    fun layout_合併的確認表單字級兩倍_金額與按鈕沒有被截斷() {
        // Given
        val screen = launchMerge()
        screen.clickTag(BLTestTags.order(MERGE_SECONDARY))
        screen.waitForFocusedForm()

        // When
        screen.setFontScale(2f)
        screen.waitForDescription(screen.customerNameLabel)

        // Then
        assertEquals("6880", screen.fieldText(screen.chargedAmountLabel))
        screen.assertFieldNotTruncated(screen.chargedAmountLabel)
        screen.assertNotTruncated(screen.string(R.string.orders_edit_button_save))
    }

    /**
     * 從主訂單開始合併，等到可以選擇另一筆訂單
     *
     * @param primaryPhotoCount 主訂單的照片數
     * @param secondaryPhotoCount 副訂單的照片數
     * @return 操作畫面的物件
     */
    private fun launchMerge(primaryPhotoCount: Int = 0, secondaryPhotoCount: Int = 0): ScreenDriver {
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        if (primaryPhotoCount > 0) {
            screen.addPhotosElsewhere(app, SeedFixtures.Orders.MERGE_PRIMARY, primaryPhotoCount)
        }
        if (secondaryPhotoCount > 0) {
            screen.addPhotosElsewhere(app, MERGE_SECONDARY, secondaryPhotoCount, firstIndex = primaryPhotoCount)
        }
        screen.openOrderDetail(SeedFixtures.Orders.MERGE_PRIMARY)
        screen.present(AppScreenKey.OrderMerge(SeedFixtures.Orders.MERGE_PRIMARY))
        screen.waitForTag(BLTestTags.order(MERGE_SECONDARY))
        return screen
    }

    /**
     * 合併照片合計 7 張的兩筆訂單，等到可以選擇要保留的照片
     *
     * @return 操作畫面的物件
     */
    private fun launchPhotoSelection(): ScreenDriver {
        val screen = launchMerge(primaryPhotoCount = 4, secondaryPhotoCount = 3)
        screen.clickTag(BLTestTags.order(MERGE_SECONDARY))
        screen.waitForText(R.string.orders_merge_label_keep_photos)
        return screen
    }

    /** 種子裡的客戶與訂單 */
    private companion object {

        /** `FULL_ORDERS` 最新的訂單與 `MERGE_CANDIDATES` 每一筆訂單的客戶 */
        const val CUSTOMER_NAME = "林書宇"

        /** 合併時選擇的副訂單 */
        val MERGE_SECONDARY = SeedFixtures.Orders.MERGE_CANDIDATES.first()
    }
}
