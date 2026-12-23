package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceFailureException
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.data.startSha256
import kotlin.time.Duration
import kotlin.time.Duration.Companion.days
import kotlin.time.Instant
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/**
 * 一個照片目錄的檔案，以內容的雜湊命名，相同的照片只存一份
 *
 * 檔案和資料庫的列不在同一個交易，所以一律先放檔案再寫列、先提交列再刪檔案：
 * 中途停止或斷電只會留下沒有人引用的檔案，由 [cleanUp] 清掉，不會有列指向不存在的檔案。
 * 只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用，放檔案到刪檔案之間才不會插入其他寫入
 */
internal class PhotoFiles(
    location: LedgerStorageLocation,
    private val database: LedgerDatabase,
) {

    private val directory = Path(location.photosDirectory)

    private val stagingDirectory = Path(location.photoStagingDirectory)

    private val queries = database.ledgerOrderQueries

    /**
     * 把暫存檔放進照片目錄，已有相同的照片時刪除暫存檔
     *
     * @param verifiesExisting 已有相同雜湊的檔案時重算它的雜湊，內容毀損就以暫存檔取代；`false` 時只比對大小
     */
    fun adopt(staged: PhotoInput.Staged, verifiesExisting: Boolean): PhotoRef {
        val placement = place(stagingPath(staged), verifiesExisting)
        if (!placement.isMoved) {
            deleteQuietly(placement.stagingPath)
            return placement.photo
        }
        try {
            synchronizeToStorage(directory)
        } catch (error: Exception) {
            undo(placement)
            throw error
        }
        return placement.photo
    }

    /** 以暫存檔補回遺失或毀損的照片；暫存檔的內容不是 [sha256] 時失敗，不動既有的檔案 */
    fun restore(sha256: String, staged: PhotoInput.Staged) {
        val stagingPath = stagingPath(staged)
        if (readPhoto(stagingPath).sha256 != sha256) {
            throw PersistenceFailureException(PersistenceFailure.PhotoContentMismatch(sha256))
        }
        move(stagingPath, path(sha256))
        synchronizeToStorage(directory)
    }

    /** 一筆訂單的照片檔；有任何一張不在或大小不符時失敗，不回傳其餘的照片 */
    fun files(orderId: String, photos: List<PhotoRef>): List<PhotoFile> = photos.map { photo ->
        if (!isStored(photo, verifiesContent = false)) throw corruption(orderId, photo.sha256)
        PhotoFile(photo.sha256, photo.byteCount, path(photo.sha256).toString())
    }

    /**
     * 寫入會改變照片的列，並讓照片檔保持一致
     *
     * @param photosByOrder 每筆要改變照片的訂單，以及它之後的照片；刪除訂單時是空清單
     * @param unusedPhotos 這次交出但不會用到的照片，寫入成功後刪除其中的暫存檔
     * @param writeRows 在一個交易內寫入列，參數是各訂單照片的雜湊與大小
     */
    fun <T> write(
        photosByOrder: Map<String, List<PhotoInput>>,
        unusedPhotos: List<PhotoInput> = emptyList(),
        writeRows: (Map<String, List<PhotoRef>>) -> T,
    ): T {
        // 動到任何檔案之前，先確認全部暫存檔的路徑
        val stagingPaths = photosByOrder.values.flatten()
            .filterIsInstance<PhotoInput.Staged>()
            .associateWith(::stagingPath)
        val unusedStagingPaths = unusedPhotos.filterIsInstance<PhotoInput.Staged>().map(::stagingPath)
        val previousHashes = photosByOrder.keys
            .flatMap { orderId -> queries.selectPhotosOf(orderId).executeAsList() }
            .map { it.sha256 }
        val storedPhotos = photosByOrder.flatMap { (orderId, inputs) ->
            inputs.filterIsInstance<PhotoInput.Stored>().map { storedPhoto(orderId, it.sha256) }
        }.associateBy { it.sha256 }

        val placements = mutableListOf<Placement>()
        val result: T = try {
            val photos = photosByOrder.mapValues { (_, inputs) ->
                inputs.map { input ->
                    when (input) {
                        is PhotoInput.Stored -> storedPhotos.getValue(input.sha256)
                        is PhotoInput.Staged -> place(stagingPaths.getValue(input)).also(placements::add).photo
                    }
                }
            }
            if (placements.any { it.isMoved }) synchronizeToStorage(directory)
            database.transactionWithResult { writeRows(photos) }
        } catch (error: Throwable) {
            placements.asReversed().forEach(::undo)
            throw error
        }
        // 列已經提交，之後的清理不可以讓這次寫入失敗
        (placements.filterNot { it.isMoved }.map { it.stagingPath } + unusedStagingPaths).forEach(::deleteQuietly)
        previousHashes.distinct().filter(::isUnreferenced).forEach { deleteQuietly(path(it)) }
        return result
    }

    /**
     * 照片檔存在而且大小相符
     *
     * @param verifiesContent 是否另外重算檔案的雜湊
     */
    fun isStored(photo: PhotoRef, verifiesContent: Boolean): Boolean {
        val path = path(photo.sha256)
        if (byteCount(path) != photo.byteCount) return false
        return !verifiesContent || readPhoto(path) == photo
    }

    /** 刪除沒有列引用的舊檔案與沒有用到的舊暫存檔 */
    fun cleanUp(now: Instant) {
        val referencedHashes = queries.selectPhotoHashes().executeAsList().toSet()
        deleteOldFiles(directory, now - UNREFERENCED_FILE_LIFETIME) { name ->
            hashPattern.matches(name) && name !in referencedHashes
        }
        deleteOldFiles(stagingDirectory, now - STAGING_FILE_LIFETIME) { true }
    }

    private fun deleteOldFiles(directory: Path, deadline: Instant, isRemovable: (String) -> Boolean) {
        SystemFileSystem.list(directory)
            .filter { isRemovable(it.name) && lastModified(it) < deadline }
            .forEach(::deleteQuietly)
    }

    /** 確定沒有列引用 [sha256]；查不到時當作仍有引用，檔案留給 [cleanUp] */
    private fun isUnreferenced(sha256: String): Boolean = try {
        hashPattern.matches(sha256) && queries.countPhotoReferences(sha256).executeAsOne() == 0L
    } catch (_: Exception) {
        false
    }

    /** 暫存檔的路徑；不是直接放在暫存目錄的檔案時失敗，交出已保存的照片時才不會刪掉正本 */
    private fun stagingPath(staged: PhotoInput.Staged): Path {
        val path = Path(staged.path)
        require(path.parent == stagingDirectory) { "照片的暫存檔不在暫存目錄" }
        return path
    }

    /** 沿用的照片；檔案不在或大小和紀錄不符時失敗 */
    private fun storedPhoto(orderId: String, sha256: String): PhotoRef {
        val byteCount = queries.selectPhotoByteCount(sha256).executeAsOneOrNull() ?: byteCount(path(sha256))
        val photo = byteCount?.let { PhotoRef(sha256, it) }
        if (photo == null || !isStored(photo, verifiesContent = false)) throw corruption(orderId, sha256)
        return photo
    }

    /** 讓暫存檔的內容出現在照片目錄；已有相同的照片時不動任何檔案 */
    private fun place(stagingPath: Path, verifiesExisting: Boolean = false): Placement {
        val photo = readPhoto(stagingPath)
        if (isStored(photo, verifiesExisting)) return Placement(photo, stagingPath, isMoved = false)
        move(stagingPath, path(photo.sha256))
        return Placement(photo, stagingPath, isMoved = true)
    }

    /** 把已搬走的暫存檔放回原處，呼叫端才能以同一個路徑再試一次；放不回去時留給 [cleanUp] */
    private fun undo(placement: Placement) {
        if (!placement.isMoved) return
        try {
            SystemFileSystem.atomicMove(path(placement.photo.sha256), placement.stagingPath)
        } catch (_: Exception) {
        }
    }

    private fun move(stagingPath: Path, target: Path) {
        synchronizeToStorage(stagingPath)
        SystemFileSystem.atomicMove(stagingPath, target)
    }

    /** 刪不掉的檔案留給 [cleanUp]；資料已經寫入，不能因此回報失敗 */
    private fun deleteQuietly(path: Path) {
        try {
            SystemFileSystem.delete(path, mustExist = false)
        } catch (_: Exception) {
        }
    }

    private fun path(sha256: String) = Path(directory, sha256)

    private fun byteCount(path: Path): Long? =
        SystemFileSystem.metadataOrNull(path)?.takeIf { it.isRegularFile }?.size

    /** 分段讀取檔案，算出雜湊與大小；照片不會整張放進記憶體 */
    private fun readPhoto(path: Path): PhotoRef {
        val sha256 = startSha256()
        val buffer = ByteArray(READ_BUFFER_SIZE)
        var byteCount = 0L
        SystemFileSystem.source(path).buffered().use { source ->
            while (true) {
                val count = source.readAtMostTo(buffer)
                if (count == -1) break
                sha256.update(buffer, count)
                byteCount += count
            }
        }
        return PhotoRef(sha256.finish().toHexString(), byteCount)
    }

    private fun corruption(orderId: String, sha256: String) =
        PersistenceFailureException(PersistenceFailure.PhotoCorruption(orderId, sha256))

    /**
     * 一張新照片的處理結果
     *
     * @property isMoved 暫存檔是否已搬進照片目錄；`false` 代表已有相同的照片，暫存檔還在原處
     */
    private class Placement(val photo: PhotoRef, val stagingPath: Path, val isMoved: Boolean)

    private companion object {

        const val READ_BUFFER_SIZE = 64 * 1024

        /** 剛放好、列還沒提交就中斷的檔案，保留這段時間才清掉 */
        val UNREFERENCED_FILE_LIFETIME: Duration = 7.days

        val STAGING_FILE_LIFETIME: Duration = 1.days

        /** 照片檔的檔名；不符合的不是這裡建立的檔案，不刪除 */
        val hashPattern = Regex("[0-9a-f]{64}")
    }
}
