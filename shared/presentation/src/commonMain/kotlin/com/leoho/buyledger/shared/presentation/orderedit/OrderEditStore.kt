package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.photo.StagedPhotoPresence
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import kotlin.time.Clock

/**
 * 建立訂單表單的 Store，建立後立刻開始讀取
 *
 * @param runtime Store 的執行環境
 * @param seed 開啟表單的方式
 * @param orders 訂單清單的查詢
 * @param campaigns 開團清單的查詢
 * @param lookups 全部主檔的查詢
 * @param orderEdits 讀取與寫入訂單
 * @param lookupEdits 讀取與新增主檔
 * @param currencyCatalog 快取的幣別清單
 * @param preferences 新訂單的預設幣別
 * @param calendarSource 判斷開團結單日的曆法
 * @param stagedPhotos 草稿的暫存照片是否還在
 * @param clock 現在時間
 * @param idGenerator 訂單與商品的編號
 * @param nameCollator 名稱的排序規則
 * @return 訂單表單的 Store
 */
public fun makeOrderEditStore(
    runtime: StoreRuntime,
    seed: OrderEditSeed,
    orders: LedgerQuerySource<List<LedgerOrder>>,
    campaigns: LedgerQuerySource<List<Campaign>>,
    lookups: LedgerQuerySource<LookupCatalogReadResult>,
    orderEdits: OrderEdits,
    lookupEdits: LookupEdits,
    currencyCatalog: CurrencyCatalogProvider,
    preferences: PreferencesRepository,
    calendarSource: LedgerCalendarSource,
    stagedPhotos: StagedPhotoPresence,
    clock: Clock,
    idGenerator: IdGenerator,
    nameCollator: NameCollator,
): Store<OrderEditState, OrderEditIntent, OrderEditOutput> {
    val dependencies = OrderEditDependencies(
        orders = orders,
        campaigns = campaigns,
        lookups = lookups,
        orderEdits = orderEdits,
        lookupEdits = lookupEdits,
        currencyCatalog = currencyCatalog,
        preferences = preferences,
        calendarSource = calendarSource,
        stagedPhotos = stagedPhotos,
        clock = clock,
        idGenerator = idGenerator,
        nameCollator = nameCollator,
    )
    return Store(OrderEditReducer(seed, dependencies), runtime).also { it.send(Started) }
}
