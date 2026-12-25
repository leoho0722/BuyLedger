package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.data.LedgerQueryLoader
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceResult
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlinx.coroutines.test.runTest

/** 讀取失敗的替身的測試 */
class LedgerQueryFaultTest {

    /** 每種讀取都成功而且沒有資料的查詢方式 */
    private val emptyLoader = object : LedgerQueryLoader {

        override suspend fun loadOrders(): PersistenceResult<List<LedgerOrder>> =
            PersistenceResult.Success(emptyList())

        override suspend fun loadCampaigns(): PersistenceResult<List<Campaign>> =
            PersistenceResult.Success(emptyList())

        override suspend fun loadLookups(): PersistenceResult<LookupCatalogReadResult> =
            PersistenceResult.Success(LookupCatalogReadResult(LookupCatalog(), emptyMap()))

        override suspend fun loadReminderLinks(): PersistenceResult<Map<String, CampaignReminderLink>> =
            PersistenceResult.Success(emptyMap())
    }

    /** 驗證每一種讀取都要求失敗時，訂單與開團回報失敗，主檔的每一種各自回報失敗，提醒連結照常讀取 */
    @Test
    fun makeFaultyLedgerQueryLoader_全部失敗_提醒連結照常讀取() = runTest {
        // Given
        val loader = makeFaultyLedgerQueryLoader(emptyLoader, faultFor(LedgerQueryTarget.entries.toSet()))

        // When / Then
        assertIs<PersistenceResult.Failure>(loader.loadOrders())
        assertIs<PersistenceResult.Failure>(loader.loadCampaigns())
        val lookups = assertIs<PersistenceResult.Success<LookupCatalogReadResult>>(loader.loadLookups()).value
        assertEquals(LookupCatalogKind.entries.toSet(), lookups.failures.keys)
        assertIs<PersistenceResult.Success<*>>(loader.loadReminderLinks())
    }

    /** 驗證只要求開團失敗時，其他讀取都交給原本的查詢方式 */
    @Test
    fun makeFaultyLedgerQueryLoader_只有開團失敗_其他讀取照常() = runTest {
        // Given
        val loader = makeFaultyLedgerQueryLoader(emptyLoader, faultFor(setOf(LedgerQueryTarget.CAMPAIGNS)))

        // When / Then
        assertIs<PersistenceResult.Failure>(loader.loadCampaigns())
        assertEquals(emptyLoader.loadOrders(), loader.loadOrders())
        assertEquals(emptyLoader.loadLookups(), loader.loadLookups())
    }

    /**
     * 建立讓指定的讀取每次都失敗的設定
     *
     * @param targets 要失敗的讀取
     * @return 其他讀取都不失敗的設定
     */
    private fun faultFor(targets: Set<LedgerQueryTarget>) = object : LedgerQueryFault {

        override suspend fun shouldFail(target: LedgerQueryTarget): Boolean = target in targets
    }
}
