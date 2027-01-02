package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals

/** `CurrencyCode` 的單元測試 */
class CurrencyCodeTest {

    // spectra-scenario: kmp-shared-module / A currency outside the default candidates
    /** 驗證預設清單以外的幣別也能建立，代碼原樣保存 */
    @Test
    fun 建立_預設清單以外的幣別_保留原本的代碼() {
        assertEquals("HKD", CurrencyCode("HKD").storedValue)
    }
}
