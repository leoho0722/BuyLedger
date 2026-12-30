package com.leoho.buyledger.shared.presentation.dashboard

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.statistics.StatisticsInputs

/**
 * 總覽頁的狀態
 *
 * @property content 畫面要顯示的內容
 * @property activeOrderCount 進行中的訂單筆數，不限本月；讀到訂單時立刻更新，總覽不在畫面上時也是，供訂單分頁的徽章使用
 * @property inputs 計算使用的帳本內容與曆法，只給 reducer 使用
 * @property monthlyGoalTwd 計算使用的月目標，正規化十進位字串，`0` 代表未設定；只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class DashboardState internal constructor(
    val content: DashboardContent,
    val activeOrderCount: Int,
    internal val inputs: StatisticsInputs,
    internal val monthlyGoalTwd: String,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 畫面要顯示的內容
     * @param activeOrderCount 進行中的訂單筆數
     */
    public constructor(content: DashboardContent, activeOrderCount: Int) :
        this(content, activeOrderCount, StatisticsInputs(), monthlyGoalTwd = "0")
}

/** 總覽頁顯示的內容 */
public sealed interface DashboardContent {

    /** 第一次讀取或重試中，還沒有內容 */
    public data object Loading : DashboardContent

    /** 還沒有任何內容可以顯示就失敗了 */
    public data object Failed : DashboardContent

    /** 已經讀到訂單，但一筆都沒有 */
    public data object Onboarding : DashboardContent

    /**
     * 有訂單時的統計，全部以同一個時間與時區計算
     *
     * @property calculatedAtEpochMillis 計算當時的時間 (Unix 毫秒)，它所在的月份是本月
     * @property timeZoneId 計算採用的時區識別碼，照平台的寫法；日期標題要用同一個時區
     * @property month 本月的金額與筆數
     * @property activeOrderCount 進行中的訂單筆數，不限本月
     * @property goal 月目標與進度；沒有設定目標時為 `null`
     * @property profitTrend 近 12 個月的淨獲利，由舊到新，只用於走勢圖
     * @property ongoingCampaigns 進行中的開團，依開團清單的順序；沒有時是空清單
     * @property recentOrders 最近的訂單，由新到舊，最多 4 筆
     */
    public data class Overview(
        val calculatedAtEpochMillis: Long,
        val timeZoneId: String,
        val month: DashboardMonth,
        val activeOrderCount: Int,
        val goal: DashboardGoal?,
        val profitTrend: List<Double>,
        val ongoingCampaigns: List<OngoingCampaignItem>,
        val recentOrders: List<RecentOrderItem>,
    ) : DashboardContent
}

/**
 * 本月的金額與筆數，以及和上月的比較
 *
 * 金額與比例都是正規化十進位字串，金額的單位是新台幣，比例 0.5 是 50%
 *
 * @property revenue 營業額
 * @property cost 成本
 * @property profit 淨獲利
 * @property margin 毛利率；沒有營業額時是 `0`
 * @property orderCount 計入營收的訂單筆數
 * @property revenueChange 營業額相對上月的成長率；上月是 0 時為 `null`
 * @property costChange 成本相對上月的成長率；上月是 0 時為 `null`
 * @property profitChange 淨獲利相對上月的成長率；上月是 0 時為 `null`
 * @property marginChange 毛利率減去上月的毛利率，`0.024` 是 2.4 個百分點；上月沒有計入營收的訂單時為 `null`
 */
public data class DashboardMonth(
    val revenue: String,
    val cost: String,
    val profit: String,
    val margin: String,
    val orderCount: Int,
    val revenueChange: String?,
    val costChange: String?,
    val profitChange: String?,
    val marginChange: String?,
)

/**
 * 已經設定的月目標與進度
 *
 * @property amount 月目標的正規化十進位字串，單位是新台幣，一定大於 0
 * @property progress 本月淨獲利達成目標的比例，0 到 1，只用於進度條長度
 * @property percent 本月淨獲利達成目標的整數百分比，0 到 100，小數捨去
 */
public data class DashboardGoal(
    val amount: String,
    val progress: Double,
    val percent: Int,
)

/**
 * 一個進行中的開團與它的訂單彙總
 *
 * @property id 開團的識別碼
 * @property name 開團名稱
 * @property orderCount 訂單筆數
 * @property receivables 應收金額的正規化十進位字串，單位是新台幣
 * @property receivedAmount 已收金額的正規化十進位字串，單位是新台幣
 * @property receivedRatio 已收比例，只用於進度條長度；沒有應收金額時為 0
 * @property arrivedCount 已到貨的訂單筆數
 * @property expectedArrivalCount 未取消也未合併的訂單筆數
 * @property arrivalRatio 到貨比例，只用於進度條長度；[expectedArrivalCount] 為 0 時為 0
 */
public data class OngoingCampaignItem(
    val id: String,
    val name: String,
    val orderCount: Int,
    val receivables: String,
    val receivedAmount: String,
    val receivedRatio: Double,
    val arrivedCount: Int,
    val expectedArrivalCount: Int,
    val arrivalRatio: Double,
)

/**
 * 最近訂單的一列
 *
 * @property id 訂單編號
 * @property customerName 客戶名稱
 * @property status 訂單狀態
 * @property orderedAtEpochMillis 訂單日期 (Unix 毫秒)
 * @property itemSummary 商品摘要，每項商品一行「名稱 x數量」；沒有商品時為 `null`，替代文字由畫面決定
 * @property categories 商品類別名稱，可能含有空白的名稱
 * @property revenue 實際收款的正規化十進位字串，單位是新台幣
 * @property profit 獲利的正規化十進位字串，單位是新台幣
 */
public data class RecentOrderItem(
    val id: String,
    val customerName: String,
    val status: OrderStatus,
    val orderedAtEpochMillis: Long,
    val itemSummary: String?,
    val categories: List<String>,
    val revenue: String,
    val profit: String,
)
