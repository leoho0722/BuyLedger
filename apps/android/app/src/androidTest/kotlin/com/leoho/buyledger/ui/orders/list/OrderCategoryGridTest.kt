package com.leoho.buyledger.ui.orders.list

import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import com.leoho.buyledger.shared.presentation.orderlist.OrderListCategoryGroup
import com.leoho.buyledger.shared.presentation.orderlist.OrderListCategoryGroupKind
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterSheet
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.designsystem.ComponentRule
import org.junit.Rule
import kotlin.test.Test

/** 測試篩選面板的類別格怎麼判斷已選的類別 */
class OrderCategoryGridTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示類別格的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 驗證草稿裡的類別和格子只有 Unicode 寫法不同時，那一格仍是勾選的 */
    @Test
    fun categoryCell_已選的類別是另一種寫法_仍是勾選() {
        // Given
        val composedName = "\u304Cま口"
        val decomposedName = "\u304B\u3099ま口"
        val sheet = OrderListFilterSheet(
            datePeriod = OrderListDatePeriod.ALL,
            selectedCategories = setOf(decomposedName),
            selectedPaymentMethod = null,
            searchText = "",
            categoryGroups = listOf(
                OrderListCategoryGroup(
                    kind = OrderListCategoryGroupKind.ONGOING,
                    visibleCategories = listOf(composedName, OTHER_CATEGORY),
                    displayedCount = 2,
                    selectedCount = 1,
                    isExpanded = true,
                ),
            ),
            hasUnappliedChanges = false,
            isDiscardConfirmationShown = false,
        )

        // When
        component.show { LazyColumn { orderCategoryItems(sheet, columnCount = 2, Modifier, onIntent = {}) } }

        // Then
        composeRule.onNodeWithTag(BLTestTags.filterOption(composedName)).assertIsOn()
        composeRule.onNodeWithTag(BLTestTags.filterOption(OTHER_CATEGORY)).assertIsOff()
    }

    /** 測試共用的內容 */
    private companion object {

        /** 沒有選取的類別 */
        const val OTHER_CATEGORY = "零食"
    }
}
