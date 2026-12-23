package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import kotlin.time.Instant

/**
 * 一筆代購訂單；金額除了商品單價都是新台幣
 *
 * @property id 訂單編號；合併後還沒儲存的訂單為空字串
 * @property customer 客戶資料
 * @property status 訂單狀態
 * @property currency 商品幣別
 * @property date 訂單日期
 * @property items 商品項目
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 商品來源國的當地運費
 * @property chargedAmount 向客戶收取的金額
 * @property cardlessDeductionAmount 無卡付款的折抵金額
 * @property cardlessSupplementAmount 無卡付款的補款金額
 * @property orderSource 訂單來源名稱
 * @property categories 商品類別名稱
 * @property paymentMethod 付款方式名稱
 * @property notes 備註；沒有時為空字串
 * @property reconciliationStatus 對帳狀態；不需要對帳時為空字串
 * @property campaignNames 所屬的開團名稱；散單為空清單
 * @property paymentReceiptStatus 收款進度
 * @property photos 照片
 * @property mergedSourceIds 合併前的訂單編號；不是合併產生的訂單為空清單
 * @property feeEntries 費用清單，同一張訂單的費用名稱不重複
 */
public data class LedgerOrder(
    val id: String,
    val customer: LedgerCustomer,
    val status: OrderStatus,
    val currency: CurrencyCode,
    val date: Instant,
    val items: List<LedgerOrderItem>,
    val itemCost: BigDecimal,
    val domesticShipping: BigDecimal,
    val internationalShipping: BigDecimal,
    val foreignDomesticShipping: BigDecimal,
    val chargedAmount: BigDecimal,
    val cardlessDeductionAmount: BigDecimal,
    val cardlessSupplementAmount: BigDecimal,
    val orderSource: String,
    val categories: List<String>,
    val paymentMethod: String,
    val notes: String,
    val reconciliationStatus: String,
    val campaignNames: List<String>,
    val paymentReceiptStatus: PaymentReceiptStatus,
    val photos: List<PhotoRef>,
    val mergedSourceIds: List<String>,
    val feeEntries: List<OrderFeeEntry>,
) {

    /** 是否由多筆訂單合併而成 */
    val isMergeResult: Boolean
        get() = mergedSourceIds.isNotEmpty()
}
