package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.NameCollator
import kotlinx.coroutines.Dispatchers

/**
 * 建立不需要寫回的寫入器
 *
 * @param handle 寫入器使用的資料庫連線
 * @return 新的 [LedgerWriter]
 */
internal fun makeTestLedgerWriter(handle: DatabaseHandle): LedgerWriter =
    makeLedgerWriter(handle, WriteBackPolicy.NOT_USED, Dispatchers.Default)

/**
 * 建立測試用的訂單 repository
 *
 * @param handle 資料庫連線
 * @param writer 寫入器；沒有傳入時建立不需要寫回的
 * @return 新的 [OrderRepository]
 */
internal fun makeOrderRepository(
    handle: DatabaseHandle,
    writer: LedgerWriter = makeTestLedgerWriter(handle),
): OrderRepository = OrderRepository(handle, writer)

/**
 * 建立測試用的開團 repository
 *
 * @param handle 資料庫連線
 * @param writer 寫入器；沒有傳入時建立不需要寫回的
 * @return 新的 [CampaignRepository]
 */
internal fun makeCampaignRepository(
    handle: DatabaseHandle,
    writer: LedgerWriter = makeTestLedgerWriter(handle),
): CampaignRepository = CampaignRepository(handle, writer)

/**
 * 建立測試用的主檔 repository
 *
 * @param handle 資料庫連線
 * @param collator 名稱的排序規則
 * @param writer 寫入器；沒有傳入時建立不需要寫回的
 * @return 新的 [LookupRepository]
 */
internal fun makeLookupRepository(
    handle: DatabaseHandle,
    collator: NameCollator,
    writer: LedgerWriter = makeTestLedgerWriter(handle),
): LookupRepository = LookupRepository(handle, writer, collator)
