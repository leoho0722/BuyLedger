package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.startSha256
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 一個照片目錄裡的檔案，以內容的雜湊命名；只讀取檔案，不用到資料庫，寫入與刪除由 [PhotoFiles] 負責 */
internal class PhotoDirectory(photosDirectory: String) {

    /** 照片目錄的路徑 */
    val root = Path(photosDirectory)

    /** 雜湊是 [sha256] 的照片檔的路徑 */
    fun path(sha256: String) = Path(root, sha256)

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

    /** 檔案的大小；不存在或不是一般檔案時為 `null` */
    fun byteCount(path: Path): Long? =
        SystemFileSystem.metadataOrNull(path)?.takeIf { it.isRegularFile }?.size

    /** 分段讀取檔案，算出雜湊與大小；照片不會整張放進記憶體 */
    fun readPhoto(path: Path): PhotoRef {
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

    private companion object {

        const val READ_BUFFER_SIZE = 64 * 1024
    }
}
