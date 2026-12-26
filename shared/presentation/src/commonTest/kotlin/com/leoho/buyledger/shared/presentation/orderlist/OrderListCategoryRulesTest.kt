package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.statistics.makeCampaign
import com.leoho.buyledger.shared.presentation.statistics.taipeiTime
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試類別的分組、展開、搜尋與勾選 */
class OrderListCategoryRulesTest {

    /**
     * 合併主檔與訂單的類別後分組
     *
     * @param orders 全部訂單
     * @param campaigns 全部開團
     * @param catalog 主檔的類別
     * @param moment 時間與曆法
     * @param collator 名稱的排序規則
     * @return 依開團狀態分好的類別
     */
    private fun lists(
        orders: List<LedgerOrder>,
        campaigns: List<Campaign> = emptyList(),
        catalog: List<String> = emptyList(),
        moment: OrderListMoment = makeListMoment(),
        collator: NameCollator = listCollator,
    ): List<OrderListCategoryList> =
        orderCategoryLists(mergedCategories(orders, catalog, collator), orders, campaigns, moment)

    /**
     * 進行中的一組
     *
     * @param categories 類別
     * @return 分組
     */
    private fun ongoing(vararg categories: String): OrderListCategoryList =
        OrderListCategoryList(OrderListCategoryGroupKind.ONGOING, categories.toList())

    /**
     * 其他的一組
     *
     * @param categories 類別
     * @return 分組
     */
    private fun closed(vararg categories: String): OrderListCategoryList =
        OrderListCategoryList(OrderListCategoryGroupKind.CLOSED, categories.toList())

    /**
     * 兩組都有類別的範例分組
     *
     * @return 進行中與其他兩組
     */
    private fun exampleLists(): List<OrderListCategoryList> =
        listOf(ongoing("3C", "美妝", "零食"), closed("保健", "食品", "書籍", "精品"))

    // spectra-scenario: order-category-filter / Categories are grouped by ongoing campaigns / grouping from orders and campaigns
    /** 驗證進行中開團的訂單用到的類別歸入進行中，已過結單日的開團不算 */
    @Test
    fun orderCategoryLists_開團範例_依開團狀態分組() {
        // Given
        val (orders, campaigns, catalog) = makeCategoryExample()

        // When
        val result = lists(orders, campaigns, catalog)

        // Then
        assertEquals(listOf(ongoing("3C", "美妝", "零食"), closed("保健", "書籍", "精品", "食品")), result)
    }

    // spectra-scenario: order-category-filter / No ongoing category shows only the archived group expanded
    /** 驗證結單日期過了界線後，原本進行中的類別改歸其他 */
    @Test
    fun orderCategoryLists_日期跨過結單界線_全部歸入其他() {
        // Given
        val (orders, campaigns, catalog) = makeCategoryExample()
        val later = makeListMoment(taipeiTime("2026-06-01T00:00:00"))

        // When
        val result = lists(orders, campaigns, catalog, later)

        // Then
        assertEquals(listOf(OrderListCategoryGroupKind.CLOSED), result.map { it.kind })
        assertEquals(setOf(OrderListCategoryGroupKind.CLOSED), initialExpandedKinds(result, emptySet()))
    }

    /** 驗證狀態已經是結團的開團，即使結單日在未來也不算進行中 */
    @Test
    fun orderCategoryLists_結團但結單日在未來_歸入其他() {
        // Given
        val campaign = makeCampaign("未來已結團", CampaignStatus.CLOSED)
            .copy(closeDate = taipeiTime("2026-12-01T00:00:00"))
        val orders = listOf(
            makeListOrder("O1", categories = listOf("美妝"), campaignNames = listOf("未來已結團")),
        )

        // When
        val result = lists(orders, listOf(campaign))

        // Then
        assertEquals(listOf(closed("美妝")), result)
    }

    /** 驗證訂單的開團名稱不在開團清單中時，類別歸入其他 */
    @Test
    fun orderCategoryLists_不存在的開團_歸入其他() {
        // Given
        val orders = listOf(makeListOrder("O1", categories = listOf("精品"), campaignNames = listOf("不存在")))

        // When
        val result = lists(orders)

        // Then
        assertEquals(listOf(closed("精品")), result)
    }

    /** 驗證沒有任何類別時不產生分組；只有主檔的類別時歸入其他 */
    @Test
    fun orderCategoryLists_類別只有主檔或沒有_分組跟著改變() {
        // Given
        val orders = listOf(makeListOrder("O1", campaignNames = listOf("春季團")))

        // When
        val results = listOf(
            lists(orders, listOf(makeCampaign("春季團"))),
            lists(emptyList(), catalog = listOf("書籍")),
        )

        // Then
        assertEquals(listOf(emptyList(), listOf(closed("書籍"))), results)
    }

    /** 驗證類別全部屬於同一組時只回傳那一組，訂單類別的頭尾空白不影響歸屬 */
    @Test
    fun orderCategoryLists_只有一組_不回傳空的另一組() {
        // Given
        val campaign = makeCampaign("春季團")
        val orders = listOf(
            makeListOrder("O1", categories = listOf(" 美妝 "), campaignNames = listOf("春季團")),
        )

        // When
        val results = listOf(lists(orders, listOf(campaign)), lists(orders))

        // Then
        assertEquals(listOf(listOf(ongoing("美妝")), listOf(closed("美妝"))), results)
    }

    /** 驗證組內順序照名稱的排序規則 */
    @Test
    fun orderCategoryLists_反向的排序規則_組內反向排列() {
        // Given
        val (orders, campaigns, catalog) = makeCategoryExample()
        val reversed = NameCollator { lhs, rhs -> rhs.compareTo(lhs) }

        // When
        val result = lists(orders, campaigns, catalog, collator = reversed)

        // Then
        assertEquals(listOf("零食", "美妝", "3C"), result.first().categories)
    }

    /** 驗證有進行中分組時只展開它，已勾選其他分組的類別時兩組都展開，沒有進行中分組時展開其他 */
    @Test
    fun initialExpandedKinds_依分組與勾選_決定展開() {
        // Given
        val both = exampleLists()
        val onlyClosed = listOf(closed("保健"))

        // When
        val results = listOf(
            initialExpandedKinds(both, emptySet()),
            initialExpandedKinds(both, setOf("食品")),
            initialExpandedKinds(both, setOf("美妝")),
            initialExpandedKinds(both, setOf("已移除")),
            initialExpandedKinds(onlyClosed, emptySet()),
        )

        // Then
        assertEquals(
            listOf(
                setOf(OrderListCategoryGroupKind.ONGOING),
                setOf(OrderListCategoryGroupKind.ONGOING, OrderListCategoryGroupKind.CLOSED),
                setOf(OrderListCategoryGroupKind.ONGOING),
                setOf(OrderListCategoryGroupKind.ONGOING),
                setOf(OrderListCategoryGroupKind.CLOSED),
            ),
            results,
        )
    }

    // spectra-scenario: order-filter-sheet / Search narrows the category groups and expands them
    // spectra-scenario: order-category-filter / Search in the picker narrows cells and keeps selections
    // spectra-scenario: order-category-filter / A selected archived category expands its group
    // spectra-scenario: order-category-filter / Selected count includes hidden selections
    /** 驗證搜尋時兩組都展開，只顯示符合的類別，已選數包含被藏起來的 */
    @Test
    fun displayCategoryGroups_搜尋食_展開兩組只顯示符合() {
        // Given
        val expanded = setOf(OrderListCategoryGroupKind.ONGOING)

        // When
        val groups = displayCategoryGroups(exampleLists(), expanded, setOf("3C", "書籍"), "食")

        // Then
        assertEquals(
            listOf(
                OrderListCategoryGroup(OrderListCategoryGroupKind.ONGOING, listOf("零食"), 1, 1, true),
                OrderListCategoryGroup(OrderListCategoryGroupKind.CLOSED, listOf("食品"), 1, 1, true),
            ),
            groups,
        )
    }

    // spectra-scenario: order-filter-sheet / A group without matches is hidden
    // spectra-scenario: order-filter-sheet / Search with no matches shows the all row and an empty state
    /** 驗證搜尋只命中一組時，另一組不顯示；沒有任何符合時沒有分組 */
    @Test
    fun displayCategoryGroups_只命中一組_另一組不顯示() {
        // Given
        val expanded = setOf(OrderListCategoryGroupKind.ONGOING)

        // When
        val matched = displayCategoryGroups(exampleLists(), expanded, emptySet(), "品")
        val none = displayCategoryGroups(exampleLists(), expanded, emptySet(), "不存在")

        // Then
        assertEquals(listOf(OrderListCategoryGroupKind.CLOSED), matched.map { it.kind })
        assertEquals(listOf("食品", "精品"), matched.single().visibleCategories)
        assertEquals(emptyList(), none)
    }

    // spectra-scenario: order-category-filter / Toggling a header collapses and expands a group
    // spectra-scenario: order-category-filter / Whitespace is not a search
    /** 驗證只有空白的搜尋視為沒有搜尋，收合的分組不列出類別但保留數量 */
    @Test
    fun displayCategoryGroups_搜尋只有空白_保留收合狀態() {
        // Given
        val expanded = setOf(OrderListCategoryGroupKind.ONGOING)

        // When
        val groups = displayCategoryGroups(exampleLists(), expanded, setOf("保健"), " \n ")

        // Then
        assertEquals(
            listOf(
                OrderListCategoryGroup(
                    OrderListCategoryGroupKind.ONGOING, listOf("3C", "美妝", "零食"), 3, 0, true,
                ),
                OrderListCategoryGroup(OrderListCategoryGroupKind.CLOSED, emptyList(), 4, 1, false),
            ),
            groups,
        )
    }

    /** 驗證搜尋忽略大小寫、變音符號與頭尾空白 */
    @Test
    fun displayCategoryGroups_寫法不同的搜尋_仍然符合() {
        // Given
        val lists = listOf(closed("Café", "ABC"))

        // When
        val results = listOf("cafe", " abc\n").map { query ->
            displayCategoryGroups(lists, emptySet(), emptySet(), query).single().visibleCategories
        }

        // Then
        assertEquals(listOf(listOf("Café"), listOf("ABC")), results)
    }

    /** 驗證勾選切換一個類別，同一個名稱的不同寫法視為同一個 */
    @Test
    fun togglingCategory_加入與移除_依名稱判斷() {
        // Given
        val composed = "が"
        val decomposed = "か\u3099"

        // When
        val added = emptySet<String>().togglingCategory("美妝")
        val removed = added.togglingCategory("美妝")
        val canonical = setOf(composed).togglingCategory(decomposed)

        // Then
        assertEquals(setOf("美妝"), added)
        assertEquals(emptySet(), removed)
        assertEquals(emptySet(), canonical)
    }
}
