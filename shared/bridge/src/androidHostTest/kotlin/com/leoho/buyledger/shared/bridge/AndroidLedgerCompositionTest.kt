package com.leoho.buyledger.shared.bridge

import android.content.ContextWrapper
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.AndroidDriverFactory
import com.leoho.buyledger.shared.data.DriverFactory
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.flow.take
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.flow.withIndex
import kotlinx.coroutines.test.runTest
import org.koin.core.Koin
import org.koin.dsl.module

/** 共用模組在 Android 的組裝；測試沒有裝置，所以資料庫不開啟，有資料庫的行為由 `:data` 的測試在這個目標執行 */
class AndroidLedgerCompositionTest {

    /** 驗證只加上 Android 的資料庫連線與名稱排序就取得帳本查詢的來源，訂閱收到讀取結果，要求重試時再讀一次 */
    @Test
    fun ledgerQueries_android組裝_訂閱與重試都收到結果() = runTest {
        // Given
        val orders = makeAndroidKoin().get<LedgerQueries>().orders

        // When
        val results = orders.results
            .withIndex()
            .onEach { if (it.index == 0) orders.reload() }
            .take(2)
            .toList()

        // Then
        val unavailable = PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable)
        assertEquals(listOf(unavailable, unavailable), results.map { it.value.content })
    }

    /** 驗證 Android 的組裝取得可以寫入的 repository，結果只反映資料庫沒有開啟 */
    @Test
    fun removeOrder_android組裝_只因資料庫沒有開啟而失敗() = runTest {
        // Given
        val repository = makeAndroidKoin().get<OrderRepository>()

        // When
        val result = repository.removeOrder("A1")

        // Then
        assertEquals(PersistenceResult.Failure(PersistenceFailure.DatabaseUnavailable), result)
    }

    /**
     * 建立和 Android App 相同的組裝：共用模組加上 Android 的資料庫連線與名稱排序
     *
     * @return 新的獨立容器
     */
    private fun makeAndroidKoin(): Koin = makeIsolatedKoin(
        makeConfiguration(),
        platformModules = listOf(
            module {
                // 資料庫不開啟，context 用不到
                single<DriverFactory> { AndroidDriverFactory(ContextWrapper(null)) }
                single<NameCollator> { NameCollator { lhs, rhs -> lhs.compareTo(rhs) } }
            },
        ),
    )
}
