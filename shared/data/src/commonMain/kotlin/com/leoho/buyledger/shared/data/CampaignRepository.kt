package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.removingCampaign
import com.leoho.buyledger.shared.domain.renamingCampaign

/**
 * 開團與行事曆提醒的讀寫；每個函式對應 iOS `CampaignService` 的同名操作，寫入各是一個交易
 *
 * @property handle 共用資料庫連線的擁有者
 * @property writer 帳本寫入的唯一入口
 */
public class CampaignRepository(
    private val handle: DatabaseHandle,
    private val writer: LedgerWriter,
) {

    /**
     * 讀取全部開團
     *
     * @return 全部開團，依開團日期由新到舊，日期相同時依編號
     */
    public suspend fun fetchCampaigns(): PersistenceResult<List<Campaign>> =
        handle.read { CampaignRecords(it).fetchAll() }

    /**
     * 新增或更新開團；改名時改用 [renameCampaign]，訂單才會一起更新
     *
     * @param campaign 要儲存的開團，取代相同編號的開團
     * @return 寫入的結果
     */
    public suspend fun saveCampaign(campaign: Campaign): PersistenceResult<Unit> =
        write { database ->
            CampaignRecords(database).save(campaign)
            LedgerCommit.written(Unit, CampaignWriteBackOperation.Save(campaign.toRawCampaign()))
        }

    /**
     * 刪除開團與它的提醒，並從訂單移除開團名稱 [name]
     *
     * 開團不存在，或另一個開團也叫這個名稱時，仍會移除訂單上的名稱
     *
     * @param campaignId 要刪除的開團編號
     * @param name 開團名稱，以 Unicode 正規等價比對訂單上的名稱
     * @return 要從行事曆刪除的事件識別碼，有多筆提醒時取最早寫入的那一筆；沒有提醒時為 `null`
     */
    public suspend fun removeCampaign(campaignId: String, name: String): PersistenceResult<String?> =
        write { database ->
            val records = CampaignRecords(database)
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
     * 開團保存傳入的名稱，訂單使用去掉頭尾空白的名稱；新名稱是空白或和 [previousName] 相同時不更新訂單
     *
     * @param campaign 改名後的開團
     * @param previousName 改名前的開團名稱
     * @return 寫入的結果
     */
    public suspend fun renameCampaign(campaign: Campaign, previousName: String): PersistenceResult<Unit> =
        write { database ->
            CampaignRecords(database).save(campaign)
            LookupItemRename(previousName, campaign.name).normalizedNewName?.let { newName ->
                val orders = OrderRecords(database)
                orders.rewrite(orders.idsInCampaign(previousName)) { it.renamingCampaign(previousName, newName) }
            }
            LedgerCommit.written(Unit, CampaignWriteBackOperation.Rename(campaign.toRawCampaign(), previousName))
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
    public suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<Unit> =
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
    public suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit> =
        write { database ->
            CampaignRecords(database).deleteReminderLinks(campaignId)
            LedgerCommit.written(Unit, CampaignWriteBackOperation.RemoveReminderLink(campaignId))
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
