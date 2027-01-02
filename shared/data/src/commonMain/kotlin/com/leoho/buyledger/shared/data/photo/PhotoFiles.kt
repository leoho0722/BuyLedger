package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceFailureException
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlin.time.Duration
import kotlin.time.Duration.Companion.days
import kotlin.time.Instant

/**
 * 一個照片目錄的檔案，以內容的雜湊命名，相同的照片只存一份
 *
 * 檔案和資料庫的列不在同一個交易，所以一律先放檔案再寫列、先提交列再刪檔案：
 * 中途停止或斷電只會留下沒有人引用的檔案，由 [cleanUp] 清掉，不會產生指向不存在檔案的列。
 * 從不含照片的備份還原之後，列指向的檔案可能不在：照樣保留這些列，只有讀取檔案時才失敗。
 * 只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用，放檔案到刪檔案之間才不會插入其他寫入
 *
 * @param location 照片目錄與暫存目錄的位置
 * @property database 照片的列所在的資料庫
 */
internal class PhotoFiles(location: LedgerStorageLocation, private val database: LedgerDatabase) {

    /** 這個照片目錄的讀取，可以在獨占操作之外使用 */
    val directory = PhotoDirectory(location.photosDirectory)

    /** 平台放暫存檔的目錄 */
    private val stagingDirectory = Path(location.photoStagingDirectory)

    /** 訂單與照片列的查詢 */
    private val queries = database.ledgerOrderQueries

    /**
     * 把暫存檔放進照片目錄，已有相同的照片時刪除暫存檔
     *
     * @param staged 平台寫好的暫存檔
     * @param verifiesExisting 已有相同雜湊的檔案時重算它的雜湊，內容毀損就以暫存檔取代；`false` 時只比對大小
     * @return 這張照片的雜湊與大小
     * @throws IllegalArgumentException 暫存檔不是直接放在暫存目錄時
     * @throws kotlinx.io.IOException 照片檔讀寫或同步失敗時；已搬走的暫存檔會盡量放回原處
     */
    fun adopt(staged: PhotoInput.Staged, verifiesExisting: Boolean): PhotoRef {
        val placement = place(stagingPath(staged), verifiesExisting)
        if (!placement.isMoved) {
            deleteQuietly(placement.stagingPath)
            return placement.photo
        }
        try {
            synchronizeToStorage(directory.root)
        } catch (error: Exception) {
            undo(placement)
            throw error
        }
        return placement.photo
    }

    /**
     * 以暫存檔補回遺失或毀損的照片
     *
     * @param sha256 要補回的照片的雜湊
     * @param staged 內容是這張照片的暫存檔
     * @throws IllegalArgumentException 暫存檔不是直接放在暫存目錄時
     * @throws PersistenceFailureException 暫存檔的內容不是 [sha256] 時，這時不動既有的檔案
     * @throws kotlinx.io.IOException 照片檔讀寫或同步失敗時；目錄同步失敗時暫存檔已經搬走，不會放回原處
     */
    fun restore(sha256: String, staged: PhotoInput.Staged) {
        val stagingPath = stagingPath(staged)
        if (directory.readPhoto(stagingPath).sha256 != sha256) {
            throw PersistenceFailureException(PersistenceFailure.PhotoContentMismatch(sha256))
        }
        move(stagingPath, directory.path(sha256))
        synchronizeToStorage(directory.root)
    }

    /**
     * 一筆訂單的照片檔；只比對檔案大小，不重算雜湊
     *
     * @param orderId 訂單編號，只用在失敗原因
     * @param photos 這筆訂單的照片
     * @return 照片檔的雜湊、大小與路徑，依 [photos] 的順序
     * @throws PersistenceFailureException 有任何一張不在或大小不符時，不回傳其餘的照片
     */
    fun files(orderId: String, photos: List<PhotoRef>): List<PhotoFile> = photos.map { photo ->
        if (!directory.isStored(photo, verifiesContent = false)) throw corruption(orderId, photo.sha256)
        file(photo)
    }

    /**
     * 標出一張照片的檔案在不在；只比對檔案大小，不重算雜湊
     *
     * @param photo 照片的雜湊與大小
     * @return 照片與檔案路徑，檔案不在或大小不符時標記為遺失
     */
    fun marked(photo: PhotoRef): OrderPhotoFile {
        val isStored = directory.isStored(photo, verifiesContent = false)
        return OrderPhotoFile(photo, path = if (isStored) directory.path(photo.sha256).toString() else null)
    }

    /**
     * 一張照片的檔案，不檢查檔案是否還在
     *
     * @param photo 照片的雜湊與大小
     * @return 照片檔的雜湊、大小與路徑
     */
    fun file(photo: PhotoRef): PhotoFile =
        PhotoFile(photo.sha256, photo.byteCount, directory.path(photo.sha256).toString())

    /**
     * 寫入會改變照片的列，並讓照片檔保持一致
     *
     * @param T [writeRows] 的結果型別
     * @param photosByOrder 每筆要改變照片的訂單，以及它之後的照片；刪除訂單時是空清單
     * @param unusedPhotos 這次交出但不會用到的照片，寫入成功後刪除其中的暫存檔
     * @param writeRows 在一個交易內寫入列，參數是各訂單照片的雜湊與大小
     * @return [writeRows] 的回傳值
     * @throws IllegalArgumentException 任何暫存檔不是直接放在暫存目錄時，這時沒有動到任何檔案
     * @throws PersistenceFailureException 沿用的照片沒有任何列引用，檔案也不在時
     * @throws Throwable 放置照片檔或 [writeRows] 失敗時原樣丟出，已搬走的暫存檔會盡量放回原處
     */
    fun <T> write(
        photosByOrder: Map<String, List<PhotoInput>>,
        unusedPhotos: List<PhotoInput> = emptyList(),
        writeRows: (Map<String, List<PhotoRef>>) -> T,
    ): T {
        // 動到任何檔案之前，先確認全部暫存檔的路徑
        val stagingPaths = photosByOrder.values
            .flatten()
            .filterIsInstance<PhotoInput.Staged>()
            .associateWith(::stagingPath)
        val unusedStagingPaths = unusedPhotos.filterIsInstance<PhotoInput.Staged>().map(::stagingPath)
        val previousHashes = photosByOrder.keys
            .flatMap { orderId -> queries.selectPhotosOf(orderId).executeAsList() }
            .map { it.sha256 }
        val storedPhotos = photosByOrder
            .flatMap { (orderId, inputs) ->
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
            if (placements.any { it.isMoved }) synchronizeToStorage(directory.root)
            database.transactionWithResult { writeRows(photos) }
        } catch (error: Throwable) {
            placements.asReversed().forEach(::undo)
            throw error
        }
        // 列已經提交，之後的清理不可以讓這次寫入失敗
        (placements.filterNot { it.isMoved }.map { it.stagingPath } + unusedStagingPaths).forEach(::deleteQuietly)
        previousHashes.distinct().filter(::isUnreferenced).forEach { deleteQuietly(directory.path(it)) }
        return result
    }

    /**
     * 刪除沒有列引用的舊檔案與沒有用到的舊暫存檔
     *
     * 舊的程度看檔案的最後修改時間；照片目錄只刪除檔名是雜湊格式的檔案
     *
     * @param now 目前時間，用來算出保留期限
     * @throws kotlinx.io.IOException 讀不出目錄的內容，或在 iOS 讀不出檔案的時間時
     */
    fun cleanUp(now: Instant) {
        val referencedHashes = queries.selectPhotoHashes().executeAsList().toSet()
        deleteOldFiles(directory.root, now - UNREFERENCED_FILE_LIFETIME) { name ->
            hashPattern.matches(name) && name !in referencedHashes
        }
        deleteOldFiles(stagingDirectory, now - STAGING_FILE_LIFETIME) { true }
    }

    /**
     * 刪除一個目錄裡超過保留期限的檔案
     *
     * @param directory 要清理的目錄
     * @param deadline 最後修改時間早於這個時間的檔案才刪除
     * @param isRemovable 以檔名判斷是否可以刪除
     * @throws kotlinx.io.IOException 讀不出目錄的內容，或在 iOS 讀不出檔案的時間時
     */
    private fun deleteOldFiles(
        directory: Path,
        deadline: Instant,
        isRemovable: (String) -> Boolean,
    ) {
        SystemFileSystem
            .list(directory)
            .filter { isRemovable(it.name) && lastModified(it) < deadline }
            .forEach(::deleteQuietly)
    }

    /**
     * 查詢是否可以確定沒有列引用 [sha256]
     *
     * @param sha256 照片的雜湊
     * @return 確定沒有引用時為 `true`；查不到時當作仍有引用，檔案留給 [cleanUp]。不是雜湊格式時也是 `false`
     */
    private fun isUnreferenced(sha256: String): Boolean = try {
        hashPattern.matches(sha256) && queries.countPhotoReferences(sha256).executeAsOne() == 0L
    } catch (_: Exception) {
        false
    }

    /**
     * 檢查並取得暫存檔的路徑
     *
     * 只接受直接放在暫存目錄的檔案，交出已保存的照片時才不會刪掉正本
     *
     * @param staged 平台交出的暫存檔
     * @return 暫存檔的路徑
     * @throws IllegalArgumentException 不是直接放在暫存目錄的檔案時
     */
    private fun stagingPath(staged: PhotoInput.Staged): Path {
        val path = Path(staged.path)
        require(path.parent == stagingDirectory) { "照片的暫存檔不在暫存目錄" }
        return path
    }

    /**
     * 沿用的照片
     *
     * 有列引用時沿用列裡的大小，不檢查檔案；沒有列引用時檔案要存在，大小取自檔案
     *
     * @param orderId 訂單編號，只用在失敗原因
     * @param sha256 照片的雜湊
     * @return 照片的雜湊與大小
     * @throws PersistenceFailureException 沒有列引用，檔案也不在時
     */
    private fun storedPhoto(orderId: String, sha256: String): PhotoRef {
        val byteCount = queries.selectPhotoByteCount(sha256).executeAsOneOrNull()
            ?: directory.byteCount(directory.path(sha256))
            ?: throw corruption(orderId, sha256)
        return PhotoRef(sha256, byteCount)
    }

    /**
     * 讓暫存檔的內容出現在照片目錄；已有相同的照片時不動任何檔案
     *
     * @param stagingPath 暫存檔的路徑
     * @param verifiesExisting 已有相同雜湊的檔案時是否重算它的雜湊
     * @return 照片的雜湊與大小，以及暫存檔是否已搬走
     * @throws kotlinx.io.IOException 讀不出暫存檔或要重算的既有照片，或搬不到照片目錄時
     */
    private fun place(stagingPath: Path, verifiesExisting: Boolean = false): Placement {
        val photo = directory.readPhoto(stagingPath)
        if (directory.isStored(photo, verifiesExisting)) return Placement(photo, stagingPath, isMoved = false)
        move(stagingPath, directory.path(photo.sha256))
        return Placement(photo, stagingPath, isMoved = true)
    }

    /**
     * 把已搬走的暫存檔放回原處，呼叫端才能以同一個路徑再試一次；放不回去時留給 [cleanUp]
     *
     * @param placement 要復原的處理結果；沒有搬過檔案時不做事
     */
    private fun undo(placement: Placement) {
        if (!placement.isMoved) return
        try {
            SystemFileSystem.atomicMove(directory.path(placement.photo.sha256), placement.stagingPath)
        } catch (_: Exception) {
        }
    }

    /**
     * 先讓暫存檔的內容寫進儲存裝置，再搬到目標路徑
     *
     * @param stagingPath 暫存檔的路徑
     * @param target 照片目錄裡的目標路徑，已有檔案時取代它
     * @throws kotlinx.io.IOException 無法寫進儲存裝置或搬移失敗時
     */
    private fun move(stagingPath: Path, target: Path) {
        synchronizeToStorage(stagingPath)
        SystemFileSystem.atomicMove(stagingPath, target)
    }

    /**
     * 建立照片毀損的例外
     *
     * @param orderId 引用照片的訂單編號
     * @param sha256 照片的雜湊
     * @return 原因是 [PersistenceFailure.PhotoCorruption] 的例外，由呼叫端丟出
     */
    private fun corruption(orderId: String, sha256: String) =
        PersistenceFailureException(PersistenceFailure.PhotoCorruption(orderId, sha256))

    /**
     * 一張新照片的處理結果
     *
     * @property photo 照片的雜湊與大小
     * @property stagingPath 暫存檔原本的路徑
     * @property isMoved 暫存檔是否已搬進照片目錄；`false` 代表已有相同的照片，暫存檔還在原處
     */
    private class Placement(
        val photo: PhotoRef,
        val stagingPath: Path,
        val isMoved: Boolean,
    )

    /** 保留期限與檔名格式 */
    private companion object {

        /** 剛放好、列還沒提交就中斷的檔案，保留這段時間才清掉 */
        val UNREFERENCED_FILE_LIFETIME: Duration = 7.days

        /** 暫存檔從最後修改起保留這段時間才清掉 */
        val STAGING_FILE_LIFETIME: Duration = 1.days

        /** 照片檔的檔名；不符合的不是這裡建立的檔案，不刪除 */
        val hashPattern = Regex("[0-9a-f]{64}")
    }
}

/**
 * 刪不掉的檔案留給 [PhotoFiles.cleanUp]，不回報失敗
 *
 * @param path 要刪除的檔案，不存在時不做事
 */
internal fun deleteQuietly(path: Path) {
    try {
        SystemFileSystem.delete(path, mustExist = false)
    } catch (_: Exception) {
    }
}
