package com.leoho.buyledger.shared.bridge

import kotlin.test.Test
import kotlin.test.assertNotSame

/** 共用模組清單的單元測試 */
class SharedKoinTest {

    // spectra-scenario: kmp-shared-module / Two tests need different clocks
    /** 驗證每次取得的都是新的模組；Koin 的單例存在模組裡，共用模組物件會讓容器互相影響 */
    @Test
    fun sharedModules_取用兩次_都是新的模組() {
        // When
        val (first, second) = List(2) { sharedModules(makeConfiguration()) }

        // Then
        first.zip(second).forEach { (module, other) -> assertNotSame(module, other) }
    }
}
