package com.leoho.buyledger.shared.debugsupport

/** UI 測試啟動時要寫入的種子資料組合；兩個平台使用同一批 */
public enum class SeedProfile {

    /** 完全不寫入，用於驗證各畫面的空狀態 */
    EMPTY,

    /** 只寫主檔、不寫訂單 */
    LOOKUPS_ONLY,

    /** 主檔與 3 筆訂單：當天、前一天、7 天前各 1 筆，狀態各異 */
    MINIMAL_ORDERS,

    /** 主檔與 8 筆訂單，涵蓋多種狀態與幣別 */
    FULL_ORDERS,

    /** 一筆使用無卡付款方式並帶無卡折抵與補款的訂單，供清除無卡旗標後的回溯重算驗收 */
    PAYMENT_METHOD_CORRECTION,

    /** 2 筆來源訂單與 1 筆合併結果，供營收歸屬跨畫面一致性驗收 */
    REVENUE_ATTRIBUTION,

    /** 主檔、2 個開團與 8 筆訂單 */
    CAMPAIGNS_WITH_ORDERS,

    /** 3 筆可合併的訂單，供合併流程測試 */
    MERGE_CANDIDATES,

    /** 2 筆可合併的訂單，照片合計超過一筆訂單的上限，供挑選照片的步驟測試 */
    MERGE_PHOTOS,

    /** 1 筆含 5 張照片的訂單，供照片上限測試 */
    PHOTOS,

    /** 5 筆訂單與 4 位客戶，供客戶排行測試 */
    CUSTOMER_RANKING,

    /** 12 個月的訂單，供走勢圖與熱力圖測試 */
    INSIGHTS_RANGE,

    /** 分類篩選的一般情境：2 個進行中開團、1 個已收單開團、10 筆訂單與 8 個商品類別 */
    CATEGORY_FILTER,

    /** 分類篩選的大量情境：300 個商品類別 (5 個進行中) 與 30 種付款方式 */
    CATEGORY_FILTER_LARGE,
}
