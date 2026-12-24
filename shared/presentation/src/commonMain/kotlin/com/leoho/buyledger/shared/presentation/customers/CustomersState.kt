package com.leoho.buyledger.shared.presentation.customers

import com.leoho.buyledger.shared.coremodel.CustomerTier

/**
 * 客戶頁的狀態
 *
 * @property content 畫面要顯示的內容
 */
public data class CustomersState(val content: CustomersContent)

/** 客戶頁顯示的內容 */
public sealed interface CustomersContent {

    /** 第一次讀取或重試中，還沒有內容 */
    public data object Loading : CustomersContent

    /** 還沒有讀到任何內容就失敗了 */
    public data object Failed : CustomersContent

    /**
     * 已經讀到訂單
     *
     * @property customers 依累計消費由高到低排列的客戶，消費相同時依名稱；沒有訂單時是空清單
     */
    public data class Loaded(val customers: List<CustomerItem>) : CustomersContent
}

/**
 * 客戶名單的一列
 *
 * @property name 客戶名稱
 * @property initials 顯示在頭像上的姓名縮寫
 * @property tier 客戶分級
 * @property orderCount 計入營收的訂單筆數
 * @property totalSpent 累計消費的正規化十進位字串，單位是新台幣
 * @property lastOrderEpochMillis 最近一筆訂單的日期 (Unix 毫秒)，不限計入營收的訂單
 */
public data class CustomerItem(
    val name: String,
    val initials: String,
    val tier: CustomerTier,
    val orderCount: Int,
    val totalSpent: String,
    val lastOrderEpochMillis: Long,
)
