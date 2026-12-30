package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.schema.CampaignReminder
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlin.time.Instant
import com.leoho.buyledger.shared.data.schema.Campaign as CampaignRow

/** 讀取全部開團的順序：開團日期由新到舊，日期相同時依編號 */
private val campaignReadOrder: Comparator<Campaign> =
    compareByDescending<Campaign> { it.openDate }.thenBy(::compareCodePoints) { it.id }

/**
 * 開團與行事曆提醒在資料庫的讀寫；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用
 *
 * @param database 已開啟的資料庫
 */
internal class CampaignRecords(database: LedgerDatabase) {

    /** 開團與提醒的查詢 */
    private val queries = database.campaignQueries

    /**
     * 讀取全部開團
     *
     * @return 依開團日期由新到舊，日期相同時依編號
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有開團的狀態無法辨識時
     */
    fun fetchAll(): List<Campaign> = queries
        .selectCampaigns()
        .executeAsList()
        .map(::makeCampaign)
        .sortedWith(campaignReadOrder)

    /**
     * 讀取一個開團
     *
     * @param campaignId 開團編號
     * @return 這個開團；不存在時為 `null`
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 開團的狀態無法辨識時
     */
    fun find(campaignId: String): Campaign? =
        queries.selectCampaign(campaignId).executeAsOneOrNull()?.let(::makeCampaign)

    /**
     * 只讀開團的名稱；其他欄位讀不懂時也讀得到
     *
     * @param campaignId 開團編號
     * @return 開團的名稱；開團不存在時為 `null`
     */
    fun findName(campaignId: String): String? = queries.selectCampaignName(campaignId).executeAsOneOrNull()

    /**
     * 寫入新的開團
     *
     * @param campaign 要寫入的開團，編號不可以和既有的重複
     */
    fun insert(campaign: Campaign) {
        queries.insertCampaign(makeRow(campaign))
    }

    /**
     * 新增開團，或更新相同編號的開團
     *
     * @param campaign 要保存的開團
     */
    fun save(campaign: Campaign) {
        queries.upsertCampaign(makeRow(campaign))
    }

    /**
     * 刪除開團；它的提醒由 [deleteReminderLinks] 刪除
     *
     * @param campaignId 開團編號
     */
    fun delete(campaignId: String) {
        queries.deleteCampaign(campaignId)
    }

    /**
     * 讀取全部提醒
     *
     * @return 依寫入的順序，同一個開團可能有多筆
     */
    fun fetchReminderLinks(): List<CampaignReminderLink> = queries.selectReminders().executeAsList().map { row ->
        CampaignReminderLink(
            campaignId = row.campaignId,
            eventIdentifier = row.eventIdentifier,
            reminderTimestamp = Instant.fromEpochMilliseconds(row.reminderTimestamp),
        )
    }

    /**
     * 寫入一筆提醒
     *
     * @param link 要寫入的提醒
     */
    fun insert(link: CampaignReminderLink) {
        queries.insertReminder(
            CampaignReminder(link.campaignId, link.eventIdentifier, link.reminderTimestamp.toEpochMilliseconds()),
        )
    }

    /**
     * 新增開團的提醒，已有提醒時更新最早寫入的那一筆
     *
     * @param link 要保存的提醒
     */
    fun save(link: CampaignReminderLink) {
        if (fetchEventIdentifiers(link.campaignId).isEmpty()) {
            insert(link)
        } else {
            queries.updateFirstReminder(
                eventIdentifier = link.eventIdentifier,
                reminderTimestamp = link.reminderTimestamp.toEpochMilliseconds(),
                campaignId = link.campaignId,
            )
        }
    }

    /**
     * 開團的行事曆事件識別碼
     *
     * @param campaignId 開團編號
     * @return 依寫入的順序；沒有提醒時是空清單
     */
    fun fetchEventIdentifiers(campaignId: String): List<String> =
        queries.selectEventIdentifiers(campaignId).executeAsList()

    /**
     * 刪除開團的全部提醒
     *
     * @param campaignId 開團編號
     */
    fun deleteReminderLinks(campaignId: String) {
        queries.deleteReminders(campaignId)
    }

    /**
     * 把開團轉成資料列，時間存成 epoch 毫秒
     *
     * @param campaign 要寫入的開團
     * @return 對應的資料列
     */
    private fun makeRow(campaign: Campaign) = CampaignRow(
        id = campaign.id,
        name = campaign.name,
        openDate = campaign.openDate.toEpochMilliseconds(),
        closeDate = campaign.closeDate?.toEpochMilliseconds(),
        status = campaign.status.storedValue,
        settledDate = campaign.settledDate?.toEpochMilliseconds(),
        notes = campaign.notes,
    )

    /**
     * 把資料列轉回開團
     *
     * @param row 讀出的資料列
     * @return 對應的開團
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 狀態是無法辨識的值時
     */
    private fun makeCampaign(row: CampaignRow) = Campaign(
        id = row.id,
        name = row.name,
        openDate = Instant.fromEpochMilliseconds(row.openDate),
        closeDate = row.closeDate?.let(Instant::fromEpochMilliseconds),
        status = RecordValues("Campaign", row.id).storedValue("status", row.status),
        settledDate = row.settledDate?.let(Instant::fromEpochMilliseconds),
        notes = row.notes,
    )
}
