package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignEditFormOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListOutput
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState

/**
 * 開團分頁的導覽，清單之上最多一個詳情與一個表單
 *
 * @property backStack 這個分頁的返回堆疊
 * @property list 取得常駐的清單 Store；資料還不能使用時為 `null`，這時不開啟任何畫面
 * @property navigate 開啟其他分頁也會用到的目的地
 */
class CampaignsCoordinator(
    private val backStack: TabBackStack<AppScreenKey>,
    private val list: () -> StoreHandle<CampaignListState, CampaignListIntent, CampaignListOutput>?,
    private val navigate: (Destination) -> Unit,
) {

    /** 開著的詳情顯示的開團識別碼；沒有時為 `null` */
    val openDetailId: String?
        get() = backStack.entries.firstNotNullOfOrNull { (it.key as? AppScreenKey.CampaignDetail)?.campaignId }

    /** 是否開著表單；這時清單與詳情的確認框與通知要等它關閉 */
    val isPresentingItem: Boolean
        get() = backStack.isPresentingItem

    /** 詳情是否只看未收款的訂單；下一個開啟的詳情沿用，只在這次執行期間保留 */
    var isShowingUnpaidOnly: Boolean by mutableStateOf(false)
        private set

    /**
     * 開啟一個開團的詳情，取代目前的詳情；已經開著同一個時保留。表單開著時不做事
     *
     * @param campaignId 開團的識別碼
     */
    fun showDetail(campaignId: String) {
        if (list() == null || backStack.isPresentingItem) return
        backStack.showAboveRoot(AppScreenKey.CampaignDetail(campaignId))
    }

    /**
     * 開啟開團的表單；已經開著表單時不做事，輸入中的內容不會被取代
     *
     * @param campaignId 要編輯的開團識別碼；新增時為 `null`
     */
    fun showForm(campaignId: String?) {
        if (list() == null || backStack.isPresentingItem) return
        backStack.push(AppScreenKey.CampaignForm(campaignId))
    }

    /**
     * 處理開團清單的輸出
     *
     * @param output 清單的 Store 送出的輸出
     */
    fun handleList(output: CampaignListOutput) {
        when (output) {
            is CampaignListOutput.Navigate -> navigate(output.destination)

            // 詳情觀察同一個開團，由它自己要求關閉
            is CampaignListOutput.CampaignDeleted -> Unit
        }
    }

    /**
     * 處理開團詳情的輸出
     *
     * @param entryId 送出輸出的那一層
     * @param output 詳情的 Store 送出的輸出
     */
    fun handleDetail(entryId: Long, output: CampaignDetailOutput) {
        when (output) {
            is CampaignDetailOutput.Navigate -> navigate(output.destination)
            CampaignDetailOutput.CloseRequested -> backStack.remove(entryId)
            is CampaignDetailOutput.CampaignDeleted -> Unit
            is CampaignDetailOutput.UnpaidOnlyChanged -> isShowingUnpaidOnly = output.isShowingUnpaidOnly
        }
    }

    /**
     * 處理開團表單的輸出
     *
     * @param entryId 送出輸出的那一層
     * @param output 表單的 Store 送出的輸出
     */
    fun handleForm(entryId: Long, output: CampaignEditFormOutput) {
        when (output) {
            is CampaignEditFormOutput.CampaignRenamed -> Unit
            CampaignEditFormOutput.Saved, CampaignEditFormOutput.CloseRequested -> backStack.remove(entryId)
        }
    }

    /** 資料不能再使用：回到清單 */
    internal fun reset() {
        backStack.popToRoot()
    }
}
