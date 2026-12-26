package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.records.CampaignBaseComparison
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.removingCampaign
import com.leoho.buyledger.shared.domain.renamingCampaign
import kotlin.time.Duration

/**
 * 開團與行事曆提醒的讀寫；每個函式對應 iOS `CampaignService` 的同名操作，寫入各是一個交易
 *
 * 整筆寫入開團時帶呼叫端讀到的內容，和資料庫目前的內容不同就不寫入，不蓋掉別處的修改
 *
 * @property handle 共用資料庫連線的擁有者
 * @property writer 帳本寫入的唯一入口
 */
public class CampaignRepository @LedgerAssemblyApi constructor(
    private val handle: DatabaseHandle,
    private val writer: LedgerWriter,
) : CampaignEdits {

    /**
     * 讀取全部開團
     *
     * @return 全部開團，依開團日期由新到舊，日期相同時依編號
     */
    public suspend fun fetchCampaigns(): PersistenceResult<List<Campaign>> =
        handle.read { CampaignRecords(it).fetchAll() }

    /**
     * 讀取全部開團，排在先前送出的寫入之後
     *
     * @return 全部開團，順序和 [fetchCampaigns] 相同
     */
    override suspend fun fetchCurrentCampaigns(): PersistenceResult<List<Campaign>> =
        writer.readAfterWrites { fetchCampaigns() }

    /**
     * 新增或更新開團；改名時改用 [renameCampaign]，訂單才會一起更新
     *
     * @param campaign 要儲存的開團，取代相同編號的開團
     * @param base 編輯前讀到的開團，新增時為 `null`；和資料庫目前的內容不同、已經刪除，或新增時編號已存在，都不寫入
     * @return 已儲存，或開團已經在別處改過
     */
    override suspend fun saveCampaign(campaign: Campaign, base: Campaign?): PersistenceResult<CampaignSaveOutcome> =
        saveCampaign(campaign, base, dateTolerance = Duration.ZERO)

    /**
     * 新增或更新開團，規則和公開的同名函式相同
     *
     * @param campaign 要儲存的開團
     * @param base 編輯前讀到的開團，新增時為 `null`
     * @param dateTolerance 日期相差在這個範圍內視為沒有改過
     * @return 已儲存，或開團已經在別處改過
     */
    internal suspend fun saveCampaign(
        campaign: Campaign,
        base: Campaign?,
        dateTolerance: Duration,
    ): PersistenceResult<CampaignSaveOutcome> =
        saveUnchanged(campaign, base, dateTolerance) { _, written ->
            CampaignWriteBackOperation.Save(written.toRawCampaign())
        }

    /**
     * 刪除開團與它的提醒，並從訂單移除開團目前的名稱；開團已不存在時不寫入
     *
     * 另一個開團也叫這個名稱時，仍會移除訂單上的名稱；訂單上的名稱以 Unicode 正規等價比對
     *
     * @param campaignId 要刪除的開團編號
     * @return 要從行事曆刪除的事件識別碼，有多筆提醒時取最早寫入的那一筆；沒有提醒或開團已不存在時為 `null`
     */
    override suspend fun removeCampaign(campaignId: String): PersistenceResult<String?> =
        write { database ->
            val records = CampaignRecords(database)
            val name = records.findName(campaignId) ?: return@write LedgerCommit.unchanged(null)
            val orders = OrderRecords(database)
            records.delete(campaignId)
            orders.rewrite(orders.idsInCampaign(name)) { it.removingCampaign(name) }

            val eventIdentifier = records.fetchEventIdentifiers(campaignId).firstOrNull()
            records.deleteReminderLinks(campaignId)
            LedgerCommit.written(
                eventIdentifier,
                CampaignWriteBackOperation.Remove(campaignId, name, eventIdentifier),
            )
        }

    /**
     * 儲存改名後的開團，並更新訂單上的開團名稱
     *
     * 開團保存傳入的名稱，訂單使用去掉頭尾空白的名稱；新名稱是空白或和 [base] 的名稱相同時不更新訂單
     *
     * @param campaign 改名後的開團
     * @param base 改名前讀到的開團，訂單上要換掉的是它的名稱；和資料庫目前的內容不同或已經刪除時不寫入
     * @return 已儲存，或開團已經在別處改過
     */
    override suspend fun renameCampaign(campaign: Campaign, base: Campaign): PersistenceResult<CampaignSaveOutcome> =
        renameCampaign(campaign, base, dateTolerance = Duration.ZERO)

    /**
     * 儲存改名後的開團，規則和公開的同名函式相同
     *
     * @param campaign 改名後的開團
     * @param base 改名前讀到的開團
     * @param dateTolerance 日期相差在這個範圍內視為沒有改過
     * @return 已儲存，或開團已經在別處改過
     */
    internal suspend fun renameCampaign(
        campaign: Campaign,
        base: Campaign,
        dateTolerance: Duration,
    ): PersistenceResult<CampaignSaveOutcome> =
        saveUnchanged(campaign, base, dateTolerance) { database, written ->
            LookupItemRename(base.name, written.name).normalizedNewName?.let { newName ->
                val orders = OrderRecords(database)
                orders.rewrite(orders.idsInCampaign(base.name)) { it.renamingCampaign(base.name, newName) }
            }
            CampaignWriteBackOperation.Rename(written.toRawCampaign(), base.name)
        }

    /**
     * 讀取每個開團的提醒
     *
     * @return 以開團編號為鍵的提醒；同一個開團有多筆時取最後寫入的
     */
    public suspend fun fetchReminderLinks(): PersistenceResult<Map<String, CampaignReminderLink>> =
        handle.read { database -> CampaignRecords(database).fetchReminderLinks().associateBy { it.campaignId } }

    /**
     * 新增或更新開團的提醒；已有提醒時更新最早寫入的那一筆
     *
     * @param link 開團的行事曆事件與提醒時間
     * @return 寫入的結果
     */
    override suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<Unit> =
        write { database ->
            CampaignRecords(database).save(link)
            LedgerCommit.written(Unit, CampaignWriteBackOperation.SaveReminderLink(link.toRawReminderLink()))
        }

    /**
     * 刪除開團的全部提醒；沒有提醒時不變更資料
     *
     * @param campaignId 開團編號
     * @return 寫入的結果
     */
    override suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit> =
        write { database ->
            CampaignRecords(database).deleteReminderLinks(campaignId)
            LedgerCommit.written(Unit, CampaignWriteBackOperation.RemoveReminderLink(campaignId))
        }

    /**
     * 資料庫目前的開團仍是呼叫端讀到的內容時，寫入整筆開團
     *
     * @param campaign 要寫入的開團
     * @param base 編輯前讀到的開團；`null` 表示要新增，編號不可以已經存在
     * @param dateTolerance 日期相差在這個範圍內視為沒有改過
     * @param complete 寫入開團後在同一個交易內完成其餘的更新，收到實際寫入的開團，回傳寫回操作
     * @return 已儲存，或開團已經在別處改過
     */
    private suspend fun saveUnchanged(
        campaign: Campaign,
        base: Campaign?,
        dateTolerance: Duration,
        complete: (LedgerDatabase, Campaign) -> CampaignWriteBackOperation,
    ): PersistenceResult<CampaignSaveOutcome> = write { database ->
        val records = CampaignRecords(database)
        val comparison = CampaignBaseComparison(dateTolerance)
        val stored = records.find(campaign.id)
        val isExpected = if (base == null) {
            stored == null
        } else {
            stored != null && comparison.isUnchanged(stored, base)
        }
        if (!isExpected) return@write LedgerCommit.unchanged(CampaignSaveOutcome.Conflict(stored))

        val written = stored?.let { comparison.preservingStoredForm(campaign, it) } ?: campaign
        records.save(written)
        LedgerCommit.written(CampaignSaveOutcome.Saved, complete(database, written))
    }

    /**
     * 在一個交易內執行 [block]，並經過寫入器提交
     *
     * @param T 回傳值的型別
     * @param block 在交易內執行的寫入
     * @return [block] 的回傳值，或失敗原因
     */
    private suspend fun <T> write(block: (LedgerDatabase) -> LedgerCommit<T>): PersistenceResult<T> =
        writer.write { handle.commit(block) }
}

/** 整筆寫入開團的結果 */
public sealed interface CampaignSaveOutcome {

    /** 已儲存 */
    public data object Saved : CampaignSaveOutcome

    /**
     * 開團已經在別處改過，沒有寫入任何資料
     *
     * @property current 資料庫目前的開團；已經刪除時為 `null`
     */
    public data class Conflict(val current: Campaign?) : CampaignSaveOutcome
}
