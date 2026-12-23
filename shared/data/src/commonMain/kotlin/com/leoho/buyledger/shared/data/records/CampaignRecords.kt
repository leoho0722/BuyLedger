package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.schema.CampaignReminder
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlin.time.Instant
import com.leoho.buyledger.shared.data.schema.Campaign as CampaignRow

/** 開團與行事曆提醒在資料庫的讀寫；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用 */
internal class CampaignRecords(database: LedgerDatabase) {

    private val queries = database.campaignQueries

    /** 全部開團，依開團日期由新到舊，日期相同時依編號 */
    fun fetchAll(): List<Campaign> = queries.selectCampaigns().executeAsList().map(::makeCampaign)

    /** 寫入新的開團 */
    fun insert(campaign: Campaign) {
        queries.insertCampaign(makeRow(campaign))
    }

    /** 新增開團，或更新相同編號的開團 */
    fun save(campaign: Campaign) {
        queries.upsertCampaign(makeRow(campaign))
    }

    /** 刪除開團；它的提醒由 [deleteReminderLinks] 刪除 */
    fun delete(campaignId: String) {
        queries.deleteCampaign(campaignId)
    }

    /** 全部提醒，依寫入的順序 */
    fun fetchReminderLinks(): List<CampaignReminderLink> = queries.selectReminders().executeAsList().map { row ->
        CampaignReminderLink(
            campaignId = row.campaignId,
            eventIdentifier = row.eventIdentifier,
            reminderTimestamp = Instant.fromEpochMilliseconds(row.reminderTimestamp),
        )
    }

    /** 寫入一筆提醒 */
    fun insert(link: CampaignReminderLink) {
        queries.insertReminder(
            CampaignReminder(link.campaignId, link.eventIdentifier, link.reminderTimestamp.toEpochMilliseconds()),
        )
    }

    /** 新增開團的提醒，已有提醒時更新最早寫入的那一筆 */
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

    /** 開團的行事曆事件識別碼，依寫入的順序 */
    fun fetchEventIdentifiers(campaignId: String): List<String> =
        queries.selectEventIdentifiers(campaignId).executeAsList()

    /** 刪除開團的全部提醒 */
    fun deleteReminderLinks(campaignId: String) {
        queries.deleteReminders(campaignId)
    }

    private fun makeRow(campaign: Campaign) = CampaignRow(
        id = campaign.id,
        name = campaign.name,
        openDate = campaign.openDate.toEpochMilliseconds(),
        closeDate = campaign.closeDate?.toEpochMilliseconds(),
        status = campaign.status.rawValue,
        settledDate = campaign.settledDate?.toEpochMilliseconds(),
        notes = campaign.notes,
    )

    private fun makeCampaign(row: CampaignRow) = Campaign(
        id = row.id,
        name = row.name,
        openDate = Instant.fromEpochMilliseconds(row.openDate),
        closeDate = row.closeDate?.let(Instant::fromEpochMilliseconds),
        status = RecordValues("Campaign", row.id).rawValue("status", row.status),
        settledDate = row.settledDate?.let(Instant::fromEpochMilliseconds),
        notes = row.notes,
    )
}
