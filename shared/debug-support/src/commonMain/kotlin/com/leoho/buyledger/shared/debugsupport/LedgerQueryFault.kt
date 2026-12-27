package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.data.LedgerQueryLoader
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult

/** 可以要求失敗的帳本查詢 */
public enum class LedgerQueryTarget {

    /** 全部訂單 */
    ORDERS,

    /** 全部開團 */
    CAMPAIGNS,

    /** 全部主檔 */
    LOOKUPS,
}

/** 決定帳本查詢的每次讀取要不要失敗；由平台實作，啟動參數的意思才只有一份 */
public interface LedgerQueryFault {

    /**
     * 每次讀取之前呼叫一次；要先延遲再失敗時，等完才返回
     *
     * @param target 要執行的讀取
     * @return 這次讀取是否失敗；`false` 時照常讀取資料庫
     */
    public suspend fun shouldFail(target: LedgerQueryTarget): Boolean
}

/**
 * 建立讀取依 [fault] 失敗的查詢方式，供 UI 測試顯示讀取失敗的畫面
 *
 * @param delegate 原本的查詢方式
 * @param fault 決定每次讀取要不要失敗
 * @return 失敗以外的讀取都交給 [delegate] 的查詢方式
 */
public fun makeFaultyLedgerQueryLoader(delegate: LedgerQueryLoader, fault: LedgerQueryFault): LedgerQueryLoader =
    FaultyLedgerQueryLoader(delegate, fault)

/**
 * 讀取依 [fault] 失敗的查詢方式，提醒連結照常讀取
 *
 * 逐一實作介面、不用 `by delegate`：介面新增查詢時編譯失敗，不會悄悄略過注入
 *
 * @property delegate 原本的查詢方式
 * @property fault 決定每次讀取要不要失敗
 */
private class FaultyLedgerQueryLoader(
    private val delegate: LedgerQueryLoader,
    private val fault: LedgerQueryFault,
) : LedgerQueryLoader {

    /**
     * 讀取全部訂單，可能注入失敗
     *
     * @return 訂單，或讀取失敗的原因
     */
    override suspend fun loadOrders(): PersistenceResult<List<LedgerOrder>> =
        if (fault.shouldFail(LedgerQueryTarget.ORDERS)) {
            PersistenceResult.Failure(makeInjectedFailure())
        } else {
            delegate.loadOrders()
        }

    /**
     * 讀取全部開團，可能注入失敗
     *
     * @return 開團，或讀取失敗的原因
     */
    override suspend fun loadCampaigns(): PersistenceResult<List<Campaign>> =
        if (fault.shouldFail(LedgerQueryTarget.CAMPAIGNS)) {
            PersistenceResult.Failure(makeInjectedFailure())
        } else {
            delegate.loadCampaigns()
        }

    /**
     * 讀取全部主檔，可能注入失敗；正式的讀取以每一種主檔各自回報失敗，注入時也一樣
     *
     * @return 讀到的主檔與讀取失敗的種類
     */
    override suspend fun loadLookups(): PersistenceResult<LookupCatalogReadResult> =
        if (fault.shouldFail(LedgerQueryTarget.LOOKUPS)) {
            val failure = makeInjectedFailure()
            PersistenceResult.Success(
                LookupCatalogReadResult(LookupCatalog(), LookupCatalogKind.entries.associateWith { failure }),
            )
        } else {
            delegate.loadLookups()
        }

    /**
     * 讀取開團與行事曆提醒的對應，不注入失敗
     *
     * @return 以開團編號為鍵的對應，或讀取失敗的原因
     */
    override suspend fun loadReminderLinks(): PersistenceResult<Map<String, CampaignReminderLink>> =
        delegate.loadReminderLinks()

    /**
     * 注入的失敗原因
     *
     * @return 訊息標明是注入的讀取失敗
     */
    private fun makeInjectedFailure(): PersistenceFailure =
        PersistenceFailure.FetchFailed(IllegalStateException("注入的讀取失敗"))
}
