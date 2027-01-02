package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink

/**
 * 畫面修改開團時使用的操作：取得編輯的基底，以及寫入
 *
 * 顯示用的內容由 [LedgerQueries] 訂閱；訂閱收到的內容可能比剛完成的寫入舊，不能當編輯的基底
 */
public interface CampaignEdits {

    /**
     * 讀取全部開團，排在先前送出的寫入之後
     *
     * @return 全部開團，順序和 [CampaignRepository.fetchCampaigns] 相同
     */
    public suspend fun fetchCurrentCampaigns(): PersistenceResult<List<Campaign>>

    /**
     * 讀取一個開團的提醒，排在先前送出的寫入之後
     *
     * @param campaignId 開團編號
     * @return 這個開團的提醒；沒有時為 `null`，有多筆時取最後寫入的
     */
    public suspend fun fetchCurrentReminderLink(campaignId: String): PersistenceResult<CampaignReminderLink?>

    /**
     * 新增或更新開團；改名時改用 [renameCampaign]
     *
     * @param campaign 要儲存的開團
     * @param base 編輯前讀到的開團，新增時為 `null`
     * @return 已儲存；開團已經在別處改過，或名稱和另一個開團重複時沒有寫入
     */
    public suspend fun saveCampaign(campaign: Campaign, base: Campaign?): PersistenceResult<CampaignSaveOutcome>

    /**
     * 儲存改名後的開團，並更新訂單上的開團名稱
     *
     * @param campaign 改名後的開團
     * @param base 改名前讀到的開團
     * @return 已儲存；開團已經在別處改過，或名稱和另一個開團重複時沒有寫入
     */
    public suspend fun renameCampaign(campaign: Campaign, base: Campaign): PersistenceResult<CampaignSaveOutcome>

    /**
     * 刪除開團與它的提醒，並從訂單移除開團的名稱
     *
     * @param campaignId 要刪除的開團編號
     * @return 實際移除的名稱與要從行事曆刪除的事件；開團已不存在時為 `null`
     */
    public suspend fun removeCampaign(campaignId: String): PersistenceResult<CampaignRemoval?>

    /**
     * 新增或更新開團的提醒；開團已不存在時不寫入
     *
     * @param link 開團的行事曆事件與提醒時間
     * @return 已儲存，或開團已經刪除
     */
    public suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<ReminderLinkSaveOutcome>

    /**
     * 刪除開團的全部提醒
     *
     * @param campaignId 開團編號
     * @return 寫入的結果
     */
    public suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit>
}
