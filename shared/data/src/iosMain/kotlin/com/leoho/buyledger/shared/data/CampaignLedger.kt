package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.compareCodePoints

/**
 * 交給平台的開團與行事曆提醒讀取，每個函式呼叫 [CampaignRepository] 的同名函式
 *
 * @property repository 實際讀取開團的 repository
 */
public class CampaignLedger internal constructor(private val repository: CampaignRepository) {

    /**
     * 讀取全部開團
     *
     * @return 成功時是全部開團，順序和 [CampaignRepository.fetchCampaigns] 相同；失敗時帶有原因
     */
    public suspend fun fetchCampaigns(): CampaignsReadResult {
        val read = repository
            .fetchCampaigns()
            .mapSuccess(PersistenceFailure::FetchFailed) { campaigns -> campaigns.map { it.toRawCampaign() } }
        return when (read) {
            is PersistenceResult.Success -> CampaignsReadResult.Loaded(read.value)
            is PersistenceResult.Failure -> CampaignsReadResult.Failed(read.failure.toLedgerFailure())
        }
    }

    /**
     * 讀取每個開團目前的提醒
     *
     * @return 成功時每個開團一筆，依開團編號的 code point 排序，同一個開團有多筆時取最後寫入的；
     *     失敗時帶有原因
     */
    public suspend fun fetchReminderLinks(): ReminderLinksReadResult {
        val read = repository.fetchReminderLinks().mapSuccess(PersistenceFailure::FetchFailed) { links ->
            links.values
                .sortedWith { a, b -> compareCodePoints(a.campaignId, b.campaignId) }
                .map { it.toRawReminderLink() }
        }
        return when (read) {
            is PersistenceResult.Success -> ReminderLinksReadResult.Loaded(read.value)
            is PersistenceResult.Failure -> ReminderLinksReadResult.Failed(read.failure.toLedgerFailure())
        }
    }
}

/**
 * 建立 [CampaignLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param repository 實際讀取開團的 repository
 * @return 新的 [CampaignLedger]
 */
public fun makeCampaignLedger(repository: CampaignRepository): CampaignLedger = CampaignLedger(repository)

/** 讀取全部開團的結果 */
public sealed interface CampaignsReadResult {

    /**
     * 讀取成功
     *
     * @property campaigns 全部開團
     */
    public data class Loaded(val campaigns: List<RawCampaign>) : CampaignsReadResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : CampaignsReadResult
}

/** 讀取行事曆提醒的結果 */
public sealed interface ReminderLinksReadResult {

    /**
     * 讀取成功
     *
     * @property links 每個開團一筆提醒，依開團編號排序
     */
    public data class Loaded(val links: List<RawReminderLink>) : ReminderLinksReadResult

    /**
     * 讀取失敗
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : ReminderLinksReadResult
}
