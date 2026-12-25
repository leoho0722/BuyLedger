package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQueryResult
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.CampaignSummary
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.statistics.collectLedgerReads

/**
 * 開團，以及算出筆數與金額使用的訂單
 *
 * 訂單以名稱記錄所屬的開團，所以和同一個帳本變更序號讀到的開團一起保留。沿用上一次的訂單時，
 * 開團可能已經改名，要以當時的名稱比對
 *
 * 狀態每次改變都逐欄比對，所以只比較清單是不是同一個實例；文字只寫筆數，不帶客戶資料
 *
 * @property campaigns 最近一次讀到的全部開團，依開團清單的順序
 * @property orders 最近一次採用的全部訂單；從來沒有讀取成功時為 `null`，開團照常顯示，不顯示筆數與金額
 * @property orderCampaigns 和 [orders] 同一個變更序號讀到的開團
 * @property isOrderReadFailed 最近一次是否沒有取得可用的訂單，包括開團讀取失敗而不採用新的訂單；
 * 要說明原因，重試或畫面再次出現時重新讀取
 */
internal class CampaignLedger private constructor(
    val campaigns: List<Campaign>,
    val orders: List<LedgerOrder>?,
    private val orderCampaigns: List<Campaign>,
    val isOrderReadFailed: Boolean,
) {

    /**
     * 同一個變更序號讀到的開團與訂單
     *
     * @param campaigns 讀到的全部開團
     * @param orders 讀到的全部訂單；讀取失敗而且沒有上一次的內容時為 `null`
     */
    constructor(campaigns: List<Campaign>, orders: List<LedgerOrder>?) : this(
        campaigns = campaigns,
        orders = orders,
        orderCampaigns = campaigns,
        isOrderReadFailed = orders == null,
    )

    /**
     * 這次沒有取得可用的訂單
     *
     * @param campaigns 要顯示的全部開團
     * @return 沿用上一次的訂單，並標示訂單讀取失敗
     */
    fun withFailedOrders(campaigns: List<Campaign>): CampaignLedger =
        CampaignLedger(campaigns, orders, orderCampaigns, isOrderReadFailed = true)

    /**
     * 彙總 [campaigns] 的訂單，只掃描一次全部訂單
     *
     * @param campaigns 要彙總的開團
     * @param collator 客戶名稱的排序規則
     * @return 以開團識別碼對應的彙總；沒有讀到過訂單，或讀到訂單之後才建立的開團不在其中
     */
    fun summaries(campaigns: List<Campaign>, collator: NameCollator): Map<String, CampaignSummary> {
        val orders = orders ?: return emptyMap()
        val ids = campaigns.mapTo(HashSet()) { it.id }
        val known = orderCampaigns.filter { it.id in ids }
        val byName = CampaignSummary.batch(known.map { it.name }, orders, collator)
        return known.associate { it.id to byName.getValue(it.name) }
    }

    /**
     * 彙總一個開團的訂單
     *
     * @param campaignId 開團的識別碼
     * @param collator 客戶名稱的排序規則
     * @return 開團的彙總；沒有讀到過訂單，或開團在讀到訂單之後才建立時為 `null`
     */
    fun summary(campaignId: String, collator: NameCollator): CampaignSummary? {
        val orders = orders ?: return null
        val known = orderCampaigns.firstOrNull { it.id == campaignId } ?: return null
        return CampaignSummary.of(known.name, orders, collator)
    }

    /**
     * 清單都是同一個實例，而且訂單的讀取結果相同時相等
     *
     * @param other 比較的對象
     * @return 相等時為 `true`
     */
    override fun equals(other: Any?): Boolean = other is CampaignLedger &&
        campaigns === other.campaigns &&
        orders === other.orders &&
        orderCampaigns === other.orderCampaigns &&
        isOrderReadFailed == other.isOrderReadFailed

    /**
     * 由清單的筆數與訂單的讀取結果算出，不走訪清單
     *
     * @return 雜湊值
     */
    override fun hashCode(): Int = 31 * (31 * campaigns.size + (orders?.size ?: -1)) + isOrderReadFailed.hashCode()

    /**
     * 只寫出筆數與訂單的讀取結果
     *
     * @return 不含開團與訂單內容的文字
     */
    override fun toString(): String =
        "CampaignLedger(campaigns=${campaigns.size}, orders=${orders?.size}, isOrderReadFailed=$isOrderReadFailed)"
}

/**
 * 訂閱開團與訂單的查詢直到 Store 關閉，兩者讀到同一個變更序號時回報成一個意圖
 *
 * 只有訂單讀取失敗時仍回報讀到的開團，並沿用上一次的訂單。開團讀取失敗時整份沿用上一次的內容，
 * 不和新的訂單組合，因為訂單可能已經換成開團的新名稱。兩種情況都標示訂單讀取失敗
 *
 * @param I 意圖的型別
 * @param key 訂閱的鍵
 * @param orders 全部訂單的查詢
 * @param campaigns 全部開團的查詢
 * @param loadFailed 開團從來沒有讀取成功時要處理的意圖
 * @param received 由讀到的內容建立意圖
 * @return 訂閱的副作用
 */
internal fun <I : Any> observeCampaignLedger(
    key: EffectKey,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    loadFailed: I,
    received: (ledger: CampaignLedger) -> I,
): Effect<I> = Effect.Run<I>(key = key, cancelInFlight = false, failureIntent = loadFailed) {
    var last: CampaignLedger? = null
    var reportedFailure: LedgerQueryResult<List<Campaign>>? = null
    collectLedgerReads(orders, campaigns) { orderRead, campaignRead ->
        val readCampaigns = (campaignRead.result.content as? PersistenceResult.Success)?.value
        if (readCampaigns != null) {
            val readOrders = (orderRead.content as? PersistenceResult.Success)?.value
            val ledger = last?.takeIf { readOrders == null }?.withFailedOrders(readCampaigns)
                ?: CampaignLedger(readCampaigns, readOrders)
            last = ledger
            emit(received(ledger))
        } else if (campaignRead.result !== reportedFailure) {
            // 重試時訂單可能先到，舊的開團失敗不可以再回報一次
            reportedFailure = campaignRead.result
            val kept = last?.let { it.withFailedOrders(it.campaigns) }
            last = kept
            emit(if (kept == null) loadFailed else received(kept))
        }
    }
}
