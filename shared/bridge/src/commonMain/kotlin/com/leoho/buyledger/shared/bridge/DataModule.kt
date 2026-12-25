package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerAssemblyApi
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.data.LedgerQueryLoader
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.LedgerWriter
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.WriteBackPolicy
import com.leoho.buyledger.shared.data.makeLedgerQueries
import com.leoho.buyledger.shared.data.makeLedgerQueryLoader
import com.leoho.buyledger.shared.data.makeLedgerWriter
import com.leoho.buyledger.shared.data.photo.StagedPhotoPresence
import com.leoho.buyledger.shared.data.photo.makeStagedPhotoPresence
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.IO
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * 共用帳本資料庫的綁定
 *
 * 建立連線的 `DriverFactory` 與排序名稱的 `NameCollator` 由各平台的模組提供。平台有原有的資料庫時另外註冊
 * [WriteBackPolicy.REQUIRED]，沒有註冊就視為不需要寫回
 *
 * @param location 資料庫與照片的位置
 * @return 註冊 [location]、[DatabaseHandle]、[LedgerWriter]、三個 repository、[OrderEdits]、[CampaignEdits]、
 * [LookupEdits]、[StagedPhotoPresence]、[LedgerQueryLoader] 與 [LedgerQueries] 單例的模組
 */
@OptIn(LedgerAssemblyApi::class)
internal fun dataModule(location: LedgerStorageLocation): Module = module {
    single { location }
    single { DatabaseHandle(driverFactory = get(), clock = get(), dispatcher = Dispatchers.IO) }
    single<LedgerWriter> {
        makeLedgerWriter(
            handle = get(),
            writeBackPolicy = getOrNull<WriteBackPolicy>() ?: WriteBackPolicy.NOT_USED,
            dispatcher = Dispatchers.IO,
        )
    }
    single { OrderRepository(handle = get(), writer = get()) }
    single { CampaignRepository(handle = get(), writer = get()) }
    single { LookupRepository(handle = get(), writer = get(), collator = get()) }
    // 畫面的 Store 只取用這三個介面，模擬寫入失敗時取代的也是它們
    single<OrderEdits> { get<OrderRepository>() }
    single<CampaignEdits> { get<CampaignRepository>() }
    single<LookupEdits> { get<LookupRepository>() }
    single<StagedPhotoPresence> { makeStagedPhotoPresence(location = get(), dispatcher = Dispatchers.IO) }
    single<LedgerQueryLoader> { makeLedgerQueryLoader(orders = get(), campaigns = get(), lookups = get()) }
    // 查詢在第一次取用時取得讀取的方式，要取代 `LedgerQueryLoader` 得在那之前
    single<LedgerQueries> {
        makeLedgerQueries(changes = get<DatabaseHandle>().changes, scope = get(environmentScope), loader = get())
    }
}
