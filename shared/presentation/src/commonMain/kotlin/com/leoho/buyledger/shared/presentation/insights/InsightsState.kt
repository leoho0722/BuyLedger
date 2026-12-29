package com.leoho.buyledger.shared.presentation.insights

import com.leoho.buyledger.shared.presentation.statistics.StatisticsInputs

/**
 * 分析頁的狀態
 *
 * @property selectedRange 使用者選擇的趨勢期間，選擇後立刻改變
 * @property content 畫面要顯示的內容
 * @property inputs 計算使用的帳本內容與曆法，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class InsightsState internal constructor(
    val selectedRange: InsightsRange,
    val content: InsightsContent,
    internal val inputs: StatisticsInputs,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param selectedRange 使用者選擇的趨勢期間
     * @param content 畫面要顯示的內容
     */
    public constructor(selectedRange: InsightsRange, content: InsightsContent) :
        this(selectedRange, content, StatisticsInputs())
}

/** 分析頁的趨勢期間 */
public enum class InsightsRange {

    /** 過去 30 天，走勢圖每天一段 */
    THIRTY_DAYS,

    /** 過去 6 個月，走勢圖每月一段 */
    SIX_MONTHS,

    /** 過去 12 個月，走勢圖每月一段 */
    TWELVE_MONTHS,
}

/** 分析頁顯示的內容 */
public sealed interface InsightsContent {

    /** 第一次讀取或重試中，還沒有內容 */
    public data object Loading : InsightsContent

    /** 還沒有任何內容可以顯示就失敗了 */
    public data object Failed : InsightsContent

    /** 已經讀到訂單，但一筆都沒有 */
    public data object Empty : InsightsContent

    /**
     * 有訂單時的統計，全部以同一個時間與時區計算
     *
     * 金額與比例都是正規化十進位字串，金額的單位是新台幣，比例 0.5 是 50%
     *
     * @property range 走勢與期間獲利採用的期間；剛改選期間、還沒算完時和 [InsightsState.selectedRange] 不同
     * @property trend 走勢圖的每一段，由舊到新
     * @property totalProfit 期間內的淨獲利
     * @property profitChange 期間獲利相對上一個等長期間的成長率；上一個期間的獲利合計為 0 時為 `null`
     * @property categories 類別的獲利排行，由高到低，不受期間影響
     * @property costSegments 全部期間的成本結構，只列出大於 0 的項目
     * @property totalCost 全部期間的總成本
     * @property campaignRanks 開團的毛利排行，由高到低，只列出有訂單的開團
     * @property heatmap 近 8 週每天的下單筆數
     */
    public data class Analytics(
        val range: InsightsRange,
        val trend: List<InsightsTrendItem>,
        val totalProfit: String,
        val profitChange: String?,
        val categories: List<InsightsCategoryItem>,
        val costSegments: List<InsightsCostItem>,
        val totalCost: String,
        val campaignRanks: List<InsightsCampaignRankItem>,
        val heatmap: InsightsOrderHeatmap,
    ) : InsightsContent
}

/**
 * 走勢圖的一段
 *
 * @property label 期間的標籤，不隨語言改變；30 天是 `MM/dd`，6 個月是 `yyyy/MM`，12 個月是 `yy/MM`
 * @property profit 淨獲利的正規化十進位字串，單位是新台幣
 */
public data class InsightsTrendItem(val label: String, val profit: String)

/**
 * 類別獲利排行的一列
 *
 * @property name 類別名稱，不含頭尾空白
 * @property profit 累計獲利的正規化十進位字串，單位是新台幣
 * @property ratio 相對第一名的比例，0 到 1，只用於進度條長度
 */
public data class InsightsCategoryItem(
    val name: String,
    val profit: String,
    val ratio: Double,
)

/**
 * 成本結構的一項
 *
 * @property kind 成本的種類，標題與顏色由畫面依它決定
 * @property amount 金額的正規化十進位字串，單位是新台幣，一定大於 0
 */
public data class InsightsCostItem(val kind: InsightsCostKind, val amount: String)

/** 成本的種類；費用和固定項目分開，名稱剛好相同時也分得出來 */
public sealed interface InsightsCostKind {

    /** 商品成本 */
    public data object ItemCost : InsightsCostKind

    /** 國內運費 */
    public data object DomesticShipping : InsightsCostKind

    /** 國際運費 */
    public data object InternationalShipping : InsightsCostKind

    /** 來源國的當地運費 */
    public data object ForeignDomesticShipping : InsightsCostKind

    /**
     * 一個費用項目
     *
     * @property name 費用名稱，是使用者輸入的文字，不翻譯
     */
    public data class Fee(val name: String) : InsightsCostKind
}

/**
 * 開團毛利排行的一列
 *
 * @property id 開團的識別碼
 * @property rank 名次，從 1 開始
 * @property campaignName 開團名稱
 * @property profit 毛利的正規化十進位字串，單位是新台幣
 * @property ratio 相對第一名的比例，0 到 1，只用於長條長度
 */
public data class InsightsCampaignRankItem(
    val id: String,
    val rank: Int,
    val campaignName: String,
    val profit: String,
    val ratio: Double,
)

/**
 * 近 8 週每天的下單筆數
 *
 * @property cells 有訂單的格子，依週次再依星期排列；沒有列出的格子是 0 筆
 * @property maxCount 單日最高筆數；範圍內沒有訂單時為 1
 */
public data class InsightsOrderHeatmap(val cells: List<InsightsHeatmapCell>, val maxCount: Int)

/**
 * 熱力圖有訂單的一格
 *
 * @property week 第幾週，0 是最早的一週，7 是本週
 * @property weekday 星期幾，0 是週一，6 是週日
 * @property orderCount 下單筆數
 */
public data class InsightsHeatmapCell(
    val week: Int,
    val weekday: Int,
    val orderCount: Int,
)
