package com.leoho.buyledger.shared.data.checksum

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceFailureException
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.catchingFailure
import com.leoho.buyledger.shared.data.photo.PhotoDirectory
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.sha256
import com.leoho.buyledger.shared.data.startSha256
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

/** 計算 checksum 時怎麼檢查照片檔 */
public enum class PhotoCheck {

    /** 檔案存在而且大小相符；內容毀損而大小不變時找不出來 */
    SIZE,

    /** 重新讀取每個檔案計算雜湊；比 [SIZE] 久，但找得出大小不變的毀損 */
    CONTENT,
}

/**
 * 計算共用資料庫的 checksum；兩個資料庫的結果相同，代表每一筆紀錄的每個欄位都相同
 *
 * 分成讀出快照、檢查照片與計算三步，只有讀出快照與複查可疑的照片時占用資料庫
 *
 * @property handle 共用資料庫連線的擁有者
 */
public class DatasetChecksum(private val handle: DatabaseHandle) {

    /**
     * 依序讀出快照、檢查照片並計算；照片毀損不算失敗，列在 [DatasetReport.corruptedPhotos]
     *
     * 讀出快照之後不受取消影響
     *
     * @param photoCheck 怎麼檢查照片檔
     * @return 帳本的 checksum 與比對用的內容；讀出、檢查或計算沒有完成時是失敗
     */
    public suspend fun compute(photoCheck: PhotoCheck): PersistenceResult<DatasetReport> {
        val dataset = when (val result = readSnapshot()) {
            is PersistenceResult.Success -> result.value
            is PersistenceResult.Failure -> return result
        }
        return withContext(NonCancellable) {
            when (val result = checkPhotos(dataset, photoCheck)) {
                is PersistenceResult.Success -> withContext(Dispatchers.Default) {
                    catchingFailure(PersistenceFailure::FetchFailed) { report(dataset, result.value) }
                }

                is PersistenceResult.Failure -> result
            }
        }
    }

    /**
     * 在一次獨占操作內讀出全部紀錄；不讀照片檔
     *
     * @return 讀出的帳本，訂單帶有照片的雜湊與大小；讀不出來時是失敗
     */
    internal suspend fun readSnapshot(): PersistenceResult<LedgerDataset> = handle.read { it.readDataset() }

    /**
     * 對已讀出的帳本計算，不讀資料庫與照片檔
     *
     * @param dataset 已讀出的帳本
     * @param corruptedPhotos [checkPhotos] 的結果
     * @return 帳本的 checksum 與比對用的內容
     */
    internal fun report(
        dataset: LedgerDataset,
        corruptedPhotos: List<PersistenceFailure.PhotoCorruption>,
    ): DatasetReport = makeReport(dataset, corruptedPhotos)

    /**
     * 檢查 [dataset] 引用的照片檔，找出毀損的照片
     *
     * 檢查期間其他讀寫可以進行，之後被換掉或刪除的照片不算毀損
     *
     * @param dataset 已讀出的帳本
     * @param photoCheck 怎麼檢查照片檔
     * @param afterEachPhoto 每檢查完一張照片呼叫一次，讓測試在檢查途中操作資料庫；正式呼叫不傳
     * @return 毀損的照片，依訂單再依照片的順序；資料庫沒有開啟、有可疑的照片而連線已經關閉或換過，
     *     或複查時讀取出錯時失敗
     */
    internal suspend fun checkPhotos(
        dataset: LedgerDataset,
        photoCheck: PhotoCheck,
        afterEachPhoto: suspend (PhotoRef) -> Unit = {},
    ): PersistenceResult<List<PersistenceFailure.PhotoCorruption>> {
        val verifiesContent = photoCheck == PhotoCheck.CONTENT
        val scanned = handle.readPhotoDirectory { directory ->
            directory to findSuspects(dataset, directory, verifiesContent, afterEachPhoto)
        }
        val (directory, suspects) = when (scanned) {
            is PersistenceResult.Success -> scanned.value
            is PersistenceResult.Failure -> return scanned
        }
        if (suspects.isEmpty()) return PersistenceResult.Success(emptyList())
        return confirmCorruption(dataset, directory, suspects, verifiesContent)
    }

    /**
     * 逐張檢查照片檔，找出可疑的照片
     *
     * 沒有持有資料庫的鎖，可疑的照片可能只是剛被其他寫入刪除，要再複查
     *
     * @param dataset 已讀出的帳本
     * @param directory 要檢查的照片目錄
     * @param verifiesContent 是否另外重算檔案的雜湊
     * @param afterEachPhoto 每檢查完一張照片呼叫一次
     * @return 不符或讀不出來的照片
     */
    private suspend fun findSuspects(
        dataset: LedgerDataset,
        directory: PhotoDirectory,
        verifiesContent: Boolean,
        afterEachPhoto: suspend (PhotoRef) -> Unit,
    ): Set<PhotoRef> {
        // 多筆訂單共用的照片只讀一次
        val photos = dataset.orders.flatMap { it.photos }.distinct()
        return photos.filterTo(mutableSetOf()) { photo ->
            currentCoroutineContext().ensureActive()
            val isIntact = try {
                directory.isStored(photo, verifiesContent)
            } catch (_: Exception) {
                false
            }
            afterEachPhoto(photo)
            !isIntact
        }
    }

    /**
     * 在一次獨占操作內複查可疑的照片：訂單現在仍引用，而且仍不符，才是毀損
     *
     * @param dataset 已讀出的帳本
     * @param directory 檢查時使用的照片目錄
     * @param suspects [findSuspects] 找到的可疑照片
     * @param verifiesContent 是否另外重算檔案的雜湊
     * @return 毀損的照片，依訂單再依照片的順序；資料庫已經關閉或換過連線，或讀取出錯時失敗
     */
    private suspend fun confirmCorruption(
        dataset: LedgerDataset,
        directory: PhotoDirectory,
        suspects: Set<PhotoRef>,
        verifiesContent: Boolean,
    ): PersistenceResult<List<PersistenceFailure.PhotoCorruption>> = handle.readPhotos { database, photos ->
        // 目錄物件跟著連線建立；換過連線時新的資料庫不引用舊的照片，毀損會被當成正常
        if (photos.directory !== directory) {
            throw PersistenceFailureException(PersistenceFailure.DatabaseUnavailable)
        }
        val records = OrderRecords(database)
        dataset.orders.flatMap { order ->
            val suspected = order.photos.distinct().filter { it in suspects }
            val current = if (suspected.isEmpty()) emptyList() else records.fetchPhotos(order.id)
            suspected
                .filter { photo ->
                    current.any { it.sha256 == photo.sha256 && !directory.isStored(it, verifiesContent) }
                }.map { PersistenceFailure.PhotoCorruption(order.id, it.sha256) }
        }
    }
}

/**
 * 計算 [dataset] 的 checksum
 *
 * @param dataset 已讀出的帳本
 * @param corruptedPhotos 毀損的照片；有內容時，相關的訂單不列入紀錄雜湊，也沒有整體與訂單種類的 checksum
 * @return 帳本的 checksum、各種類與各筆紀錄的雜湊，以及依幣別的合計
 */
internal fun makeReport(
    dataset: LedgerDataset,
    corruptedPhotos: List<PersistenceFailure.PhotoCorruption> = emptyList(),
): DatasetReport {
    val lines = dataset.lines()
    val corruptedOrderIds = corruptedPhotos.map { it.orderId }.toSet()
    return DatasetReport(
        checksum = if (corruptedPhotos.isEmpty()) checksum(lines) else null,
        entities = DatasetEntity.entries.map { entity ->
            val entityLines = lines.filter { it.entity == entity }
            val isCorrupted = entity == DatasetEntity.ORDER && corruptedPhotos.isNotEmpty()
            EntityChecksum(entity, entityLines.size, if (isCorrupted) null else checksum(entityLines))
        },
        records = lines
            .filterNot { it.entity == DatasetEntity.ORDER && it.key in corruptedOrderIds }
            .map { RecordHash(it.entity, it.key, sha256(it.text.encodeToByteArray())) },
        controlTotals = dataset.orders
            .groupBy { it.currency }
            .map { (currency, orders) ->
                CurrencyTotal(
                    currency = currency,
                    orderCount = orders.size,
                    chargedAmount = orders.fold(BigDecimal.ZERO) { total, order -> total + order.chargedAmount },
                    itemCost = orders.fold(BigDecimal.ZERO) { total, order -> total + order.itemCost },
                )
            }.sortedWith { a, b -> compareCodePoints(a.currency.storedValue, b.currency.storedValue) },
        corruptedPhotos = corruptedPhotos,
    )
}

/**
 * 每一行都以換行結尾，再計算全部內容的 SHA-256
 *
 * @param lines 要計算的行，依傳入的順序
 * @return 小寫十六進位的雜湊；沒有任何一行時是空內容的雜湊
 */
private fun checksum(lines: List<DatasetLine>): String {
    val sha256 = startSha256()
    for (line in lines) {
        val bytes = "${line.text}\n".encodeToByteArray()
        sha256.update(bytes, bytes.size)
    }
    return sha256.finish().toHexString()
}
