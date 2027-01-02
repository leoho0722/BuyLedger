@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import com.leoho.buyledger.shared.parity.NaturalAsciiCollator
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Clock

/** 以真實檔案執行每個寫入函式，確認變更序號只在真的寫入時前進 */
class WriteFunctionsTest {

    /** 測試用的暫存帳本 */
    private val ledger = TemporaryLedger()

    /** 以真實檔案執行的 [DatabaseHandle] */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 三個 repository 共用的寫入器 */
    private val writer = makeTestLedgerWriter(handle)

    /** 刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    /** 驗證每個寫入函式成功時，變更序號各前進一次 */
    @Test
    fun write_每個寫入函式成功_變更序號各前進一次() = runTest {
        // Given
        handle.create(ledger.location)
        val table = WriteFunctionTable(ledger.location)
        val campaigns = makeCampaignRepository(handle, writer)
        campaigns.saveCampaign(table.linkedCampaign, base = null).valueOrFail()
        campaigns.saveReminderLink(table.removedLink).valueOrFail()
        val lookups = makeLookupRepository(handle, NaturalAsciiCollator(), writer)
        val status = LookupItemAddition(table.renamedStatus, PaymentMethodFlags(false, false))
        lookups.addItem(LookupKind.RECONCILIATION_STATUS, status).valueOrFail()

        // When / Then
        verify(table.orders, makeOrderRepository(handle, writer))
        verify(table.campaigns, campaigns)
        verify(table.lookups, lookups)
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / A write that is rejected
    /** 驗證在交易內被業務規則拒絕的寫入，變更序號不變 */
    @Test
    fun write_在交易內被拒絕_變更序號不變() = runTest {
        // Given
        handle.create(ledger.location)
        val lookups = makeLookupRepository(handle, NaturalAsciiCollator(), writer)
        listOf("Fee 1", "Fee 2").forEach { lookups.addFeeItem(makeFeeItem(it)).valueOrFail() }
        for (name in listOf("Source 1", "Source 2")) {
            val source = LookupItemAddition(name, PaymentMethodFlags(false, false))
            lookups.addItem(LookupKind.ORDER_SOURCE, source).valueOrFail()
        }
        val initialSequence = handle.changes.sequence.value

        // When
        lookups.addFeeItem(makeFeeItem("Fee 1")).valueOrFail()
        lookups.updateFeeItem(makeFeeItem("Fee 1"), makeFeeItem("Fee 2"), FeeItemCollisionPolicy.REFUSE).valueOrFail()
        lookups
            .updateOrderSource(makeSource("Source 1"), makeSource("Source 2"), OrderSourceCollisionPolicy.REFUSE)
            .valueOrFail()

        // Then
        assertEquals(initialSequence, handle.changes.sequence.value)
        handle.close()
    }

    /** 驗證寫入所根據的內容已經過期時，變更序號不變 */
    @Test
    fun write_內容已經在別處改過_變更序號不變() = runTest {
        // Given
        handle.create(ledger.location)
        val campaigns = makeCampaignRepository(handle, writer)
        val lookups = makeLookupRepository(handle, NaturalAsciiCollator(), writer)
        val flags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)
        val missing = makeCampaign("C1")
        val initialSequence = handle.changes.sequence.value

        // When
        campaigns.saveCampaign(missing, base = missing).valueOrFail()
        campaigns.renameCampaign(missing.copy(name = "Renamed"), base = missing).valueOrFail()
        campaigns.removeCampaign(missing.id).valueOrFail()
        lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename("Missing", "New")).valueOrFail()
        lookups.applyPaymentMethodEdit(PaymentMethodInfo("Missing", flags), "New", flags).valueOrFail()
        lookups.updateFeeItem(makeFeeItem("Missing"), makeFeeItem("New"), FeeItemCollisionPolicy.REFUSE).valueOrFail()
        lookups
            .updateOrderSource(makeSource("Missing"), makeSource("New"), OrderSourceCollisionPolicy.REFUSE)
            .valueOrFail()

        // Then
        assertEquals(initialSequence, handle.changes.sequence.value)
        handle.close()
    }

    // spectra-scenario: shared-ledger-database / A write that changes nothing
    /** 驗證沒有改變任何資料的寫入，變更序號不變 */
    @Test
    fun write_沒有改變任何資料_變更序號不變() = runTest {
        // Given
        handle.create(ledger.location)
        val lookups = makeLookupRepository(handle, NaturalAsciiCollator(), writer)
        val flags = PaymentMethodFlags(isCardless = false, isBankTransfer = false)
        val category = LookupItemAddition("Category", flags)
        val card = LookupItemAddition("Card", flags)
        lookups.addItem(LookupKind.CATEGORY, category).valueOrFail()
        lookups.addAcceptedPaymentMethod("Source", card).valueOrFail()
        val initialSequence = handle.changes.sequence.value

        // When
        lookups.addItem(LookupKind.CATEGORY, LookupItemAddition(" ", flags)).valueOrFail()
        lookups.addItem(LookupKind.CATEGORY, category).valueOrFail()
        lookups.addAcceptedPaymentMethod("Source", card).valueOrFail()
        lookups.removeItem(LookupKind.PAYMENT_METHOD, "Missing").valueOrFail()
        lookups.removeFeeItem("Missing").valueOrFail()
        makeOrderRepository(handle, writer).removeOrder("Missing").valueOrFail()
        makeCampaignRepository(handle, writer).removeReminderLink("Missing").valueOrFail()

        // Then
        assertEquals(initialSequence, handle.changes.sequence.value)
        handle.close()
    }

    /** 驗證開始交易之前就被拒絕的寫入，變更序號不變 */
    @Test
    fun write_開始交易之前就被拒絕_變更序號不變() = runTest {
        // Given
        handle.create(ledger.location)
        val lookups = makeLookupRepository(handle, NaturalAsciiCollator(), writer)
        val card = PaymentMethodInfo("Card", PaymentMethodFlags(false, false))
        val initialSequence = handle.changes.sequence.value

        // When
        lookups.renameItem(LookupManagedKind.CATEGORY, LookupItemRename("Same", " Same ")).valueOrFail()
        lookups.applyPaymentMethodEdit(card, " ", PaymentMethodFlags(false, false)).valueOrFail()
        lookups.addFeeItem(makeFeeItem(" ")).valueOrFail()
        lookups.updateOrderSource(makeSource("Source"), makeSource(" "), OrderSourceCollisionPolicy.MERGE).valueOrFail()

        // Then
        assertEquals(initialSequence, handle.changes.sequence.value)
        handle.close()
    }

    /**
     * 依序執行 [functions]，每一個都要讓變更序號前進一次
     *
     * @param R 函式所屬的 repository
     * @param functions 要執行的寫入函式
     * @param repository 執行寫入的 repository
     */
    private suspend fun <R> verify(functions: List<WriteFunction<R>>, repository: R) {
        for (function in functions) {
            val initialSequence = handle.changes.sequence.value
            function.call(repository).valueOrFail()
            assertEquals(initialSequence + 1, handle.changes.sequence.value, function.name)
        }
    }

    /**
     * 建立沒有費用與付款方式的訂單來源
     *
     * @param name 訂單來源名稱
     * @return 只有名稱的 [OrderSourceInfo]
     */
    private fun makeSource(name: String) =
        OrderSourceInfo(name, fees = emptyList(), acceptedPaymentMethods = emptyList())
}
