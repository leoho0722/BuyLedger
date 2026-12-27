package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlin.time.Instant

/**
 * 訂單清單的一列
 *
 * 只在帳本內容改變時建立，篩選時沿用同一個物件
 *
 * @property id 訂單編號
 * @property customerName 客戶名稱
 * @property status 訂單狀態
 * @property orderedAtEpochMillis 訂單日期 (Unix 毫秒)
 * @property itemSummary 商品摘要，每項商品一行「名稱 x數量」；沒有商品時為 `null`
 * @property categories 類別名稱，去掉頭尾空白與空的項目
 * @property revenue 實際收款的正規化十進位字串，單位是新台幣
 * @property profit 淨獲利的正規化十進位字串，單位是新台幣
 * @property canMerge 能不能從這筆訂單開始合併
 * @property date 篩選日期區間用的訂單日期
 * @property searchKey 搜尋比對用的文字
 * @property categoryKeys 篩選類別用的比較字串
 * @property paymentKey 篩選付款方式用的比較字串
 */
@ConsistentCopyVisibility
public data class OrderListRow internal constructor(
    val id: String,
    val customerName: String,
    val status: OrderStatus,
    val orderedAtEpochMillis: Long,
    val itemSummary: String?,
    val categories: List<String>,
    val revenue: String,
    val profit: String,
    val canMerge: Boolean,
    internal val date: Instant,
    internal val searchKey: String,
    internal val categoryKeys: Set<String>,
    internal val paymentKey: String,
) {

    /**
     * 建立只有畫面內容的列，供平台的預覽與測試使用
     *
     * @param id 訂單編號
     * @param customerName 客戶名稱
     * @param status 訂單狀態
     * @param orderedAtEpochMillis 訂單日期 (Unix 毫秒)
     * @param itemSummary 商品摘要，沒有商品時為 `null`
     * @param categories 類別名稱
     * @param revenue 實際收款的正規化十進位字串
     * @param profit 淨獲利的正規化十進位字串
     * @param canMerge 能不能從這筆訂單開始合併
     */
    public constructor(
        id: String,
        customerName: String,
        status: OrderStatus,
        orderedAtEpochMillis: Long,
        itemSummary: String?,
        categories: List<String>,
        revenue: String,
        profit: String,
        canMerge: Boolean,
    ) : this(
        id,
        customerName,
        status,
        orderedAtEpochMillis,
        itemSummary,
        categories,
        revenue,
        profit,
        canMerge,
        date = Instant.fromEpochMilliseconds(orderedAtEpochMillis),
        searchKey = "",
        categoryKeys = emptySet(),
        paymentKey = "",
    )
}

/**
 * 同一天的列
 *
 * @property kind 這一天和今天的關係，畫面依它決定標題的寫法
 * @property dayStartEpochMillis 這一天開始的時間 (Unix 毫秒)
 * @property rows 依日期由新到舊排列，時間相同時依編號
 */
public data class OrderListSection(
    val kind: OrderListSectionKind,
    val dayStartEpochMillis: Long,
    val rows: List<OrderListRow>,
)

/** 一個日期區段和今天的關係 */
public enum class OrderListSectionKind {

    /** 今天 */
    TODAY,

    /** 昨天 */
    YESTERDAY,

    /** 今年的其他日子 */
    SAME_YEAR,

    /** 其他年份 */
    OTHER_YEAR,
}
