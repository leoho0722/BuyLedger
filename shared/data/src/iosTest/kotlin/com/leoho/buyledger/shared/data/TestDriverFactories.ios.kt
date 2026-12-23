package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.native.inMemoryDriver
import co.touchlab.sqliter.DatabaseConfiguration
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

internal actual fun fileDriverFactory(): DriverFactory = NativeDriverFactory()

internal actual fun memoryDriverFactory(): DriverFactory = object : DriverFactory() {

    override fun readSchemaVersion(location: LedgerStorageLocation): Long = 0

    override fun open(location: LedgerStorageLocation): SqlDriver =
        inMemoryDriver(LedgerDatabase.Schema, DatabaseConfiguration.Extended(foreignKeyConstraints = true))
}
