package com.leoho.buyledger.shared.bridge

/** 合成訂單清單處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface SyntheticOrderListIntent {

    /**
     * 使用者改了搜尋文字
     *
     * @property text 搜尋欄目前的內容
     */
    public data class SearchTextChanged(val text: String) : SyntheticOrderListIntent

    /**
     * 使用者改了自由文字欄
     *
     * @property text 欄位目前的內容
     */
    public data class NoteChanged(val text: String) : SyntheticOrderListIntent

    /**
     * 改變金額；不檢查格式，測試以它放進格式錯誤的內容
     *
     * @property amount 新的金額，正常情況是正規化十進位字串
     */
    public data class AmountChanged(val amount: String) : SyntheticOrderListIntent

    /** 使用者要求儲存 */
    public data object SaveRequested : SyntheticOrderListIntent

    /** 以相同的內容重新建立全部的列，代表底下的資料改變 */
    public data object RebuildRequested : SyntheticOrderListIntent

    /**
     * 改變一列的實收金額；不檢查格式，測試以它放進格式錯誤的內容
     *
     * 以送出當時的列重建，所以要等前一次建立完成才送出
     *
     * @property id 要改的訂單編號
     * @property total 新的實收金額
     */
    public data class RowTotalReplaced(val id: String, val total: String) : SyntheticOrderListIntent
}

/**
 * 全部的列已經建立
 *
 * @property rows 依時間先後排列的列
 */
internal data class SyntheticRowsBuilt(val rows: List<SyntheticOrderRow>) : SyntheticOrderListIntent
