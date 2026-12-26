@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreFaultReporter
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.customers.CustomersContent
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestCoroutineScheduler
import kotlinx.coroutines.test.runTest
import org.koin.core.module.Module
import org.koin.dsl.module

/** 客戶頁的 Store 由容器組裝的單元測試 */
class CustomersStoreBindingTest {

    /** 回報過的錯誤種類 */
    private val faults = mutableListOf<StoreFaultKind>()

    /** 驗證共用模組加上各平台提供的綁定就能建立客戶頁的 Store，而且讀得到帳本查詢的結果 */
    @Test
    fun buildCustomersStore_測試容器_收到帳本查詢的結果() = runTest {
        // Given
        val koin = makeIsolatedKoin(makeConfiguration(), platformModules = listOf(makePlatformModule(testScheduler)))

        // When
        val store = koin.buildCustomersStore()
        val content = store.state.first { it.content != CustomersContent.Loading }.content

        // Then
        // 資料庫沒有開啟，所以查詢的結果是讀取失敗
        assertEquals(CustomersContent.Failed, content)
        assertEquals(listOf(StoreFaultKind.LOAD_FAILED), faults)
        store.close()
        koin.get<CoroutineScope>(ledgerQueryScope).cancel()
    }

    /**
     * 平台模組的替身
     *
     * @param scheduler Store 的兩個派送器使用的排程器
     * @return 註冊 [DriverFactory]、[NameCollator] 與 [StoreRuntime] 單例的模組
     */
    private fun makePlatformModule(scheduler: TestCoroutineScheduler): Module = module {
        single<DriverFactory> { makeUnopenedDriverFactory() }
        single<NameCollator> { NameCollator { lhs, rhs -> lhs.compareTo(rhs) } }
        single {
            StoreRuntime(
                mainDispatcher = StandardTestDispatcher(scheduler),
                computeDispatcher = StandardTestDispatcher(scheduler),
                isMainThread = { true },
                faultReporter = object : StoreFaultReporter {
                    /**
                     * 記下錯誤的種類
                     *
                     * @param kind 錯誤的種類
                     * @param detail 不使用
                     */
                    override fun report(kind: StoreFaultKind, detail: String) {
                        faults.add(kind)
                    }
                },
            )
        }
    }
}
