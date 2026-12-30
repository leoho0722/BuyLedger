package com.leoho.buyledger.shared.presentation.orderdetail

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.presentation.OrderStatusOption

/**
 * 訂單詳情的狀態
 *
 * @property content 畫面要顯示的內容
 * @property isSaving 狀態變更或刪除還沒完成；期間不接受另一個寫入
 * @property isConfirmingDeletion 是否正在詢問要不要刪除
 * @property notice 要顯示的說明；沒有時為 `null`
 * @property isClosing 已經要求關閉，之後的操作沒有作用
 */
public data class OrderDetailState(
    val content: OrderDetailContent,
    val isSaving: Boolean,
    val isConfirmingDeletion: Boolean,
    val notice: OrderDetailNotice?,
    val isClosing: Boolean,
)

/** 訂單詳情顯示的內容 */
public sealed interface OrderDetailContent {

    /** 第一次讀取或重試中，還沒有內容 */
    public data object Loading : OrderDetailContent

    /** 還沒有讀到任何內容就失敗了 */
    public data object Failed : OrderDetailContent

    /**
     * 已經讀到訂單
     *
     * @property detail 訂單的顯示內容
     */
    public data class Loaded(val detail: OrderDetailData) : OrderDetailContent
}

/**
 * 一筆訂單的顯示內容；不含照片
 *
 * @property id 訂單編號
 * @property displayId 顯示用的訂單編號短碼
 * @property customerName 客戶名稱
 * @property status 訂單狀態
 * @property dateEpochMillis 訂單日期 (Unix 毫秒)
 * @property currencyCode 交易幣別代碼，商品小計以它顯示
 * @property orderSource 去除前後空白的訂單來源；空白時為 `null`
 * @property categories 去除前後空白且非空的商品類別
 * @property campaignNames 去除前後空白且非空的開團名稱；空清單代表未歸團
 * @property financials 獲利與收款摘要
 * @property cardless 無卡明細；折抵與補款都不大於 0 時為 `null`
 * @property costBreakdown 成本拆解；總成本不大於 0 時為 `null`
 * @property items 商品明細
 * @property notes 備註原文；去除前後空白後是空的時為 `null`
 * @property statusOptions 狀態選單的選項
 * @property canMerge 是否提供合併
 */
public data class OrderDetailData(
    val id: String,
    val displayId: String,
    val customerName: String,
    val status: OrderStatus,
    val dateEpochMillis: Long,
    val currencyCode: String,
    val orderSource: String?,
    val categories: List<String>,
    val campaignNames: List<String>,
    val financials: OrderDetailFinancials,
    val cardless: OrderDetailCardless?,
    val costBreakdown: OrderDetailCostBreakdown?,
    val items: List<OrderDetailItem>,
    val notes: String?,
    val statusOptions: List<OrderStatusOption>,
    val canMerge: Boolean,
)

/**
 * 獲利與收款摘要；金額是正規化十進位字串，單位是新台幣
 *
 * @property revenue 實際收款
 * @property totalCost 總成本
 * @property fees 費用合計
 * @property profit 獲利
 * @property isProfitNegative 獲利是否小於 0
 * @property margin 獲利占收款的比例 (0.5 是 50%)；收款不大於 0 時為 `null`
 */
public data class OrderDetailFinancials(
    val revenue: String,
    val totalCost: String,
    val fees: String,
    val profit: String,
    val isProfitNegative: Boolean,
    val margin: String?,
)

/**
 * 無卡明細
 *
 * @property deductionAmount 折抵金額的正規化十進位字串
 * @property supplementAmount 補款金額的正規化十進位字串
 */
public data class OrderDetailCardless(val deductionAmount: String, val supplementAmount: String)

/**
 * 成本拆解
 *
 * @property totalCost 總成本的正規化十進位字串
 * @property components 金額大於 0 的成本項目，固定項目在前、費用項目依名稱排列
 */
public data class OrderDetailCostBreakdown(val totalCost: String, val components: List<OrderDetailCostComponent>)

/**
 * 成本拆解的一個項目
 *
 * @property identifier 項目的識別字串，固定項目與同名的費用項目不會相同
 * @property kind 項目的種類，標題與顏色由平台依種類決定
 * @property amount 金額的正規化十進位字串
 */
public data class OrderDetailCostComponent(
    val identifier: String,
    val kind: OrderDetailCostKind,
    val amount: String,
)

/** 成本項目的種類 */
public sealed interface OrderDetailCostKind {

    /** 商品成本 */
    public data object ItemCost : OrderDetailCostKind

    /** 國內運費 */
    public data object DomesticShipping : OrderDetailCostKind

    /** 國際運費 */
    public data object InternationalShipping : OrderDetailCostKind

    /** 來源國當地運費 */
    public data object ForeignDomesticShipping : OrderDetailCostKind

    /**
     * 費用項目
     *
     * @property name 使用者輸入的費用名稱，原樣顯示
     * @property index 在列出的費用中的位置 (從 0 起算)，平台依它輪流上色
     */
    public data class Fee(val name: String, val index: Int) : OrderDetailCostKind
}

/**
 * 商品明細的一列
 *
 * @property id 商品的識別值
 * @property name 商品名稱
 * @property quantity 數量
 * @property subtotal 小計的正規化十進位字串，單位是訂單的交易幣別
 */
public data class OrderDetailItem(
    val id: String,
    val name: String,
    val quantity: Int,
    val subtotal: String,
)

/** 訂單詳情要告知使用者的事 */
public enum class OrderDetailNotice {

    /** 狀態變更沒有儲存 */
    STATUS_UPDATE_FAILED,

    /** 刪除失敗 */
    DELETE_FAILED,

    /** 訂單已經在別處改過，狀態變更沒有儲存，畫面是目前的內容 */
    CHANGED_ELSEWHERE,

    /** 訂單已經在別處刪除，狀態變更沒有儲存 */
    REMOVED_ELSEWHERE,

    /** 不能手動把訂單改成已合併 */
    MERGED_STATUS_REJECTED,
}
