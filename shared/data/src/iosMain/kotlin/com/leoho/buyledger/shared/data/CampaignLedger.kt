package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.compareCodePoints

/** 交給平台的開團與行事曆提醒讀寫，每個函式呼叫 [CampaignRepository] 的同名函式 */
public class CampaignLedger internal constructor(handle: DatabaseHandle) {

    private val repository = CampaignRepository(handle)

    /** 全部開團，順序和 [CampaignRepository.fetchCampaigns] 相同 */
    public suspend fun fetchCampaigns(): CampaignsReadResult {
        val read = repository.fetchCampaigns()
            .mapSuccess(PersistenceFailure::FetchFailed) { campaigns -> campaigns.map { it.toRawCampaign() } }
        return when (read) {
            is PersistenceResult.Success -> CampaignsReadResult.Loaded(read.value)
            is PersistenceResult.Failure -> CampaignsReadResult.Failed(read.failure.toLedgerFailure())
        }
    }

    /** 新增或更新開團；改名時改用 [renameCampaign]，訂單才會一起更新 */
    public suspend fun saveCampaign(campaign: RawCampaign): LedgerWriteResult =
        campaign.toCampaign().flatMapSuccess { repository.saveCampaign(it) }.toLedgerWriteResult()

    /** 刪除開團與它的提醒，並從訂單移除開團名稱 [name] */
    public suspend fun removeCampaign(campaignId: String, name: String): CampaignRemovalResult =
        when (val removed = repository.removeCampaign(campaignId, name)) {
            is PersistenceResult.Success -> CampaignRemovalResult.Removed(removed.value)
            is PersistenceResult.Failure -> CampaignRemovalResult.Failed(removed.failure.toLedgerFailure())
        }

    /** 儲存改名後的開團，並更新訂單上的開團名稱 */
    public suspend fun renameCampaign(campaign: RawCampaign, previousName: String): LedgerWriteResult =
        campaign.toCampaign().flatMapSuccess { repository.renameCampaign(it, previousName) }.toLedgerWriteResult()

    /** 每個開團目前的提醒，依開團編號的碼位排序 */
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

    /** 新增或更新開團的提醒 */
    public suspend fun saveReminderLink(link: RawReminderLink): LedgerWriteResult =
        catchingFailure(PersistenceFailure::SaveFailed) { link.toCampaignReminderLink() }
            .flatMapSuccess { repository.saveReminderLink(it) }
            .toLedgerWriteResult()

    /** 刪除開團的全部提醒；沒有提醒時不變更資料 */
    public suspend fun removeReminderLink(campaignId: String): LedgerWriteResult =
        repository.removeReminderLink(campaignId).toLedgerWriteResult()
}

/** 建立 [CampaignLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別 */
public fun makeCampaignLedger(handle: DatabaseHandle): CampaignLedger = CampaignLedger(handle)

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

/** 刪除開團的結果 */
public sealed interface CampaignRemovalResult {

    /**
     * 已刪除
     *
     * @property eventIdentifier 要從行事曆刪除的事件識別碼；沒有提醒時為 `null`
     */
    public data class Removed(val eventIdentifier: String?) : CampaignRemovalResult

    /**
     * 失敗；沒有刪除任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : CampaignRemovalResult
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
