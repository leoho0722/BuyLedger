package com.leoho.buyledger.ui.navigation

import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** 測試分頁與返回堆疊的規則 */
class TabNavigationTest {

    // spectra-scenario: android-app / Switching tabs
    /** 驗證切換到另一個分頁再回來，返回堆疊仍是原本的兩層 */
    @Test
    fun selectTab_切換後再回來_返回堆疊不變() {
        // Given
        val navigation = makeNavigation()
        navigation.selectedBackStack.push(TestKey.Detail(id = 1))
        val entries = navigation.selectedBackStack.entries

        // When
        navigation.selectTab(SECOND_TAB)
        val secondTabEntries = navigation.selectedBackStack.entries
        navigation.selectTab(FIRST_TAB)

        // Then
        assertEquals(listOf(TestKey.SecondRoot), secondTabEntries.map { it.key })
        assertEquals(entries, navigation.selectedBackStack.entries)
        assertEquals(2, entries.size)
    }

    /** 驗證兩個分頁有相同編號的畫面時，只移除指定的那一層，再次移除時不做事 */
    @Test
    fun remove_其他分頁有相同編號的畫面_只移除指定的那一層() {
        // Given
        val navigation = makeNavigation()
        val (firstTab, secondTab) = navigation.backStacks.values.toList()
        firstTab.push(TestKey.Detail(id = 1))
        secondTab.push(TestKey.Detail(id = 2))
        val target = secondTab.entries.last()

        // When
        repeat(2) { navigation.remove(target) }

        // Then
        assertEquals(firstTab.entries.last().id, target.id, "編號不同，沒有測到要防止的情況")
        assertEquals(listOf(TestKey.FirstRoot, TestKey.Detail(id = 1)), firstTab.entries.map { it.key })
        assertEquals(listOf<TestKey>(TestKey.SecondRoot), secondTab.entries.map { it.key })
    }

    /** 驗證以位置移除時只看指定的分頁，不受目前的分頁與相同的編號影響 */
    @Test
    fun remove_兩個分頁有相同的編號_只移除指定的分頁() {
        // Given
        val navigation = makeNavigation()
        navigation.backStacks.values.forEach { it.push(TestKey.Sheet) }
        val sheetIds = navigation.backStacks.values.map { it.entries.last().id }

        // When
        navigation.remove(EntryLocation(SECOND_TAB, sheetIds.last()))

        // Then
        assertEquals(sheetIds.first(), sheetIds.last(), "編號不同，看不出有沒有分辨分頁")
        assertEquals(FIRST_TAB, navigation.selectedTabId)
        assertEquals(listOf(2, 1), navigation.backStacks.values.map { it.entries.size })
    }

    /** 驗證最上層是 sheet 或對話框時才算正在顯示項目 */
    @Test
    fun isPresentingItem_依最上層的顯示方式_判斷() {
        // Given
        val keys = listOf(TestKey.Detail(id = 1), TestKey.Sheet, TestKey.Dialog)

        // When
        val states = keys.map { key ->
            TabBackStack<TestKey>(root = TestKey.FirstRoot, restored = null).apply { push(key) }.isPresentingItem
        }

        // Then
        assertEquals(listOf(false, true, true), states)
    }

    // spectra-scenario: android-app / Process restoration
    /** 驗證每一種畫面經過序列化後都還原成相同的分頁與返回堆疊，之後的編號接著使用 */
    @Test
    fun snapshot_序列化後還原_內容與下一個編號相同() {
        // Given
        val roots = AppTab.entries.associate { it.name to it.root }
        val navigation = TabNavigation(roots, restored = null)
        navigation.selectTab(AppTab.MORE.name)
        persistentKeys.forEach(navigation.selectedBackStack::push)
        val serializer = TabNavigationSnapshot.serializer(AppScreenKey.serializer())

        // When
        val saved = Json.encodeToString(serializer, navigation.snapshot())
        val restored = TabNavigation(roots, Json.decodeFromString(serializer, saved))

        // Then
        assertEquals(navigation.snapshot(), restored.snapshot())
        assertEquals(navigation.selectedTabId, restored.selectedTabId)
        assertEquals(navigation.selectedBackStack.entries, restored.selectedBackStack.entries)
    }

    /** 驗證保存的分頁或第一個畫面已經不存在時，從現在的第一個畫面開始 */
    @Test
    fun init_保存的內容已經不適用_從第一個畫面開始() {
        // Given
        val outdated = TabNavigationSnapshot<TestKey>(
            selectedTabId = "removed",
            backStacks = mapOf(
                FIRST_TAB to BackStackSnapshot(nextId = 5, entries = listOf(BackStackEntry(4, TestKey.SecondRoot))),
                SECOND_TAB to BackStackSnapshot(nextId = 0, entries = emptyList()),
            ),
        )

        // When
        val navigation = TabNavigation(roots, outdated)

        // Then
        assertEquals(FIRST_TAB, navigation.selectedTabId)
        assertEquals(makeNavigation().snapshot(), navigation.snapshot())
    }

    /** 驗證切換到不存在的分頁時失敗，目前的分頁不變 */
    @Test
    fun selectTab_沒有這個分頁_丟出例外() {
        // Given
        val navigation = makeNavigation()

        // When
        assertFailsWith<IllegalArgumentException> { navigation.selectTab("removed") }

        // Then
        assertEquals(FIRST_TAB, navigation.selectedTabId)
    }

    /**
     * 建立兩個分頁的導覽
     *
     * @return 每個分頁都在第一個畫面
     */
    private fun makeNavigation(): TabNavigation<TestKey> = TabNavigation(roots, restored = null)

    /** 測試用的畫面 */
    private sealed interface TestKey : ScreenKey {

        /** 預設是一般畫面 */
        override val presentation: ScreenPresentation
            get() = ScreenPresentation.Screen

        /** 第一個分頁的第一個畫面 */
        data object FirstRoot : TestKey

        /** 第二個分頁的第一個畫面 */
        data object SecondRoot : TestKey

        /**
         * 帶有參數的畫面
         *
         * @property id 參數
         */
        data class Detail(val id: Int) : TestKey

        /** 以 sheet 顯示的畫面 */
        data object Sheet : TestKey {

            /** sheet；標題在單元測試裡不使用 */
            override val presentation: ScreenPresentation
                get() = ScreenPresentation.Sheet(titleId = 0)
        }

        /** 以對話框顯示的畫面 */
        data object Dialog : TestKey {

            /** 對話框 */
            override val presentation: ScreenPresentation
                get() = ScreenPresentation.Dialog
        }
    }

    /** 測試共用的分頁 */
    private companion object {

        /** 第一個分頁 */
        const val FIRST_TAB = "first"

        /** 第二個分頁 */
        const val SECOND_TAB = "second"

        /** 每個分頁的第一個畫面 */
        val roots: Map<String, TestKey> = mapOf(FIRST_TAB to TestKey.FirstRoot, SECOND_TAB to TestKey.SecondRoot)

        /** 分頁的第一個畫面以外，App 每一種會保存的畫面 */
        val persistentKeys: List<AppScreenKey> = listOf(
            AppScreenKey.OrderDetail("A"),
            AppScreenKey.OrderForm(OrderFormOpening.New(campaignName = "四月韓國團")),
            AppScreenKey.OrderForm(OrderFormOpening.New(campaignName = null)),
            AppScreenKey.OrderForm(OrderFormOpening.Existing("A")),
            AppScreenKey.OrderForm(OrderFormOpening.Merge("A", "B", keptPhotoHashes = listOf("hash1", "hash2"))),
            AppScreenKey.OrderMerge("A"),
            AppScreenKey.CampaignDetail("C1"),
            AppScreenKey.CampaignForm("C1"),
            AppScreenKey.CampaignForm(campaignId = null),
            AppScreenKey.ExchangeRates,
            AppScreenKey.Customers,
            AppScreenKey.OrderSources,
            AppScreenKey.ProductCategories,
            AppScreenKey.PaymentMethods,
            AppScreenKey.FeeItems,
            AppScreenKey.ReconciliationStatuses,
            AppScreenKey.Quote,
            AppScreenKey.Settings,
        )
    }
}
