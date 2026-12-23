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

    private val root = Path(SystemTemporaryDirectory, "ledger-${Uuid.random()}")

    val location = location("ledger")

    /** 同一個暫存目錄下的另一個位置；目錄還不存在 */
    fun location(name: String) = LedgerStorageLocation(
        databaseDirectory = Path(root, name).toString(),
        photosDirectory = Path(root, "$name-photos").toString(),
    )

    /** 刪除暫存目錄 */
    fun delete() {
        deleteRecursively(root)
    }

    private fun deleteRecursively(path: Path) {
        val metadata = SystemFileSystem.metadataOrNull(path) ?: return
        if (metadata.isDirectory) SystemFileSystem.list(path).forEach(::deleteRecursively)
        SystemFileSystem.delete(path)
    }
}

/** 讀取整個檔案 */
internal fun readFile(path: String): ByteArray =
    SystemFileSystem.source(Path(path)).buffered().use { it.readByteArray() }

/** 寫入整個檔案，目錄不存在時建立 */
internal fun writeFile(path: String, bytes: ByteArray) {
    val target = Path(path)
    target.parent?.let(SystemFileSystem::createDirectories)
    SystemFileSystem.sink(target).buffered().use { it.write(bytes) }
}

internal fun fileExists(path: String): Boolean = SystemFileSystem.exists(Path(path))
