package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags

/**
 * 一次新增主檔項目
 *
 * @property name 輸入的名稱，可能含頭尾空白
 * @property flags 新付款方式的分類；其他種類的主檔不使用
 */
public data class LookupItemAddition(
    val name: String,
    val flags: PaymentMethodFlags,
)
