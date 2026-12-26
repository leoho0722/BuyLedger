package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerAssemblyApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.migration.FormulaReconciliation
import com.leoho.buyledger.shared.migration.LandingJournal
import com.leoho.buyledger.shared.migration.LedgerReset
import com.leoho.buyledger.shared.migration.LegacyImportSession
import com.leoho.buyledger.shared.migration.MigrationLedger
import com.leoho.buyledger.shared.migration.ShadowJournal
import com.leoho.buyledger.shared.migration.SharedPrimaryJournal
import com.leoho.buyledger.shared.migration.makeFormulaReconciliation
import com.leoho.buyledger.shared.migration.makeLandingJournal
import com.leoho.buyledger.shared.migration.makeLedgerReset
import com.leoho.buyledger.shared.migration.makeLegacyImportSession
import com.leoho.buyledger.shared.migration.makeMigrationLedger
import com.leoho.buyledger.shared.migration.makeShadowJournal
import com.leoho.buyledger.shared.migration.makeSharedPrimaryJournal
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.IO
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * 從 SwiftData 遷移到共用資料庫；只有 iOS 有既有的資料
 *
 * @return 遷移用物件的模組；[LegacyImportSession] 每次取用都新建立，其餘是單例
 */
@OptIn(LedgerAssemblyApi::class)
internal fun migrationModule(): Module = module {
    single<MigrationLedger> { makeMigrationLedger(handle = get(), location = get(), clock = get()) }
    single<LedgerReset> {
        makeLedgerReset(
            handle = get(),
            location = get(),
            clock = get(),
            makeDetachedHandle = { DatabaseHandle(driverFactory = get(), clock = get(), dispatcher = Dispatchers.IO) },
        )
    }
    single<ShadowJournal> { makeShadowJournal(handle = get(), clock = get()) }
    single<LandingJournal> { makeLandingJournal(handle = get(), clock = get()) }
    single<SharedPrimaryJournal> { makeSharedPrimaryJournal(handle = get(), clock = get()) }
    single<FormulaReconciliation> { makeFormulaReconciliation() }
    // 一個實例只匯入一次，每次都要新的
    factory<LegacyImportSession> {
        makeLegacyImportSession(handle = get(), location = get<LedgerStorageLocation>(), reset = get(), clock = get())
    }
}
