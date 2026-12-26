package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.InsertDatasetResult
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.photo.PhotoStore
import kotlin.time.Clock
import kotlinx.io.IOException
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/**
 * 把 UI 測試的種子直接寫進共用資料庫，不經平台資料庫匯入
 *
 * 不經過帳本的寫入器，所以不會寫回平台資料庫。要在建立任何 Store 之前完成
 *
 * @property handle 共用資料庫的連線；還沒有開啟時由它開啟或建立
 * @property location 共用資料庫與照片的位置
 * @property clock 推導種子日期與記錄時間使用的時鐘
 */
@OptIn(LedgerLifecycleApi::class)
public class LedgerSeeder(
    private val handle: DatabaseHandle,
    private val location: LedgerStorageLocation,
    private val clock: Clock,
) {

    /** 遷移狀態的讀寫 */
    private val state = MigrationStateRepository(handle)

    /**
     * 寫入 [profile] 的內容，並標記為已經匯入、已經以共用資料庫為主，而且今天比對過
     *
     * 已經放過種子的資料庫保留原本的內容，App 重新啟動時才不會蓋掉測試做過的修改
     *
     * @param profile 種子的組合
     * @return 寫入的結果
     */
    public suspend fun seed(profile: SeedProfile): SeedResult {
        prepareDatabase()?.let { return it }
        when (val importedAt = state.value(MigrationMetaKey.IMPORT_COMPLETED_AT)) {
            is PersistenceResult.Failure -> return SeedResult.Failed("讀取遷移狀態失敗：${importedAt.failure}")
            is PersistenceResult.Success -> if (importedAt.value != null) return SeedResult.AlreadySeeded
        }
        // 上一次在標記之前中斷時，資料庫裡有寫到一半的種子
        val cleared = state.clearLedgerTables()
        if (cleared is PersistenceResult.Failure) return SeedResult.Failed("清空帳本失敗：${cleared.failure}")

        val seed = makeLedgerSeed(profile, clock.now())
        val orders = seed.orders.map { order ->
            when (val adoption = adoptPhotos(order, seed.photosByOrderId[order.id].orEmpty())) {
                is PersistenceResult.Failure -> return SeedResult.Failed("寫入照片失敗：${adoption.failure}")
                is PersistenceResult.Success -> adoption.value
            }
        }
        val inserted = LedgerDatasetRepository(handle).insertAll(
            LedgerDataset(
                categories = seed.lookups.categories,
                paymentMethods = seed.lookups.paymentMethods,
                orderSources = seed.lookups.orderSources,
                reconciliationStatuses = seed.lookups.reconciliationStatuses,
                feeItems = seed.lookups.feeItems,
                campaigns = seed.campaigns,
                reminderLinks = emptyList(),
                orders = orders,
            ),
        )
        return when (inserted) {
            is InsertDatasetResult.Failed -> SeedResult.Failed("寫入種子失敗：${inserted.position}，${inserted.failure}")
            InsertDatasetResult.Inserted -> markAsSwitched()
        }
    }

    /**
     * 開啟共用資料庫，還沒有時建立
     *
     * @return 不能使用時是失敗；可以使用時為 `null`
     */
    private suspend fun prepareDatabase(): SeedResult.Failed? = when (val opened = handle.openExisting(location)) {
        OpenDatabaseResult.Opened, OpenDatabaseResult.AlreadyOpen -> null
        OpenDatabaseResult.Missing -> when (val created = handle.create(location)) {
            CreateDatabaseResult.Created, CreateDatabaseResult.AlreadyOpen -> null
            CreateDatabaseResult.AlreadyExists -> SeedResult.Failed("資料庫讀不出來")
            is CreateDatabaseResult.Failed -> SeedResult.Failed("建立資料庫失敗：${created.cause}")
        }
        is OpenDatabaseResult.NewerSchema -> SeedResult.Failed("資料庫由較新的版本 (${opened.version}) 寫入")
        is OpenDatabaseResult.Unreadable -> SeedResult.Failed("開啟資料庫失敗：${opened.cause}")
    }

    /**
     * 把照片放進照片目錄，並讓訂單引用它們
     *
     * @param order 還沒有照片的訂單
     * @param contents 依顯示順序的照片內容
     * @return 帶有照片的訂單，或第一張放不進去的照片的失敗原因
     */
    private suspend fun adoptPhotos(order: LedgerOrder, contents: List<ByteArray>): PersistenceResult<LedgerOrder> {
        val photoStore = PhotoStore(handle)
        val photos = mutableListOf<PhotoRef>()
        contents.forEachIndexed { index, content ->
            val stagingPath = Path(location.photoStagingDirectory, "seed-${order.id}-$index")
            try {
                SystemFileSystem.sink(stagingPath).buffered().use { it.write(content) }
            } catch (error: IOException) {
                return PersistenceResult.Failure(PersistenceFailure.SaveFailed(error))
            }
            when (val adoption = photoStore.adopt(stagingPath.toString(), verifiesExisting = true)) {
                is PersistenceResult.Failure -> return adoption
                is PersistenceResult.Success -> photos += adoption.value
            }
        }
        return PersistenceResult.Success(order.copy(photos = photos))
    }

    /**
     * 標記為已經匯入、已經以共用資料庫為主，而且今天比對過，啟動時才不會再做這三件事
     *
     * @return 寫入的結果
     */
    private suspend fun markAsSwitched(): SeedResult {
        val now = clock.now().toEpochMilliseconds().toString()
        val marked = state.update(
            mapOf(
                MigrationMetaKey.IMPORT_COMPLETED_AT to now,
                MigrationMetaKey.IMPORT_LAST_OUTCOME to "completed",
                MigrationMetaKey.PRIMARY_SWITCHED_AT to now,
                MigrationMetaKey.SHADOW_STARTED_AT to now,
                MigrationMetaKey.SHADOW_LAST_CHECK_AT to now,
                MigrationMetaKey.SHADOW_LAST_CHECK_RESULT to "matched",
            ),
        )
        return when (marked) {
            is PersistenceResult.Failure -> SeedResult.Failed("標記為已切換失敗：${marked.failure}")
            is PersistenceResult.Success -> SeedResult.Seeded
        }
    }
}

/** 寫入種子的結果 */
public sealed interface SeedResult {

    /** 已寫入種子 */
    public data object Seeded : SeedResult

    /** 資料庫已經放過種子，沒有改變任何內容 */
    public data object AlreadySeeded : SeedResult

    /**
     * 沒有寫入，或只寫入一部分
     *
     * @property reason 失敗的步驟與原因，供測試紀錄使用
     */
    public data class Failed(val reason: String) : SeedResult
}
