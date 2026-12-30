package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailOutput
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailNotice
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderlist.OrderListIntent
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeOutput

/** 案例表裡詳情關閉的原因 */
private val detailNotices = mapOf(
    "changedElsewhere" to OrderDetailNotice.CHANGED_ELSEWHERE,
    "removedElsewhere" to OrderDetailNotice.REMOVED_ELSEWHERE,
)

/**
 * 全部事情發生之後的結果，案例表與受測對象各組出一份來比對
 *
 * @property selectedTab 目前的分頁
 * @property stacks 每個分頁在第一個畫面之上的畫面，不含表單
 * @property form 開著的表單；沒有時為 `null`
 * @property opened 建立的畫面，依名稱排序
 * @property closed 關閉的畫面，依名稱排序
 * @property listRequests 訂單清單收到的意圖
 * @property closedDetailNotice 還沒看過的詳情關閉原因；沒有時為 `null`
 * @property isShowingUnpaidOnly 下一個開團詳情是否只看未收款的訂單
 */
internal data class NavigationOutcome(
    val selectedTab: AppTab,
    val stacks: Map<AppTab, List<AppScreenKey>>,
    val form: AppScreenKey?,
    val opened: List<AppScreenKey>,
    val closed: List<AppScreenKey>,
    val listRequests: List<OrderListIntent>,
    val closedDetailNotice: OrderDetailNotice?,
    val isShowingUnpaidOnly: Boolean,
)

/**
 * 依名稱排序，比對時不計較建立與關閉的先後
 *
 * @receiver 建立或關閉的畫面
 * @return 內容相同、順序固定的清單
 */
internal fun List<AppScreenKey>.sortedByName(): List<AppScreenKey> = sortedBy { it.toString() }

/**
 * 轉成可以和受測對象比對的結果
 *
 * @receiver 案例表的一個案例
 * @return 沒有列出的分頁和一開始相同
 */
internal fun NavigationCase.expectedOutcome(): NavigationOutcome {
    val stacks = parseStacks(input.start.stacks) + parseStacks(expected.stacks)
    return NavigationOutcome(
        selectedTab = parseTab(expected.tab),
        stacks = AppTab.entries.associateWith { stacks[it].orEmpty() },
        form = expected.form?.let(::parseScreen),
        opened = expected.opened.map(::parseScreen).sortedByName(),
        closed = expected.closed.map(::parseScreen).sortedByName(),
        listRequests = listOfNotNull(expected.listRequest?.let(::parseListRequest)),
        closedDetailNotice = expected.closedDetailNotice?.let { detailNotices.getValue(it) },
        isShowingUnpaidOnly = expected.isShowingUnpaidOnly,
    )
}

/**
 * 轉成可以還原的返回堆疊
 *
 * @receiver 案例一開始的狀態
 * @return 表單放在目前分頁的最上面
 */
internal fun NavigationStart.toSnapshot(): TabNavigationSnapshot<AppScreenKey> {
    val selectedTab = parseTab(tab)
    val screens = parseStacks(stacks)
    val openForm = form?.let(::parseScreen)
    return TabNavigationSnapshot(
        selectedTabId = selectedTab.name,
        backStacks = AppTab.entries.associate { appTab ->
            val keys = listOf(appTab.root) + screens[appTab].orEmpty() +
                listOfNotNull(openForm.takeIf { appTab == selectedTab })
            val entries = keys.mapIndexed { index, key -> BackStackEntry(index.toLong(), key) }
            appTab.name to BackStackSnapshot(nextId = keys.size.toLong(), entries = entries)
        },
    )
}

/**
 * 讀出分頁
 *
 * @param text 案例表的寫法，例如 `orders`
 * @return 對應的分頁
 * @throws IllegalArgumentException 沒有這個分頁時
 */
internal fun parseTab(text: String): AppTab = AppTab.valueOf(text.uppercase())

/**
 * 讀出分頁的顯示或離開
 *
 * @param text 案例表的寫法，例如 `orders:hidden`
 * @return 對應的分頁與是否在畫面上
 * @throws IllegalStateException 不是顯示也不是離開時
 */
internal fun parseTabVisibility(text: String): TabVisibility {
    val (tab, visibility) = text.split(":")
    return when (visibility) {
        "visible" -> TabVisibility(parseTab(tab), isVisible = true)
        "hidden" -> TabVisibility(parseTab(tab), isVisible = false)
        else -> error("不是顯示也不是離開：$text")
    }
}

/**
 * 讀出畫面
 *
 * @param text 案例表的寫法，例如 `orderDetail:A`
 * @return 對應的畫面
 * @throws IllegalStateException 沒有這個畫面時
 */
internal fun parseScreen(text: String): AppScreenKey {
    val parts = text.split(":")
    return when (parts.first()) {
        "customers" -> AppScreenKey.Customers
        "settings" -> AppScreenKey.Settings
        "aboveSettings" -> AppScreenKey.AiSummary(requestId = 1)
        "orderDetail" -> AppScreenKey.OrderDetail(parts[1])
        "orderForm" -> AppScreenKey.OrderForm(parseOpening(parts.drop(1)))
        "orderMerge" -> AppScreenKey.OrderMerge(parts[1])
        "campaignDetail" -> AppScreenKey.CampaignDetail(parts[1])
        "campaignForm" -> AppScreenKey.CampaignForm(parseCampaignId(parts[1]))
        else -> error("沒有這個畫面：$text")
    }
}

/**
 * 讀出目的地
 *
 * @param text 案例表的寫法，例如 `ordersOfCustomer:王`
 * @return 對應的目的地
 * @throws IllegalStateException 沒有這個目的地時
 */
internal fun parseDestination(text: String): Destination {
    val parts = text.split(":")
    return when (parts.first()) {
        "ordersOfCustomer" -> Destination.OrdersOfCustomer(parts[1])
        "ordersOfCategory" -> Destination.OrdersOfCategory(parts[1])
        "orderList" -> Destination.OrderList
        "orderDetail" -> Destination.OrderDetail(parts[1])
        "orderForm" -> Destination.OrderForm(parseOpening(parts.drop(1)).toSeed())
        "orderMerge" -> Destination.OrderMerge(parts[1])
        "campaignList" -> Destination.CampaignList
        "campaignDetail" -> Destination.CampaignDetail(parts[1])
        "campaignForm" -> Destination.CampaignForm(parseCampaignId(parts[1]))
        "settings" -> Destination.Settings
        "migrationStatus" -> Destination.MigrationStatus
        else -> error("沒有這個目的地：$text")
    }
}

/**
 * 讀出訂單詳情的輸出
 *
 * @param name 輸出的名稱
 * @param value 關閉的原因
 * @return 對應的輸出
 * @throws IllegalStateException 沒有這個輸出時
 */
internal fun parseOrderDetailOutput(name: String, value: String?): OrderDetailOutput = when (name) {
    "closeRequested" -> OrderDetailOutput.CloseRequested
    "noticeRaised" -> OrderDetailOutput.NoticeRaised(detailNotices.getValue(value.orEmpty()))
    else -> error("沒有這個輸出：$name")
}

/**
 * 讀出合併流程的輸出
 *
 * @param name 輸出的名稱
 * @param value 合併之後要確認的表單
 * @return 對應的輸出
 * @throws IllegalStateException 沒有這個輸出時
 */
internal fun parseOrderMergeOutput(name: String, value: String?): OrderMergeOutput = when (name) {
    "closeRequested" -> OrderMergeOutput.CloseRequested

    "sourcesSelected" -> {
        val opening = parseOpening(value.orEmpty().split(":").drop(1))
        OrderMergeOutput.SourcesSelected(opening.toSeed() as OrderEditSeed.Merge)
    }

    else -> error("沒有這個輸出：$name")
}

/**
 * 讀出開團詳情的輸出
 *
 * @param name 輸出的名稱
 * @param value 是否只看未收款的訂單
 * @return 對應的輸出
 * @throws IllegalStateException 沒有這個輸出時
 */
internal fun parseCampaignDetailOutput(name: String, value: String?): CampaignDetailOutput = when (name) {
    "unpaidOnlyChanged" -> CampaignDetailOutput.UnpaidOnlyChanged(value.orEmpty().toBooleanStrict())
    else -> error("沒有這個輸出：$name")
}

/**
 * 讀出每個分頁的畫面
 *
 * @param stacks 分頁與畫面，都是案例表的寫法
 * @return 有列出的分頁
 */
private fun parseStacks(stacks: Map<String, List<String>>): Map<AppTab, List<AppScreenKey>> =
    stacks.entries.associate { (tab, screens) -> parseTab(tab) to screens.map(::parseScreen) }

/**
 * 讀出開啟訂單表單的方式
 *
 * @param parts `new`、`existing` 加上編號，或 `merge` 加上兩個編號與以逗號分隔的照片雜湊
 * @return 對應的開啟方式
 * @throws IllegalStateException 沒有這種方式時
 */
private fun parseOpening(parts: List<String>): OrderFormOpening = when (parts.first()) {
    "new" -> OrderFormOpening.New(campaignName = null)
    "existing" -> OrderFormOpening.Existing(parts[1])
    "merge" -> OrderFormOpening.Merge(parts[1], parts[2], keptPhotoHashes = parts[3].split(","))
    else -> error("沒有這種開啟方式：${parts.first()}")
}

/**
 * 讀出要編輯的開團
 *
 * @param text 開團的識別碼，或新增時的 `new`
 * @return 開團的識別碼；新增時為 `null`
 */
private fun parseCampaignId(text: String): String? = text.takeIf { it != "new" }

/**
 * 讀出清單收到的篩選要求
 *
 * @param text 和目的地相同的寫法
 * @return 對應的意圖
 * @throws IllegalStateException 不是客戶或類別時
 */
private fun parseListRequest(text: String): OrderListIntent = when (val destination = parseDestination(text)) {
    is Destination.OrdersOfCustomer -> OrderListIntent.CustomerOrdersRequested(destination.customerName)
    is Destination.OrdersOfCategory -> OrderListIntent.CategoryOrdersRequested(destination.categoryName)
    else -> error("清單沒有這個要求：$text")
}
