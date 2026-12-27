package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.startSha256
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/**
 * 一個照片目錄裡的檔案，以內容的雜湊命名；只讀取檔案，不用到資料庫，寫入與刪除由 [PhotoFiles] 負責
 *
 * @param photosDirectory 照片目錄的路徑
 */
internal class PhotoDirectory(photosDirectory: String) {

    /** 照片目錄的路徑 */
    val root = Path(photosDirectory)

    /**
     * 照片檔的路徑，檔名就是雜湊
     *
     * @param sha256 照片的雜湊
     * @return [root] 底下的路徑，不論檔案是否存在
     */
    fun path(sha256: String) = Path(root, sha256)

    /**
     * 檢查照片檔是否完好
     *
     * @param photo 要檢查的照片，雜湊決定檔案路徑
     * @param verifiesContent 是否另外重算檔案的雜湊
     * @return 檔案存在而且大小相符；[verifiesContent] 為 `true` 時雜湊也要相符
     * @throws kotlinx.io.IOException 重算雜湊時讀不出檔案
     */
    fun isStored(photo: PhotoRef, verifiesContent: Boolean): Boolean {
        val path = path(photo.sha256)
        if (byteCount(path) != photo.byteCount) return false
        return !verifiesContent || readPhoto(path) == photo
    }

    /**
     * 檢查目錄裡有沒有照片檔
     *
     * @return 有任何照片檔時為 `true`；目錄不存在，或只有子目錄裡的暫存檔時為 `false`
     * @throws kotlinx.io.IOException 讀不到目錄時
     */
    fun hasPhotos(): Boolean =
        SystemFileSystem.exists(root) && SystemFileSystem.list(root).any { byteCount(it) != null }

    /**
     * 讀取檔案的大小
     *
     * @param path 檔案路徑
     * @return 大小 (位元組)；不存在或不是一般檔案時為 `null`
     */
    fun byteCount(path: Path): Long? =
        SystemFileSystem.metadataOrNull(path)?.takeIf { it.isRegularFile }?.size

    /**
     * 分段讀取檔案，照片不會整張放進記憶體
     *
     * @param path 要讀取的檔案
     * @return 由檔案內容算出的雜湊 (小寫十六進位) 與大小
     * @throws kotlinx.io.IOException 檔案不存在或讀不出來時
     */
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

    /** 讀檔的設定 */
    private companion object {

        /** 分段讀檔的緩衝區大小 (位元組) */
        const val READ_BUFFER_SIZE = 64 * 1024
    }
}
