package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.records.isSameDate
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.hasNameConflict
import com.leoho.buyledger.shared.domain.removingCampaign
import com.leoho.buyledger.shared.domain.renamingCampaign

/**
 * 開團與行事曆提醒的讀寫；寫入各是一個交易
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
     * 讀取一個開團的提醒，排在先前送出的寫入之後
     *
     * @param campaignId 開團編號
     * @return 這個開團的提醒；沒有時為 `null`，有多筆時和 [fetchReminderLinks] 一樣取最後寫入的
     */
    override suspend fun fetchCurrentReminderLink(campaignId: String): PersistenceResult<CampaignReminderLink?> =
        writer.readAfterWrites {
            handle.read { database ->
                CampaignRecords(database).fetchReminderLinks().lastOrNull { it.campaignId == campaignId }
            }
        }

    /**
     * 新增或更新開團；改名時改用 [renameCampaign]，訂單才會一起更新
     *
     * @param campaign 要儲存的開團，取代相同編號的開團
     * @param base 編輯前讀到的開團，新增時為 `null`；和資料庫目前的內容不同、已經刪除，或新增時編號已存在，都不寫入
     * @return 已儲存；開團已經在別處改過，或名稱和另一個開團重複時沒有寫入
     */
    override suspend fun saveCampaign(campaign: Campaign, base: Campaign?): PersistenceResult<CampaignSaveOutcome> =
        saveIfUnchanged(campaign, base)

    /**
     * 刪除開團與它的提醒，並從訂單移除開團目前的名稱；開團已不存在時不寫入
     *
     * 另一個開團也叫這個名稱時，仍會移除訂單上的名稱；訂單上的名稱以 Unicode 正規等價比對
     *
     * @param campaignId 要刪除的開團編號
     * @return 實際移除的名稱與行事曆事件；有多筆提醒時事件取最早寫入的那一筆，開團已不存在時為 `null`
     */
    override suspend fun removeCampaign(campaignId: String): PersistenceResult<CampaignRemoval?> = write { database ->
        val records = CampaignRecords(database)
        val name = records.findName(campaignId) ?: return@write LedgerCommit.unchanged(null)
        val orders = OrderRecords(database)
        records.delete(campaignId)
        orders.rewrite(orders.idsInCampaign(name)) { it.removingCampaign(name) }

        val eventIdentifier = records.fetchEventIdentifiers(campaignId).firstOrNull()
        records.deleteReminderLinks(campaignId)
        LedgerCommit.written(CampaignRemoval(name, eventIdentifier))
    }

    /**
     * 儲存改名後的開團，並更新訂單上的開團名稱
     *
     * 開團保存傳入的名稱，訂單使用去掉頭尾空白的名稱；新名稱是空白或和 [base] 的名稱相同時不更新訂單
     *
     * @param campaign 改名後的開團
     * @param base 改名前讀到的開團，訂單上要換掉的是它的名稱；和資料庫目前的內容不同或已經刪除時不寫入
     * @return 已儲存；開團已經在別處改過，或名稱和另一個開團重複時沒有寫入
     */
    override suspend fun renameCampaign(campaign: Campaign, base: Campaign): PersistenceResult<CampaignSaveOutcome> =
        saveIfUnchanged(campaign, base) { database, written ->
            LookupItemRename(base.name, written.name).normalizedNewName?.let { newName ->
                val orders = OrderRecords(database)
                orders.rewrite(orders.idsInCampaign(base.name)) { it.renamingCampaign(base.name, newName) }
            }
        }

    /**
     * 讀取每個開團的提醒
     *
     * @return 以開團編號為鍵的提醒；同一個開團有多筆時取最後寫入的
     */
    public suspend fun fetchReminderLinks(): PersistenceResult<Map<String, CampaignReminderLink>> =
        handle.read { database -> CampaignRecords(database).fetchReminderLinks().associateBy { it.campaignId } }

    /**
     * 新增或更新開團的提醒；已有提醒時更新最早寫入的那一筆，開團已不存在時不寫入
     *
     * @param link 開團的行事曆事件與提醒時間
     * @return 已儲存，或開團已經刪除
     */
    override suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<ReminderLinkSaveOutcome> =
        write { database ->
            val records = CampaignRecords(database)
            if (records.findName(link.campaignId) == null) {
                return@write LedgerCommit.unchanged(ReminderLinkSaveOutcome.CampaignMissing)
            }

            records.save(link)
            LedgerCommit.written(ReminderLinkSaveOutcome.Saved)
        }

    /**
     * 刪除開團的全部提醒；沒有提醒時不變更資料
     *
     * @param campaignId 開團編號
     * @return 寫入的結果
     */
    override suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit> = write { database ->
        CampaignRecords(database).deleteReminderLinks(campaignId)
        LedgerCommit.written(Unit)
    }

    /**
     * 資料庫目前的開團仍是呼叫端讀到的內容，而且名稱沒有和另一個開團重複時，寫入整筆開團
     *
     * @param campaign 要寫入的開團
     * @param base 編輯前讀到的開團；`null` 表示要新增，編號不可以已經存在
     * @param complete 寫入開團後在同一個交易內完成其餘的更新，收到實際寫入的開團
     * @return 已儲存，或沒有寫入的原因
     */
    private suspend fun saveIfUnchanged(
        campaign: Campaign,
        base: Campaign?,
        complete: (LedgerDatabase, Campaign) -> Unit = { _, _ -> },
    ): PersistenceResult<CampaignSaveOutcome> = write { database ->
        val records = CampaignRecords(database)
        val stored = records.find(campaign.id)
        val isExpected = if (base == null) {
            stored == null
        } else {
            stored != null && stored.isUnchanged(since = base)
        }
        if (!isExpected) return@write LedgerCommit.unchanged(CampaignSaveOutcome.Conflict(stored))
        if (records.fetchAll().hasNameConflict(campaign.name, original = base)) {
            return@write LedgerCommit.unchanged(CampaignSaveOutcome.NameTaken)
        }

        val written = stored?.let { campaign.preservingStoredForm(it) } ?: campaign
        records.save(written)
        complete(database, written)
        LedgerCommit.written(CampaignSaveOutcome.Saved)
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

/**
 * 檢查開團是否還是呼叫端讀到的內容；名稱以 [nameKey] 比對
 *
 * @param since 呼叫端編輯前讀到的開團
 * @return 全部欄位都相同時為 `true`
 */
private fun Campaign.isUnchanged(since: Campaign): Boolean = isSameDate(openDate, since.openDate) &&
    isSameDate(closeDate, since.closeDate) &&
    isSameDate(settledDate, since.settledDate) &&
    comparableContent() == since.comparableContent()

/**
 * 使用者沒有改的日期沿用資料庫的值，原樣存回時內容才不會變
 *
 * @param stored 資料庫目前的開團
 * @return 可以取代 [stored] 的開團
 */
private fun Campaign.preservingStoredForm(stored: Campaign): Campaign = copy(
    openDate = if (isSameDate(openDate, stored.openDate)) stored.openDate else openDate,
    closeDate = if (isSameDate(closeDate, stored.closeDate)) stored.closeDate else closeDate,
    settledDate = if (isSameDate(settledDate, stored.settledDate)) stored.settledDate else settledDate,
)

/**
 * 轉成可以直接比較的內容
 *
 * @return 日期以外的內容，名稱換成比對用的寫法；日期另外比對
 */
private fun Campaign.comparableContent(): RawCampaign = toRawCampaign().copy(
    name = nameKey(name),
    openDateEpochMillis = 0,
    closeDateEpochMillis = null,
    settledDateEpochMillis = null,
)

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

    /** 名稱已經是另一個開團的名稱，沒有寫入任何資料；名稱沒有改變時不檢查，既有的同名開團仍可編輯 */
    public data object NameTaken : CampaignSaveOutcome
}

/**
 * 刪除開團時實際移除的內容
 *
 * @property name 資料庫中的開團名稱，訂單上移除的也是它；畫面上的名稱可能已經過時
 * @property eventIdentifier 要從行事曆刪除的事件識別碼；沒有提醒時為 `null`
 */
public data class CampaignRemoval(val name: String, val eventIdentifier: String?)

/** 寫入開團提醒的結果 */
public sealed interface ReminderLinkSaveOutcome {

    /** 已儲存 */
    public data object Saved : ReminderLinkSaveOutcome

    /** 開團已經刪除，沒有寫入；呼叫端要移除剛建立的行事曆事件 */
    public data object CampaignMissing : ReminderLinkSaveOutcome
}
