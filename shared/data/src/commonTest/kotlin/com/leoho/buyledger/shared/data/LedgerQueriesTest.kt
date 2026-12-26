package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest

/** 每一種帳本查詢接到對應讀取的單元測試；重新讀取與訂閱的規則由 `LedgerQueryTest` 驗證 */
class LedgerQueriesTest {

    /** 驗證四種查詢各自讀到自己的內容 */
    @Test
    fun makeLedgerQueries_各有一筆資料_各自讀到自己的內容() = runTest {
        // Given
        val handle = makeMemoryLedger().handle
        val orders = makeOrderRepository(handle)
        val campaigns = makeCampaignRepository(handle)
        val lookups = makeLookupRepository(handle, NameCollator { lhs, rhs -> lhs.compareTo(rhs) })
        val noFlags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)
        val link = CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(1_700_000_000_000))
        orders.createOrder(OrderInput(makeOrder("A1"), photos = emptyList())).valueOrFail()
        campaigns.saveCampaign(makeCampaign("C1", name = "四月團"), base = null).valueOrFail()
        campaigns.saveReminderLink(link).valueOrFail()
        lookups.addItem(LookupKind.CATEGORY, LookupItemAddition("服飾", noFlags)).valueOrFail()

        // When
        val queries = makeLedgerQueries(
            changes = handle.changes,
            scope = backgroundScope,
            loader = makeLedgerQueryLoader(orders, campaigns, lookups),
        )

        // Then
        assertEquals(listOf("A1"), queries.orders.firstContent().map { it.id })
        assertEquals(listOf("四月團"), queries.campaigns.firstContent().map { it.name })
        assertEquals(listOf("服飾"), queries.lookups.firstContent().catalog.categories)
        assertEquals(mapOf("C1" to link), queries.reminderLinks.firstContent())
    }

    /**
     * 訂閱一次並取得第一個結果的內容
     *
     * @param T 查詢讀到的內容型別
     * @return 讀到的內容；讀取失敗時測試失敗
     */
    private suspend fun <T : Any> LedgerQuerySource<T>.firstContent(): T = results.first().content.valueOrFail()
}
