package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.flow.take
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.flow.withIndex
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals

/** 共用模組在 Android 的組裝；測試沒有裝置，所以資料庫不開啟，有資料庫的行為由 `:data` 的測試在這個目標執行 */
class AndroidLedgerCompositionTest {

    /** 驗證經 Android 的入口取得帳本查詢的來源，訂閱收到讀取結果，要求重試時再讀一次 */
    @Test
    fun ledgerQueries_android組裝_訂閱與重試都收到結果() = runTest {
        // Given
        val environment = makeHostEnvironment(StandardTestDispatcher(testScheduler))
        val orders = environment.koin.get<LedgerQueries>().orders

        // When
        val results = orders.results
            .withIndex()
            .onEach { if (it.index == 0) orders.reload() }
            .take(2)
            .toList()

        // Then
        val unavailable = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        assertEquals(listOf(unavailable, unavailable), results.map { it.value.content })
        environment.close()
    }

    /** 驗證 Android 的組裝取得可以寫入的 repository，結果只反映資料庫沒有開啟 */
    @Test
    fun removeOrder_android組裝_只因資料庫沒有開啟而失敗() = runTest {
        // Given
        val environment = makeHostEnvironment(StandardTestDispatcher(testScheduler))
        val repository = environment.koin.get<OrderRepository>()

        // When
        val result = repository.removeOrder("A1")

        // Then
        assertEquals(PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable), result)
        environment.close()
    }
}
