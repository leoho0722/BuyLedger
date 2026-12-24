package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.PersistenceResult

/**
 * 不經訂單直接處理照片檔，供匯入與修復使用；訂單的照片由訂單的 repository 寫入
 *
 * 暫存檔是平台寫在 [com.leoho.buyledger.shared.data.LedgerStorageLocation.photoStagingDirectory] 的檔案，
 * 成功後會被移走；在其他位置的檔案一律失敗
 *
 * @property handle 共用資料庫連線的擁有者，照片檔的操作也在它的獨占操作內執行
 */
public class PhotoStore(private val handle: DatabaseHandle) {

    /**
     * 把暫存檔放進照片目錄；還沒有訂單引用它，要在清理之前寫入引用它的訂單
     *
     * @param stagingPath 暫存檔的路徑
     * @param verifiesExisting 已有相同雜湊的檔案時重算它的雜湊，內容毀損就以暫存檔取代；`false` 時只比對大小
     * @return 成功時是這張照片的雜湊與大小；資料庫沒有開啟或放不進照片目錄時是失敗原因
     */
    public suspend fun adopt(stagingPath: String, verifiesExisting: Boolean): PersistenceResult<PhotoRef> =
        handle.writePhotos { _, photos -> photos.adopt(PhotoInput.Staged(stagingPath), verifiesExisting) }

    /**
     * 以暫存檔補回遺失或毀損的照片
     *
     * @param sha256 要補回的照片的雜湊
     * @param stagingPath 內容是這張照片的暫存檔路徑
     * @return 成功或失敗原因；暫存檔的內容不是 [sha256] 時失敗，不動既有的檔案
     */
    public suspend fun restore(sha256: String, stagingPath: String): PersistenceResult<Unit> =
        handle.writePhotos { _, photos -> photos.restore(sha256, PhotoInput.Staged(stagingPath)) }
}
