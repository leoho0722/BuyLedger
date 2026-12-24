package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.data.LedgerQuery
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.LedgerWriter
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.OrdersQueryLoader
import com.leoho.buyledger.shared.data.WriteBackPolicy
import com.leoho.buyledger.shared.data.makeLedgerWriter
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.IO
import kotlinx.coroutines.SupervisorJob
import org.koin.core.module.Module
import org.koin.core.qualifier.named
import org.koin.dsl.module

/** 帳本查詢讀取執行的範圍；和環境同壽命，`SharedEnvironment.close()` 以它停止讀取 */
internal val ledgerQueryScope = named("ledgerQueryScope")

/**
 * 共用帳本資料庫的綁定
 *
 * 建立連線的 `DriverFactory` 與排序名稱的 `NameCollator` 由各平台的模組提供。平台有原有的資料庫時另外註冊
 * [WriteBackPolicy.REQUIRED]，沒有註冊就視為不需要寫回
 *
 * @param location 資料庫與照片的位置
 * @return 註冊 [location]、[DatabaseHandle]、[LedgerWriter]、三個 repository、[OrdersQueryLoader] 與
 * [LedgerQueries] 單例的模組
 */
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
    single<CoroutineScope>(ledgerQueryScope) { CoroutineScope(SupervisorJob() + Dispatchers.Default) }
    single<OrdersQueryLoader> {
        val repository = get<OrderRepository>()
        OrdersQueryLoader { repository.fetchOrders() }
    }
    // 查詢在第一次取用時取得讀取的方式，要取代 `OrdersQueryLoader` 得在那之前
    single {
        LedgerQueries(
            orders = LedgerQuery(
                changes = get<DatabaseHandle>().changes,
                scope = get(ledgerQueryScope),
                load = get<OrdersQueryLoader>()::load,
            ),
        )
    }
}
