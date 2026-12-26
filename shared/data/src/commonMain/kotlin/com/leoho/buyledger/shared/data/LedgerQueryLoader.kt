package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder

/** 帳本查詢讀取一次的方式，一種查詢一個函式；故障注入以替身取代它 */
public interface LedgerQueryLoader {

    /**
     * 讀取全部訂單
     *
     * @return 訂單，或讀取失敗的原因
     */
    public suspend fun loadOrders(): PersistenceResult<List<LedgerOrder>>

    /**
     * 讀取全部開團
     *
     * @return 開團，或讀取失敗的原因
     */
    public suspend fun loadCampaigns(): PersistenceResult<List<Campaign>>

    /**
     * 讀取全部主檔
     *
     * @return 讀到的主檔與讀取失敗的種類；一種讀不出來不影響其他種類，所以整體一定是成功
     */
    public suspend fun loadLookups(): PersistenceResult<LookupCatalogReadResult>

    /**
     * 讀取開團與行事曆提醒的對應
     *
     * @return 以開團編號為鍵的對應，或讀取失敗的原因
     */
    public suspend fun loadReminderLinks(): PersistenceResult<Map<String, CampaignReminderLink>>
}

/**
 * 以 repository 讀取
 *
 * @param orders 訂單的讀寫
 * @param campaigns 開團的讀寫
 * @param lookups 主檔的讀寫
 * @return 每個函式各呼叫一次 repository 的讀取方式
 */
public fun makeLedgerQueryLoader(
    orders: OrderRepository,
    campaigns: CampaignRepository,
    lookups: LookupRepository,
): LedgerQueryLoader = RepositoryQueryLoader(orders, campaigns, lookups)

/**
 * 以 repository 讀取的 [LedgerQueryLoader]
 *
 * @property orders 訂單的讀寫
 * @property campaigns 開團的讀寫
 * @property lookups 主檔的讀寫
 */
private class RepositoryQueryLoader(
    private val orders: OrderRepository,
    private val campaigns: CampaignRepository,
    private val lookups: LookupRepository,
) : LedgerQueryLoader {

    /**
     * 讀取全部訂單
     *
     * @return 訂單，或讀取失敗的原因
     */
    override suspend fun loadOrders(): PersistenceResult<List<LedgerOrder>> = orders.fetchOrders()

    /**
     * 讀取全部開團
     *
     * @return 開團，或讀取失敗的原因
     */
    override suspend fun loadCampaigns(): PersistenceResult<List<Campaign>> = campaigns.fetchCampaigns()

    /**
     * 讀取全部主檔
     *
     * @return 讀到的主檔與讀取失敗的種類
     */
    override suspend fun loadLookups(): PersistenceResult<LookupCatalogReadResult> =
        PersistenceResult.Success(lookups.fetchCatalog())

    /**
     * 讀取開團與行事曆提醒的對應
     *
     * @return 以開團編號為鍵的對應，或讀取失敗的原因
     */
    override suspend fun loadReminderLinks(): PersistenceResult<Map<String, CampaignReminderLink>> =
        campaigns.fetchReminderLinks()
}
