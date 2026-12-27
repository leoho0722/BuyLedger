package com.leoho.buyledger.shared.data

import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.files.SystemTemporaryDirectory
import kotlinx.io.readByteArray

/** 每個測試各自的暫存目錄，資料庫與照片都在裡面 */
@OptIn(ExperimentalUuidApi::class)
internal class TemporaryLedger {

    /** 測試專用的暫存根目錄，位於系統暫存目錄下，名稱帶有隨機的 UUID */
    private val root = Path(SystemTemporaryDirectory, "ledger-${Uuid.random()}")

    /** 預設的 [LedgerStorageLocation]，資料庫目錄是 `ledger`，照片目錄是 `ledger-photos` */
    val location = location("ledger")

    /**
     * 同一個暫存目錄下的另一個位置；目錄還不存在
     *
     * @param name 位置的名稱，資料庫目錄就是這個名稱，照片目錄是它加上 `-photos`
     * @return 資料庫與照片目錄都在暫存目錄下的 [LedgerStorageLocation]
     */
    fun location(name: String) = LedgerStorageLocation(
        databaseDirectory = Path(root, name).toString(),
        photosDirectory = Path(root, "$name-photos").toString(),
    )

    /**
     * 照片目錄在資料庫目錄裡的位置，和 App 的配置相同；目錄還不存在
     *
     * @param path 資料庫目錄在暫存目錄下的相對路徑
     * @return 照片目錄是資料庫目錄下的 `OrderPhotos` 的 [LedgerStorageLocation]
     */
    fun nestedLocation(path: String): LedgerStorageLocation {
        val databaseDirectory = Path(root, path).toString()
        return LedgerStorageLocation(databaseDirectory, photosDirectory = "$databaseDirectory/OrderPhotos")
    }

    /** 刪除暫存目錄 */
    fun delete() {
        deleteRecursively(root)
    }

    /**
     * 遞迴刪除 [path]，目錄會先刪除底下的內容；路徑不存在時不做任何事
     *
     * @param path 要刪除的檔案或目錄
     */
    private fun deleteRecursively(path: Path) {
        val metadata = SystemFileSystem.metadataOrNull(path) ?: return
        if (metadata.isDirectory) SystemFileSystem.list(path).forEach(::deleteRecursively)
        SystemFileSystem.delete(path)
    }
}

/**
 * 讀取整個檔案
 *
 * @param path 檔案的路徑
 * @return 檔案的全部位元組
 */
internal fun readFile(path: String): ByteArray =
    SystemFileSystem.source(Path(path)).buffered().use { it.readByteArray() }

/**
 * 寫入整個檔案，目錄不存在時建立
 *
 * @param path 檔案的路徑
 * @param bytes 要寫入的內容
 */
internal fun writeFile(path: String, bytes: ByteArray) {
    val target = Path(path)
    target.parent?.let(SystemFileSystem::createDirectories)
    SystemFileSystem.sink(target).buffered().use { it.write(bytes) }
}

/**
 * 檢查路徑是否存在
 *
 * @param path 要檢查的路徑
 * @return 路徑存在時為 `true`
 */
internal fun fileExists(path: String): Boolean = SystemFileSystem.exists(Path(path))
