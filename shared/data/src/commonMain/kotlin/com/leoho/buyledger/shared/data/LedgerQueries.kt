package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import kotlinx.coroutines.CoroutineScope

/**
 * 帳本每一種查詢的來源，一種查詢一個屬性
 *
 * 整組以一個型別交給相依注入容器：容器以去掉泛型的類別辨識型別，逐一登記時不同查詢會互相覆蓋
 *
 * @property orders 全部訂單
 * @property campaigns 全部開團
 * @property lookups 全部主檔與讀取失敗的種類
 * @property reminderLinks 開團與行事曆提醒的對應，以開團編號為鍵
 */
public class LedgerQueries(
    public val orders: LedgerQuerySource<List<LedgerOrder>>,
    public val campaigns: LedgerQuerySource<List<Campaign>>,
    public val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    public val reminderLinks: LedgerQuerySource<Map<String, CampaignReminderLink>>,
) {

    /** 讓最近一次讀取沒有完整成功的查詢各再讀一次；其他查詢不讀取 */
    public fun reloadAfterFailures() {
        listOf(orders, campaigns, lookups, reminderLinks).forEach { it.reloadAfterFailure() }
    }
}

/**
 * 建立每一種查詢的來源；有人訂閱時才讀取
 *
 * @param changes 帳本內容的變更序號
 * @param scope 讀取執行的範圍；取消之後不再讀取
 * @param loader 讀取的方式
 * @return 都還沒有開始讀取的來源
 */
@LedgerAssemblyApi
public fun makeLedgerQueries(changes: LedgerChanges, scope: CoroutineScope, loader: LedgerQueryLoader): LedgerQueries =
    LedgerQueries(
        orders = LedgerQuery(changes, scope, load = loader::loadOrders),
        campaigns = LedgerQuery(changes, scope, load = loader::loadCampaigns),
        lookups = LedgerQuery(changes, scope, isComplete = { it.failures.isEmpty() }, load = loader::loadLookups),
        reminderLinks = LedgerQuery(changes, scope, load = loader::loadReminderLinks),
    )
