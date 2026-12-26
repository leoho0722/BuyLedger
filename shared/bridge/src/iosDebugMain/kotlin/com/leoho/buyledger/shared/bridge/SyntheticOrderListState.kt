package com.leoho.buyledger.shared.bridge

/**
 * 合成訂單清單的狀態，用來量測大量資料的清單與驗證輸入
 *
 * 搜尋文字宣告在最前面：每次按鍵它都不同，比較兩個狀態時立刻結束，不必比到清單
 *
 * @property searchText 搜尋文字，逐字保存使用者輸入的內容
 * @property generation 列已經建立過幾次，0 代表還沒有建立；資料改變時加 1，用來等待新的列就緒
 * @property note 自由文字欄，逐字保存使用者輸入的內容
 * @property amount 金額欄的正規化十進位字串
 * @property sections 符合搜尋文字的列，依日期分組
 * @property rows 全部的列，搜尋時由它篩選；不給 Swift 使用
 */
public data class SyntheticOrderListState(
    val searchText: String,
    val generation: Int,
    val note: String,
    val amount: String,
    val sections: List<SyntheticOrderSection>,
    internal val rows: List<SyntheticOrderRow>,
)

/**
 * 同一天的列
 *
 * @property dayStartEpochMillis 這一天在 UTC 的 0 點 (Unix 毫秒)，每個區段都不同
 * @property rows 這一天的列，依時間先後排列
 */
public data class SyntheticOrderSection(
    val dayStartEpochMillis: Long,
    val rows: List<SyntheticOrderRow>,
)

/**
 * 清單的一列，內容和訂單清單實際顯示的相同
 *
 * 只在資料改變時建立；搜尋時沿用同一個物件
 *
 * @property id 訂單編號
 * @property customerName 客戶名稱
 * @property customerInitials 顯示在頭像上的姓名縮寫
 * @property itemSummary 商品摘要，每項商品一行
 * @property category 商品類別
 * @property status 訂單狀態的保存值
 * @property total 實收金額的正規化十進位字串
 * @property profit 獲利的正規化十進位字串，可以是負數
 * @property dayStartEpochMillis 訂單日期在 UTC 的 0 點 (Unix 毫秒)，分組使用
 * @property searchText 比對搜尋文字的內容，已經轉成小寫
 */
public data class SyntheticOrderRow(
    val id: String,
    val customerName: String,
    val customerInitials: String,
    val itemSummary: String,
    val category: String,
    val status: String,
    val total: String,
    val profit: String,
    internal val dayStartEpochMillis: Long,
    internal val searchText: String,
)
