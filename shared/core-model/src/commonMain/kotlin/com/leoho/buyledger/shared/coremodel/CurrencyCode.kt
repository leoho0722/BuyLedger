package com.leoho.buyledger.shared.coremodel

import kotlin.jvm.JvmInline

/**
 * 交易幣別的 ISO 4217 代碼
 *
 * 任何代碼都原樣保存；幣別清單由匯率服務提供，所以不是列舉
 *
 * @property storedValue 三位代碼，例如 `TWD`
 */
@JvmInline
public value class CurrencyCode(public val storedValue: String) {

    /** 程式直接指名的幣別代碼 */
    public companion object {

        /** 新台幣，所有金額的基準幣別 */
        public val TWD: CurrencyCode = CurrencyCode("TWD")
    }
}
