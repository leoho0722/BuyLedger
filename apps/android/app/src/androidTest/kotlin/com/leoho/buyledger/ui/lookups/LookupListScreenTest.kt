package com.leoho.buyledger.ui.lookups

import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performCustomAccessibilityActionWithLabel
import com.leoho.buyledger.R
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.assertCenteredAtMaxWidth
import com.leoho.buyledger.ui.designsystem.ComponentRule
import com.leoho.buyledger.ui.format.formatConjunction
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試主檔清單的筆數、空狀態、讀取失敗、寬度與每一列的動作 */
class LookupListScreenTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示清單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 依序記下使用者要修改的名稱 */
    private val editedNames = mutableListOf<String>()

    /** 依序記下使用者要刪除的名稱 */
    private val deletedNames = mutableListOf<String>()

    // spectra-scenario: lookup-management / Duplicate payment method names do not terminate the screen
    /** 驗證名稱重複時每一筆都列出來，筆數也包含重複的項目 */
    @Test
    fun list_名稱重複_每一筆都列出() {
        // Given
        val items = listOf("信用卡", "銀行轉帳", "信用卡").map { LookupRowItem(it) }

        // When
        val screen = showList(LookupListContent(items, hasLoaded = true, hasLoadFailed = false))

        // Then
        composeRule.onAllNodes(hasText("信用卡")).assertCountEquals(2)
        composeRule.onAllNodes(hasText("銀行轉帳")).assertCountEquals(1)
        assertTrue(screen.isShown(screen.itemCountTitle(3)))
    }

    /** 驗證朗讀整列時包含全部的分類，而且不必開啟選單就能修改與刪除 */
    @OptIn(ExperimentalTestApi::class)
    @Test
    fun row_使用朗讀的動作_以名稱回報修改與刪除() {
        // Given
        val badges = listOf("無卡", "銀行匯款")
        val items = listOf(LookupRowItem("信用卡"), LookupRowItem("無卡分期", badges))
        val screen = showList(LookupListContent(items, hasLoaded = true, hasLoadFailed = false))
        val locale = screen.locale
        val row = composeRule.onNodeWithText("無卡分期")
        row.assert(hasStateDescription(formatConjunction(badges, locale)))

        // When
        row.performCustomAccessibilityActionWithLabel(screen.string(R.string.common_action_button_edit))
        row.performCustomAccessibilityActionWithLabel(screen.string(R.string.common_action_button_delete))

        // Then
        assertEquals(listOf("無卡分期"), screen.onMain { editedNames.toList() })
        assertEquals(listOf("無卡分期"), screen.onMain { deletedNames.toList() })
    }

    // spectra-scenario: lookup-management / Items have not been read yet
    /** 驗證還在第一次讀取時，不顯示筆數、空狀態與補充說明 */
    @Test
    fun list_還沒讀到_不顯示筆數與空狀態() {
        // When
        val screen = showList(LookupListContent(emptyList(), hasLoaded = false, hasLoadFailed = false), guide = GUIDE)

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_detail_label_payment_methods)))
        assertFalse(screen.isShown(screen.itemCountTitle(0)))
        assertFalse(screen.isShown(screen.string(R.string.orders_edit_label_no_payment_methods)))
        assertFalse(screen.isShown(GUIDE))
    }

    // spectra-scenario: lookup-management / Empty state when no items exist
    /** 驗證讀到空的清單時顯示這種主檔的標題與說明 */
    @Test
    fun list_沒有項目_顯示這種主檔的空狀態() {
        // When
        val screen = showList(LookupListContent(emptyList(), hasLoaded = true, hasLoadFailed = false))

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_edit_label_no_payment_methods)))
        assertTrue(screen.isShown(screen.string(R.string.orders_lookup_message_use_add_payment)))
    }

    // spectra-scenario: lookup-management / Empty fee item list
    /** 驗證沒有費用項目時顯示費用項目的標題與說明 */
    @Test
    fun list_沒有費用項目_顯示費用項目的空狀態() {
        // When
        val screen = showList(
            content = LookupListContent(emptyList(), hasLoaded = true, hasLoadFailed = false),
            kind = LookupListKind.FEE_ITEM,
        )

        // Then
        assertTrue(screen.isShown(screen.string(R.string.orders_edit_label_no_fee_items)))
        assertTrue(screen.isShown(screen.string(R.string.orders_lookup_message_use_add_fee_item)))
    }

    /** 驗證沒有項目時空狀態在筆數下方看得到的範圍中間 */
    @Test
    fun list_沒有項目_空狀態在筆數下方置中() {
        // When
        val screen = showList(LookupListContent(emptyList(), hasLoaded = true, hasLoadFailed = false))

        // Then
        val density = screen.activity.resources.displayMetrics.density
        // 筆數下方還有區塊標題的下邊距
        val top = screen.bounds(screen.itemCountTitle(0)).bottom + LKSpacing.spacing12.value * density
        val list = hasScrollToNodeAction() and
            SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange)
        val bottom = composeRule
            .onNode(list)
            .fetchSemanticsNode()
            .boundsInRoot.bottom
        // 空狀態沒有自己的語意節點，上緣由標題往上加圖示與間距推算
        val title = screen.bounds(screen.string(R.string.orders_edit_label_no_payment_methods))
        val iconTop = title.top - (LKSize.iconXl + LKSpacing.spacing12).value * density
        val message = screen.bounds(screen.string(R.string.orders_lookup_message_use_add_payment))
        assertEquals((top + bottom) / 2, (iconTop + message.bottom) / 2, CENTER_TOLERANCE_DP * density, "沒有置中")
    }

    /** 驗證字級兩倍、橫向放不下時，捲動後空狀態的說明與補充說明都完整顯示 */
    @Test
    fun list_字級兩倍的橫向沒有項目_可以捲動到完整的內容() {
        // Given
        val content = LookupListContent(emptyList(), hasLoaded = true, hasLoadFailed = false)
        val screen = showList(content, guide = GUIDE, fontScale = 2f)

        // When
        screen.rotate()
        screen.waitForText(GUIDE)

        // Then
        screen.assertNotTruncated(screen.string(R.string.orders_lookup_message_use_add_payment))
        screen.assertNotTruncated(GUIDE)
    }

    /** 驗證讀到過之後重新讀取失敗時，說明在清單上方而且會朗讀，項目仍然保留 */
    @Test
    fun list_重新讀取失敗_說明在上方而且項目保留() {
        // When
        val screen = showList(
            LookupListContent(listOf(LookupRowItem("信用卡")), hasLoaded = true, hasLoadFailed = true),
        )

        // Then
        val message = screen.string(R.string.orders_lookup_message_options_load_failed)
        composeRule
            .onNodeWithText(message)
            .assert(SemanticsMatcher.expectValue(SemanticsProperties.LiveRegion, LiveRegionMode.Polite))
        assertTrue(screen.bounds(message).bottom <= screen.bounds("信用卡").top)
        assertTrue(screen.isShown(screen.itemCountTitle(1)))
    }

    /** 驗證系統字級兩倍時，分類移到名稱下方，名稱與選單按鈕都看得到 */
    @Test
    fun row_字級兩倍_分類在名稱下方而且按鈕看得到() {
        // Given
        val item = LookupRowItem("無卡分期 (需要先確認額度)", badges = listOf("無卡", "銀行匯款"))

        // When
        val screen = showList(LookupListContent(listOf(item), hasLoaded = true, hasLoadFailed = false), fontScale = 2f)

        // Then
        composeRule.onNodeWithText(item.name).assertIsDisplayed()
        composeRule
            .onNode(hasContentDescription(screen.string(R.string.lookups_row_actions, item.name)))
            .assertIsDisplayed()
        // 只有名稱的文字節點，不含整列合併後的範圍
        val nameBounds = screen.bounds(item.name)
        val rowBounds = composeRule.onNodeWithText(item.name).fetchSemanticsNode().boundsInRoot
        assertTrue(rowBounds.bottom - nameBounds.bottom > nameBounds.top - rowBounds.top, "分類沒有移到名稱下方")
    }

    /** 驗證視窗比內容的最大寬度還寬時，筆數與每一列都限制寬度，而且在畫面中間 */
    @Test
    fun list_橫向比內容寬_限制寬度並置中() {
        // Given
        val content = LookupListContent(listOf(LookupRowItem("服飾")), hasLoaded = true, hasLoadFailed = false)
        val screen = showList(content, kind = LookupListKind.CATEGORY)

        // When
        screen.rotate()
        screen.waitForText("服飾")
        val countBounds = composeRule.onNodeWithText(screen.itemCountTitle(1)).fetchSemanticsNode().boundsInWindow
        val rowBounds = itemRowBounds(screen, "服飾")

        // Then
        screen.assertCenteredAtMaxWidth(countBounds)
        screen.assertCenteredAtMaxWidth(rowBounds)
    }

    /**
     * 清單一列的範圍；整列不是一個元素，所以由最左邊的名稱與最右邊的選單按鈕推算
     *
     * @param screen 顯示著清單的畫面
     * @param name 那一列的名稱
     * @return 在視窗裡的範圍 (像素)
     */
    private fun itemRowBounds(screen: ScreenDriver, name: String): Rect {
        val density = screen.activity.resources.displayMetrics.density
        val nameBounds = composeRule.onNodeWithText(name).fetchSemanticsNode().boundsInWindow
        val menuBounds = composeRule
            .onNode(hasContentDescription(screen.string(R.string.lookups_row_actions, name)))
            .fetchSemanticsNode()
            .boundsInWindow
        // 按鈕看得到的範圍比可以點擊的小，但是兩者的中心相同
        return nameBounds.copy(
            left = nameBounds.left - LKSpacing.spacing16.value * density,
            right = menuBounds.center.x + LKSize.tapMinAndroid.value / 2 * density,
        )
    }

    /**
     * 顯示清單，修改與刪除只記下名稱
     *
     * @param content 清單的內容
     * @param kind 主檔的種類
     * @param guide 清單下方的補充說明
     * @param fontScale 字級的倍率
     * @return 操作畫面的物件
     */
    private fun showList(
        content: LookupListContent,
        kind: LookupListKind = LookupListKind.PAYMENT_METHOD,
        guide: String? = null,
        fontScale: Float = 1f,
    ): ScreenDriver = component.show(fontScale) {
        LookupListScreen(
            kind = kind,
            content = content,
            onAdd = {},
            onEdit = { editedNames += it },
            onDelete = { deletedNames += it },
            onBack = {},
            guide = guide,
        )
    }

    /** 測試共用的內容 */
    private companion object {

        /** 清單下方的補充說明 */
        const val GUIDE = "分類會影響訂單的計算"

        /** 置中允許的誤差 (dp) */
        const val CENTER_TOLERANCE_DP = 4f
    }
}
