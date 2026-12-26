package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import kotlin.time.Duration.Companion.milliseconds

/**
 * 交給平台的開團與行事曆提醒讀寫，每個函式呼叫 [CampaignRepository] 的同名函式
 *
 * 交進來的值讀不懂時回傳失敗，不寫入任何資料；和呼叫端讀到的內容比對日期時，相差 1 毫秒以內視為相同
 *
 * @property repository 實際讀寫開團的 repository
 */
public class CampaignLedger internal constructor(private val repository: CampaignRepository) {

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
     * @param base 編輯前讀到的開團，新增時為 `null`
     * @return 寫入結果；和資料庫目前的內容不同、已經刪除，或新增時編號已存在時是 [CampaignSaveResult.Conflict]
     */
    public suspend fun saveCampaign(campaign: RawCampaign, base: RawCampaign?): CampaignSaveResult =
        campaign.toCampaign().flatMapSuccess { edited ->
            base.toBaseCampaign().flatMapSuccess { repository.saveCampaign(edited, it, DATE_TOLERANCE) }
        }.toCampaignSaveResult()

    /**
     * 刪除開團與它的提醒，並從訂單移除開團目前的名稱；開團已不存在時不寫入
     *
     * @param campaignId 開團編號
     * @return 成功時帶有要從行事曆刪除的事件識別碼，有多筆提醒時是最早寫入的那一筆，沒有提醒或開團已不存在時為
     *     `null`；失敗時帶有原因
     */
    public suspend fun removeCampaign(campaignId: String): CampaignRemovalResult =
        when (val removed = repository.removeCampaign(campaignId)) {
            is PersistenceResult.Success -> CampaignRemovalResult.Removed(removed.value)
            is PersistenceResult.Failure -> CampaignRemovalResult.Failed(removed.failure.toLedgerFailure())
        }

    /**
     * 儲存改名後的開團，並更新訂單上的開團名稱
     *
     * 開團保存傳入的名稱，訂單使用去掉頭尾空白的名稱；新名稱是空白或和 [base] 的名稱是同一個名稱時不更新訂單
     *
     * @param campaign 改名後的開團
     * @param base 改名前讀到的開團
     * @return 寫入結果；和資料庫目前的內容不同或已經刪除時是 [CampaignSaveResult.Conflict]
     */
    public suspend fun renameCampaign(campaign: RawCampaign, base: RawCampaign): CampaignSaveResult =
        campaign.toCampaign().flatMapSuccess { edited ->
            base.toCampaign().flatMapSuccess { repository.renameCampaign(edited, it, DATE_TOLERANCE) }
        }.toCampaignSaveResult()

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

    /** 換算日期用的固定值 */
    private companion object {

        /** iOS 的日期是浮點數，換算成毫秒時可能相差 1 毫秒 */
        val DATE_TOLERANCE = 1.milliseconds
    }
}

/**
 * 建立 [CampaignLedger]；不寫成公開的建構式，Swift 才不會看到資料庫的型別
 *
 * @param repository 實際讀寫開團的 repository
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

/** 整筆寫入開團的結果 */
public sealed interface CampaignSaveResult {

    /** 已儲存 */
    public data object Saved : CampaignSaveResult

    /**
     * 開團已經在別處改過，沒有寫入任何資料
     *
     * @property current 目前保存的開團；已經刪除時為 `null`
     */
    public data class Conflict(val current: RawCampaign?) : CampaignSaveResult

    /**
     * 失敗；沒有寫入任何資料
     *
     * @property failure 失敗的原因
     */
    public data class Failed(val failure: LedgerFailure) : CampaignSaveResult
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

/**
 * 把呼叫端讀到的開團轉成領域型別
 *
 * @return 開團；新增時沒有基底，是 `null`。有讀不懂的值時是失敗
 */
private fun RawCampaign?.toBaseCampaign(): PersistenceResult<Campaign?> =
    this?.toCampaign() ?: PersistenceResult.Success(null)

/**
 * 把寫入開團的結果轉成交給平台的結果
 *
 * @return 已儲存、衝突或失敗
 */
private fun PersistenceResult<CampaignSaveOutcome>.toCampaignSaveResult(): CampaignSaveResult = when (this) {
    is PersistenceResult.Success -> when (val outcome = value) {
        CampaignSaveOutcome.Saved -> CampaignSaveResult.Saved
        is CampaignSaveOutcome.Conflict -> CampaignSaveResult.Conflict(outcome.current?.toRawCampaign())
    }
    is PersistenceResult.Failure -> CampaignSaveResult.Failed(failure.toLedgerFailure())
}
