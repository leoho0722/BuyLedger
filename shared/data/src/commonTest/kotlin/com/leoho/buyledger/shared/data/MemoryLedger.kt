package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.SqlDriver
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers

/**
 * 記憶體中的帳本
 *
 * @property handle 已開啟的資料庫
 * @property driver [handle] 使用的連線，用來寫入正式程式不會寫的內容
 */
internal class MemoryLedger(val handle: DatabaseHandle, val driver: SqlDriver) {

    /**
     * 直接執行一段 SQL
     *
     * @param sql 要執行的 SQL
     */
    fun execute(sql: String) {
        driver.execute(identifier = null, sql = sql, parameters = 0)
    }
}

/**
 * 建立記憶體中的空帳本
 *
 * @param dispatcher 讀寫資料庫的執行緒；要以虛擬時間控制讀取時傳入測試的排程器
 * @return 已開啟的 [MemoryLedger]
 */
@OptIn(LedgerLifecycleApi::class)
internal suspend fun makeMemoryLedger(dispatcher: CoroutineDispatcher = Dispatchers.Default): MemoryLedger {
    lateinit var openedDriver: SqlDriver
    val factory = object : DriverFactory() {
        private val base = memoryDriverFactory()

        override fun readSchemaVersion(location: LedgerStorageLocation) = base.readSchemaVersion(location)

        override fun open(location: LedgerStorageLocation) = base.open(location).also { openedDriver = it }

        override fun indicatesDamage(error: Throwable) = base.indicatesDamage(error)
    }
    val handle = DatabaseHandle(factory, Clock.System, dispatcher)
    val temporary = TemporaryLedger()
    assertEquals(CreateDatabaseResult.Created, handle.create(temporary.location))
    // 記憶體的連線不使用目錄
    temporary.delete()
    return MemoryLedger(handle, openedDriver)
}

/**
 * 取出 [PersistenceResult] 成功的內容；失敗時測試失敗並顯示原因
 *
 * @param T 成功內容的型別
 * @return 成功的內容
 */
internal fun <T> PersistenceResult<T>.valueOrFail(): T = assertIs<PersistenceResult.Success<T>>(this, "$this").value

/**
 * 取出 [PersistenceResult] 失敗的原因；成功時測試失敗
 *
 * @return 失敗的原因
 */
internal fun PersistenceResult<*>.failureOrFail(): PersistenceFailure =
    assertIs<PersistenceResult.Failure>(this, "$this").failure
