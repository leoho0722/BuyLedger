package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.state.ToggleableState
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.navigation.AppScreenKey
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試合併訂單：選另一筆訂單、選擇保留的照片、複選類別與開團，再確認合併後的內容 */
class OrderMergeFlowTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderMergeFlowTest")

    /** 驗證確認表單沒有修改時不詢問，返回後回到來源訂單的詳情 */
    @Test
    fun dismiss_確認表單沒有修改_直接關閉並回到詳情() {
        // Given
        val screen = launchMerge()
        screen.selectCandidate()
        screen.waitForFocusedForm()
        // 客戶名稱自動取得焦點，鍵盤開著
        screen.finishTyping(screen.customerNameLabel)

        // When
        screen.goBack()
        screen.waitUntilFormClosed()

        // Then
        assertEquals<AppScreenKey>(AppScreenKey.OrderDetail(PRIMARY_ID), screen.topScreen)
        assertEquals(3, screen.readOrderRows(app.process).size)
    }

    // spectra-scenario: sheet-dismissal-safeguard / Keep editing returns to the form
    /** 驗證確認表單改了客戶名稱之後按返回鍵時先詢問，選擇繼續編輯後輸入還在 */
    @Test
    fun goBack_有修改_詢問後可以繼續編輯() {
        // Given
        val screen = launchMerge()
        val question = screen.string(R.string.orders_edit_message_order_has_unsaved)
        screen.selectCandidate()
        screen.waitForFocusedForm()
        screen.replaceText(screen.customerNameLabel, NEW_NAME)
        screen.finishTyping(screen.customerNameLabel)

        // When
        screen.goBack()
        screen.waitForText(question)
        screen.click(screen.string(R.string.orders_list_label_keep_editing))
        screen.waitUntilGone(question)

        // Then
        assertEquals(NEW_NAME, screen.fieldText(screen.customerNameLabel))
    }

    /** 驗證從候選清單取消，回到來源訂單的詳情 */
    @Test
    fun cancel_候選清單_回到來源訂單的詳情() {
        // Given
        val screen = launchMerge()

        // When
        screen.cancelForm()

        // Then
        screen.waitUntilGone(screen.string(R.string.orders_detail_label_merge_orders))
        assertEquals<AppScreenKey>(AppScreenKey.OrderDetail(PRIMARY_ID), screen.topScreen)
    }

    /** 驗證沒有同一位客戶的其他訂單時說明原因 */
    @Test
    fun open_沒有可以合併的訂單_說明原因() {
        // Given
        val screen = app.launch(SeedProfile.PHOTOS)
        screen.openOrderDetail(SeedFixtures.Orders.WITH_PHOTOS)

        // When
        screen.present(AppScreenKey.OrderMerge(SeedFixtures.Orders.WITH_PHOTOS))

        // Then
        screen.waitForText(R.string.orders_merge_label_no_mergeable_orders)
    }

    // spectra-scenario: order-merge / Save commits the merge
    /** 驗證儲存後多一筆合併的訂單，兩筆來源變成已合併，來源的詳情一併關閉 */
    @Test
    fun save_確認合併_新增一筆並把兩筆來源改成已合併() {
        // Given
        val screen = launchMerge()
        val sourceIds = setOf(PRIMARY_ID, SECONDARY_ID)
        screen.selectCandidate()
        screen.waitForFocusedForm()

        // When
        screen.saveForm()

        // Then
        assertEquals<AppScreenKey>(AppScreenKey.OrderList, screen.topScreen)
        val rows = screen.readOrderRows(app.process)
        val merged = rows.single { it.id !in SeedFixtures.Orders.MERGE_CANDIDATES + PRIMARY_ID }
        val sources = rows.filter { it.id in sourceIds }
        assertEquals(listOf(OrderStatus.MERGED, OrderStatus.MERGED), sources.map { it.status })
        assertEquals(
            "6880",
            screen
                .readOrder(app.process, merged.id)
                .form.chargedAmount.value,
        )
    }

    // spectra-scenario: order-merge / Combined photos within the limit
    /** 驗證兩筆的照片合計五張時不用選，確認表單依主訂單、副訂單的順序帶入 */
    @Test
    fun select_照片合計五張_直接開啟確認表單並依順序帶入() {
        // Given
        val screen = launchMerge(primaryPhotoCount = 2, secondaryPhotoCount = 3)
        val expected = screen.readPhotoHashes(PRIMARY_ID) + screen.readPhotoHashes(SECONDARY_ID)

        // When
        screen.selectCandidate()
        composeRule.waitForThumbnails(screen, count = 5)
        screen.saveForm()

        // Then
        val sourceIds = SeedFixtures.Orders.MERGE_CANDIDATES + PRIMARY_ID
        val merged = screen.readOrderRows(app.process).single { it.id !in sourceIds }
        assertEquals(expected, screen.readPhotoHashes(merged.id))
    }

    // spectra-scenario: order-merge / Combined photos exceed the limit
    /** 驗證照片合計七張時先選照片，選滿五張後不能再選，可以換成另一張 */
    @Test
    fun select_照片合計七張_最多保留五張而且可以更換() {
        // Given
        val screen = launchMerge(primaryPhotoCount = 4, secondaryPhotoCount = 3)
        val keepLabel = screen.string(R.string.orders_general_label_keep_photo)
        val removeLabel = screen.string(R.string.orders_general_label_do_not_keep_photo)
        screen.selectCandidate()
        screen.waitForText(photoCountNotice(screen, selectedCount = 5))

        // When
        clickLastPhoto(keepLabel)
        val isSixthRejected = screen.isShown(photoCountNotice(screen, selectedCount = 5))
        clickLastPhoto(removeLabel)
        val isRemoved = screen.isShown(photoCountNotice(screen, selectedCount = 4))
        clickLastPhoto(keepLabel)
        screen.click(screen.string(R.string.orders_list_button_continue))

        // Then
        assertEquals(true to true, isSixthRejected to isRemoved)
        composeRule.waitForThumbnails(screen, count = 5)
    }

    // spectra-scenario: sheet-nested-presentation / Going back from the photo selection on Android
    /** 驗證捲動候選清單後進入選照片，返回時回到清單原本的位置，合併的表單仍開著 */
    @Test
    fun goBack_捲動清單後進照片步驟再返回_停在原位置() {
        // Given
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        val primaryId = SeedFixtures.Orders.CATEGORY_FILTER_ALL.first()
        // 日期最早的一筆，排在清單最後面
        val oldestId = SeedFixtures.Orders.CATEGORY_FILTER_ALL[5]
        screen.addPhotosElsewhere(app, primaryId, count = 4)
        screen.addPhotosElsewhere(app, oldestId, count = 3, firstIndex = 4)
        screen.openOrderDetail(primaryId)
        screen.present(AppScreenKey.OrderMerge(primaryId))
        val tag = BLTestTags.order(oldestId)
        screen.scrollListToTag(tag)
        val scrolledOffset = readListOffset()
        val scrolledTop = rowTop(tag)
        screen.clickTag(tag)
        val photoStepTitle = screen.string(R.string.orders_merge_label_keep_photos)
        screen.waitForText(photoStepTitle)

        // When
        screen.goBack()
        screen.waitUntilGone(photoStepTitle)

        // Then
        assertTrue(scrolledOffset > 0f, "清單沒有捲動，無法確認位置")
        assertEquals(scrolledOffset, readListOffset())
        assertEquals(scrolledTop, rowTop(tag))
        assertEquals<AppScreenKey>(AppScreenKey.OrderMerge(primaryId), screen.topScreen)
    }

    // spectra-scenario: order-category-assignment / Merge confirmation form offers multi-select
    // spectra-scenario: order-category-assignment / Trigger row shows the joined selection
    // spectra-scenario: order-category-assignment / Merge produces a multi-category order
    /** 驗證合併確認表單的類別可以複選，儲存後訂單列以頓號連接全部類別 */
    @Test
    fun save_合併時再勾選一個類別_訂單列連接全部類別() {
        // Given
        val screen = launchMerge()
        screen.selectCandidate()
        screen.waitForFocusedForm()
        val label = screen.string(R.string.orders_list_label_item_category)
        val done = screen.string(R.string.common_action_button_done)
        val (beauty, clothing, boutique) = SeedFixtures.Lookups.CATEGORIES
        val union = "$beauty、$clothing"
        val selection = "$beauty、$clothing、$boutique"

        // When
        val showsUnion = composeRule.hasFormRow(label, union)
        screen.openFormPicker(R.string.orders_list_label_item_category, R.string.orders_list_label_category1)
        toggle(boutique)
        val states = listOf(beauty, clothing, boutique).map(::toggleState)
        val isPickerOpen = screen.isShown(done)
        screen.click(done)
        screen.waitUntilGone(done)
        val showsSelection = composeRule.hasFormRow(label, selection)
        screen.saveForm()
        val sourceIds = SeedFixtures.Orders.MERGE_CANDIDATES + PRIMARY_ID
        val merged = screen.readOrderRows(app.process).single { it.id !in sourceIds }
        val mergedTag = BLTestTags.order(merged.id)
        screen.scrollListToTag(mergedTag)

        // Then
        assertTrue(showsUnion, "類別列沒有依主訂單、副訂單的順序列出兩個類別")
        assertEquals(List(3) { ToggleableState.On }, states)
        assertTrue(isPickerOpen, "勾選之後選擇器關閉了")
        assertTrue(showsSelection, "類別列沒有列出全部勾選的類別")
        composeRule.onNodeWithTag(mergedTag).assert(hasText(selection))
    }

    // spectra-scenario: order-campaign-assignment / Merge confirmation form offers ongoing campaigns as toggles
    /** 驗證合併確認表單的開團可以複選，不列沒有帶入的已收單開團，勾選時選擇器保持開啟 */
    @Test
    fun selectCampaigns_合併確認表單_可以複選而且選擇器不關閉() {
        // Given
        val screen = launchCampaignMerge()
        val (first, second) = SeedFixtures.Campaigns.CATEGORY_FILTER_ONGOING_NAMES
        val done = screen.string(R.string.common_action_button_done)

        // When
        screen.openFormPicker(R.string.orders_detail_title_campaigns, R.string.orders_edit_label_select_campaigns)
        val initialStates = listOf(first, second).map(::toggleState)
        val isClosedListed = screen.isShown(SeedFixtures.Campaigns.CATEGORY_FILTER_CLOSED_NAME)
        toggle(first)
        val stateAfterFirstTap = toggleState(first)
        toggle(first)
        val stateAfterSecondTap = toggleState(first)

        // Then
        assertEquals(List(2) { ToggleableState.On }, initialStates)
        assertFalse(isClosedListed, "列出已收單的開團")
        assertEquals(ToggleableState.Off, stateAfterFirstTap)
        assertEquals(ToggleableState.On, stateAfterSecondTap)
        assertTrue(screen.isShown(done), "勾選之後選擇器關閉了")
    }

    // spectra-scenario: order-campaign-assignment / Merge produces a multi-campaign order
    /** 驗證合併分屬兩團的訂單並儲存後，重新開啟時依主訂單、副訂單的順序列出兩團 */
    @Test
    fun save_兩筆訂單分屬兩團_合併的訂單同時歸屬兩團() {
        // Given
        val screen = launchCampaignMerge()
        val (first, second) = SeedFixtures.Campaigns.CATEGORY_FILTER_ONGOING_NAMES
        val label = screen.string(R.string.orders_detail_title_campaigns)

        // When
        screen.saveForm()
        val merged = screen.readOrderRows(app.process).single { it.id !in SeedFixtures.Orders.CATEGORY_FILTER_ALL }
        screen.openOrderForm(merged.id)

        // Then
        composeRule.formRow(label, "$first、$second").assertExists("合併的訂單沒有歸屬兩團")
    }

    /**
     * 合併兩筆分屬不同進行中開團的訂單，停在確認表單
     *
     * @return 顯示著確認表單的畫面
     */
    private fun launchCampaignMerge(): ScreenDriver {
        val screen = app.launch(SeedProfile.CATEGORY_FILTER)
        val (primaryId, _, secondaryId) = SeedFixtures.Orders.CATEGORY_FILTER_ALL
        screen.openOrderDetail(primaryId)
        screen.present(AppScreenKey.OrderMerge(primaryId))
        screen.waitForTag(BLTestTags.order(secondaryId))
        screen.clickTag(BLTestTags.order(secondaryId))
        screen.waitForFocusedForm()
        return screen
    }

    /**
     * 候選清單目前捲動到的位置
     *
     * @return 捲動的距離，沒有捲動時是 0
     */
    private fun readListOffset(): Float = composeRule
        .onNode(hasScrollToNodeAction() and SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange))
        .fetchSemanticsNode()
        .config[SemanticsProperties.VerticalScrollAxisRange]
        .value()

    /**
     * 一筆候選訂單在畫面上的位置
     *
     * @param tag 那一列的標記
     * @return 上緣的位置 (像素)
     */
    private fun rowTop(tag: String): Float = composeRule
        .onNodeWithTag(tag)
        .fetchSemanticsNode()
        .boundsInRoot.top

    /**
     * 勾選或取消選擇器裡的一個選項
     *
     * @param option 選項的文字
     */
    private fun toggle(option: String) {
        composeRule.onNode(hasText(option) and isToggleable()).performClick()
        composeRule.waitForIdle()
    }

    /**
     * 選擇器裡一個選項的勾選狀態
     *
     * @param option 選項的文字
     * @return 目前的狀態
     */
    private fun toggleState(option: String): ToggleableState = composeRule
        .onNode(hasText(option) and isToggleable())
        .fetchSemanticsNode()
        .config[SemanticsProperties.ToggleableState]

    /**
     * 從主訂單的詳情開始合併，等到候選清單顯示
     *
     * @param primaryPhotoCount 主訂單的照片張數
     * @param secondaryPhotoCount 副訂單的照片張數
     * @return 顯示著候選清單的畫面
     */
    private fun launchMerge(primaryPhotoCount: Int = 0, secondaryPhotoCount: Int = 0): ScreenDriver {
        val screen = app.launch(SeedProfile.MERGE_CANDIDATES)
        if (primaryPhotoCount > 0) screen.addPhotosElsewhere(app, PRIMARY_ID, primaryPhotoCount)
        if (secondaryPhotoCount > 0) {
            screen.addPhotosElsewhere(app, SECONDARY_ID, secondaryPhotoCount, firstIndex = primaryPhotoCount)
        }
        screen.openOrderDetail(PRIMARY_ID)
        screen.present(AppScreenKey.OrderMerge(PRIMARY_ID))
        screen.waitForTag(BLTestTags.order(SECONDARY_ID))
        return screen
    }

    /**
     * 選副訂單
     *
     * @receiver 顯示著候選清單的畫面
     */
    private fun ScreenDriver.selectCandidate() {
        clickTag(BLTestTags.order(SECONDARY_ID))
    }

    /**
     * 讀取一筆訂單的照片
     *
     * @receiver 開著正式 App 的畫面
     * @param orderId 訂單編號
     * @return 每一張的雜湊，依顯示的順序
     */
    private fun ScreenDriver.readPhotoHashes(orderId: String): List<String> =
        readOrder(app.process, orderId).photos.photos.map { (it as OrderEditPhoto.Saved).sha256 }

    /**
     * 選照片時的說明，照片合計七張
     *
     * @param screen 顯示著選照片的畫面
     * @param selectedCount 已選的張數
     * @return 完整的說明
     */
    private fun photoCountNotice(screen: ScreenDriver, selectedCount: Int): String =
        screen.string(R.string.orders_merge_message_photo_limit_notice, 7, 5, selectedCount, 5)

    /**
     * 點擊最後一張有這個說明的照片
     *
     * @param label 保留或取消保留的說明
     */
    private fun clickLastPhoto(label: String) {
        composeRule.onAllNodes(hasContentDescription(label) and hasClickAction()).onLast().performClick()
        composeRule.waitForIdle()
    }

    /** 測試共用的內容 */
    private companion object {

        /** 主訂單 */
        const val PRIMARY_ID = SeedFixtures.Orders.MERGE_PRIMARY

        /** 副訂單 */
        val SECONDARY_ID = SeedFixtures.Orders.MERGE_CANDIDATES.first()

        /** 確認表單改成的客戶名稱 */
        const val NEW_NAME = "王小明"
    }
}
