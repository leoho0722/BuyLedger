package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.IO
import org.koin.core.module.Module
import org.koin.dsl.module

/** 共用帳本資料庫，存放在 [location]；建立連線的 `DriverFactory` 由各平台的模組提供 */
internal fun dataModule(location: LedgerStorageLocation): Module = module {
    single { location }
    single { DatabaseHandle(driverFactory = get(), clock = get(), dispatcher = Dispatchers.IO) }
}
