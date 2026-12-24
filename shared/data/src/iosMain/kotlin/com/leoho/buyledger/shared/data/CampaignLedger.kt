package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.compareCodePoints

/**
 * 交給平台的開團與行事曆提醒讀寫，每個函式呼叫 [CampaignRepository] 的同名函式
 *
 * @param handle 共用資料庫連線的擁有者
 */
public class CampaignLedger internal constructor(handle: DatabaseHandle) {

    /** 開團與行事曆提醒的讀寫 */
    private val repository = CampaignRepository(handle)

    /**
     * 讀取全部開團
     *
     * @return 成功時是全部開團，順序和 [CampaignRepository.fetchCampaigns] 相同；失敗時帶有原因
     */
    public suspend fun fetchCampaigns(): CampaignsReadResult {
        val read = repository.fetchCampaigns()
            .mapSuccess(PersistenceFailure::FetchFailed) { campaigns -> campaigns.map { it.toRawCampaign() } }
        return when (read) {
            is PersistenceResult.Success -> CampaignsReadResult.Loaded(read.value)
            is PersistenceResult.Failure -> CampaignsReadResult.Failed(read.failure.toLedgerFailure())
        }
    }

    /**
     * 新增或更新開團；改名時改用 [renameCampaign]，訂單才會一起更新
     *
     * @param campaign 要儲存的開團
     * @return 寫入結果；[campaign] 有讀不懂的值時失敗，不寫入任何資料
     */
    public suspend fun saveCampaign(campaign: RawCampaign): LedgerWriteResult =
        campaign.toCampaign().flatMapSuccess { repository.saveCampaign(it) }.toLedgerWriteResult()

    /**
     * 刪除開團與它的提醒，並從訂單移除開團名稱 [name]
     *
     * 開團不存在，或另一個開團也叫這個名稱時，仍會移除訂單上的名稱
     *
     * @param campaignId 開團編號
     * @param name 要從訂單移除的開團名稱
     * @return 成功時帶有要從行事曆刪除的事件識別碼，有多筆提醒時是最早寫入的那一筆，沒有提醒時為 `null`；
     *     失敗時帶有原因
     */
    public suspend fun removeCampaign(campaignId: String, name: String): CampaignRemovalResult =
        when (val removed = repository.removeCampaign(campaignId, name)) {
            is PersistenceResult.Success -> CampaignRemovalResult.Removed(removed.value)
            is PersistenceResult.Failure -> CampaignRemovalResult.Failed(removed.failure.toLedgerFailure())
        }

    /**
     * 儲存改名後的開團，並更新訂單上的開團名稱
     *
     * 開團保存傳入的名稱，訂單使用去掉頭尾空白的名稱；新名稱是空白或和 [previousName] 是同一個名稱時不更新訂單
     *
     * @param campaign 改名後的開團
     * @param previousName 改名前的開團名稱
     * @return 寫入結果；[campaign] 有讀不懂的值時失敗，不寫入任何資料
     */
    public suspend fun renameCampaign(campaign: RawCampaign, previousName: String): LedgerWriteResult =
        campaign.toCampaign().flatMapSuccess { repository.renameCampaign(it, previousName) }.toLedgerWriteResult()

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

    /**
     * 新增或更新開團的提醒
     *
     * 同一個開團有多筆提醒時，更新最早寫入的那一筆
     *
     * @param link 要儲存的提醒
     * @return 寫入結果
     */
    public suspend fun saveReminderLink(link: RawReminderLink): LedgerWriteResult =
        catchingFailure(PersistenceFailure::SaveFailed) { link.toCampaignReminderLink() }
            .flatMapSuccess { repository.saveReminderLink(it) }
            .toLedgerWriteResult()

    /**
     * 刪除開團的全部提醒；沒有提醒時不變更資料
     *
     * @param campaignId 開團編號
     * @return 寫入結果
     */
    public suspend fun removeReminderLink(campaignId: String): LedgerWriteResult =
        repository.removeReminderLink(campaignId).toLedgerWriteResult()
}

/**
 * 建立 [CampaignLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param handle 共用資料庫連線的擁有者
 * @return 新的 [CampaignLedger]
 */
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
     * @property eventIdentifier 要從行事曆刪除的事件識別碼，有多筆提醒時是最早寫入的那一筆；沒有提醒時為 `null`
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
