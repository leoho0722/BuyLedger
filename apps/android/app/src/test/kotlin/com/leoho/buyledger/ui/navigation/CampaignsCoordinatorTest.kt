package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試開團分頁裡案例表以外的規則：表單與詳情的結果，以及目前在最上面的畫面 */
class CampaignsCoordinatorTest {

    /** 開團分頁的返回堆疊 */
    private val backStack = TabBackStack<AppScreenKey>(root = AppScreenKey.CampaignList, restored = null)

    /** 代替四個根畫面的 Store */
    private val rootStores = MockRootStores()

    /** 要求過的目的地 */
    private val destinations = mutableListOf<Destination>()

    /** 受測的導覽 */
    private val coordinator = CampaignsCoordinator(
        backStack = backStack,
        list = { StoreHandle(rootStores.campaignList.store) {} },
        navigate = destinations::add,
    )

    /** 清單之上的畫面 */
    private val screens: List<AppScreenKey>
        get() = backStack.entries.drop(1).map { it.key }

    /** 驗證表單儲存或取消之後只關閉自己，底下的詳情保留 */
    @Test
    fun handleForm_儲存或取消_只關閉表單() {
        for (output in listOf(CampaignEditFormOutput.Saved, CampaignEditFormOutput.CloseRequested)) {
            // Given
            coordinator.showDetail("C1")
            coordinator.showForm("C1")

            // When
            coordinator.handleForm(backStack.entries.last().id, output)

            // Then
            assertEquals(listOf<AppScreenKey>(AppScreenKey.CampaignDetail("C1")), screens, "輸出：$output")
        }
    }

    /** 驗證表單開著時不換掉底下的詳情，輸入中的內容不會消失 */
    @Test
    fun showDetail_開著表單_不做事() {
        // Given
        coordinator.showDetail("C1")
        coordinator.showForm("C1")
        val entries = backStack.entries

        // When
        coordinator.showDetail("C2")

        // Then
        assertEquals(entries, backStack.entries)
    }

    // spectra-scenario: navigation-path-integrity / Deletion invalidates the destination without replacement
    /** 驗證開團刪除之後由詳情要求關閉，已經換成另一個開團時不受影響 */
    @Test
    fun handleDetail_要求關閉_只關閉送出要求的那一層() {
        // Given
        coordinator.showDetail("C1")
        val firstEntryId = backStack.entries.last().id
        coordinator.showDetail("C2")
        val secondEntryId = backStack.entries.last().id

        // When
        coordinator.handleDetail(firstEntryId, CampaignDetailOutput.CloseRequested)
        val afterLateRequest = screens
        coordinator.handleDetail(secondEntryId, CampaignDetailOutput.CloseRequested)

        // Then
        assertEquals(listOf<AppScreenKey>(AppScreenKey.CampaignDetail("C2")), afterLateRequest)
        assertEquals(emptyList(), screens)
    }

    /** 驗證開關詳情與表單時，都能分辨最上面是清單、詳情還是表單，確認框與通知才只由那一個畫面顯示 */
    @Test
    fun openDetailId_開關詳情與表單_符合最上面的畫面() {
        // Given
        val shown = mutableListOf(coordinator.openDetailId to coordinator.isPresentingItem)

        // When
        val steps = listOf(
            { coordinator.showDetail("C1") },
            { coordinator.showForm("C1") },
            { coordinator.handleForm(backStack.entries.last().id, CampaignEditFormOutput.Saved) },
            { coordinator.handleDetail(backStack.entries.last().id, CampaignDetailOutput.CloseRequested) },
            { coordinator.showForm(campaignId = null) },
        )
        for (step in steps) {
            step()
            shown += coordinator.openDetailId to coordinator.isPresentingItem
        }

        // Then
        val expected = listOf(null to false, "C1" to false, "C1" to true, "C1" to false, null to false, null to true)
        assertEquals(expected, shown)
    }

    /** 驗證清單與詳情要求的目的地都交給 App 層級的導覽 */
    @Test
    fun handle_要求開啟目的地_轉交出去() {
        // Given
        val form = Destination.CampaignForm("C1")
        val order = Destination.OrderDetail("A")

        // When
        coordinator.handleList(CampaignListOutput.Navigate(form))
        coordinator.handleDetail(entryId = 1, CampaignDetailOutput.Navigate(order))

        // Then
        assertEquals(listOf<Destination>(form, order), destinations)
    }
}
