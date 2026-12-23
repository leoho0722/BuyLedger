package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.removingCampaign
import com.leoho.buyledger.shared.domain.renamingCampaign

/** 開團與行事曆提醒的讀寫；每個函式對應 iOS `CampaignService` 的同名操作，寫入各是一個交易 */
public class CampaignRepository(private val handle: DatabaseHandle) {

    /** 全部開團，依開團日期由新到舊，日期相同時依編號 */
    public suspend fun fetchCampaigns(): PersistenceResult<List<Campaign>> =
        handle.read { CampaignRecords(it).fetchAll() }

    /** 新增或更新開團；改名時改用 [renameCampaign]，訂單才會一起更新 */
    public suspend fun saveCampaign(campaign: Campaign): PersistenceResult<Unit> =
        handle.write { CampaignRecords(it).save(campaign) }

    /**
     * 刪除開團與它的提醒，並從訂單移除開團名稱 [name]
     *
     * 開團不存在，或另一個開團也叫這個名稱時，仍會移除訂單上的名稱
     *
     * @return 要從行事曆刪除的事件識別碼；沒有提醒時為 `null`
     */
    public suspend fun removeCampaign(campaignId: String, name: String): PersistenceResult<String?> =
        handle.write { database ->
            val records = CampaignRecords(database)
            val orders = OrderRecords(database)
            records.delete(campaignId)
            orders.rewrite(orders.idsInCampaign(name)) { it.removingCampaign(name) }

            val eventIdentifier = records.fetchEventIdentifiers(campaignId).firstOrNull()
            records.deleteReminderLinks(campaignId)
            eventIdentifier
        }

    /**
     * 儲存改名後的開團，並更新訂單上的開團名稱
     *
     * 開團保存傳入的名稱，訂單使用去掉頭尾空白的名稱；新名稱是空白或和 [previousName] 相同時不更新訂單
     */
    public suspend fun renameCampaign(campaign: Campaign, previousName: String): PersistenceResult<Unit> =
        handle.write { database ->
            CampaignRecords(database).save(campaign)
            LookupItemRename(previousName, campaign.name).normalizedNewName?.let { newName ->
                val orders = OrderRecords(database)
                orders.rewrite(orders.idsInCampaign(previousName)) { it.renamingCampaign(previousName, newName) }
            }
        }

    /** 每個開團的提醒，以開團編號為鍵；同一個開團有多筆時取最後寫入的 */
    public suspend fun fetchReminderLinks(): PersistenceResult<Map<String, CampaignReminderLink>> =
        handle.read { database -> CampaignRecords(database).fetchReminderLinks().associateBy { it.campaignId } }

    /** 新增或更新開團的提醒 */
    public suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<Unit> =
        handle.write { CampaignRecords(it).save(link) }

    /** 刪除開團的全部提醒；沒有提醒時不變更資料 */
    public suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit> =
        handle.write { CampaignRecords(it).deleteReminderLinks(campaignId) }
}
