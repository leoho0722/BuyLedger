package com.leoho.buyledger.platform

import android.content.ContentResolver
import android.graphics.Bitmap
import android.graphics.BlendMode
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.PixelFormat
import android.net.Uri
import android.util.Log
import com.leoho.buyledger.shared.capabilities.PhotoNormalizationSpec
import com.leoho.buyledger.shared.presentation.orderedit.OrderPickedPhoto
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import java.io.File
import java.io.IOException
import kotlin.math.roundToInt

/**
 * 一批照片的匯入結果
 *
 * @property photos 寫好的暫存檔，依挑選的順序
 * @property failedCount 讀不到或不能解碼的張數
 */
data class PhotoImportResult(val photos: List<OrderPickedPhoto>, val failedCount: Int)

/**
 * 把挑選的照片正規化後寫進暫存目錄，存檔時由共用模組移走
 *
 * @property stagingDirectory 共用模組指定的暫存目錄；開啟帳本之後才存在
 * @property contentResolver 讀取挑選的照片
 * @property makeId 產生照片的識別碼
 * @property ioDispatcher 讀檔、解碼與寫檔使用的派送器
 */
class StagedPhotoWriter(
    private val stagingDirectory: File,
    private val contentResolver: ContentResolver,
    private val makeId: () -> String,
    private val ioDispatcher: CoroutineDispatcher,
) {

    /**
     * 依序處理一批照片，其中一張失敗不影響其他張
     *
     * 中途取消時刪除這一批已經寫好的檔案，因為沒有人會收到它們的路徑
     *
     * @param uris 使用者挑選的照片
     * @return 寫好的暫存檔與失敗的張數
     */
    suspend fun stage(uris: List<Uri>): PhotoImportResult {
        val photos = mutableListOf<OrderPickedPhoto>()
        try {
            return withContext(ioDispatcher) {
                for (uri in uris) {
                    ensureActive()
                    write(uri)?.let(photos::add)
                }
                PhotoImportResult(photos.toList(), failedCount = uris.size - photos.size)
            }
        } catch (exception: CancellationException) {
            // 全部寫完之後才取消時，回傳值一樣不會送到呼叫端
            withContext(NonCancellable) { discard(photos.map { it.path }) }
            throw exception
        }
    }

    /**
     * 刪除不會存進帳本的暫存檔；不是直接放在暫存目錄的路徑不處理，已存的照片不會被刪除
     *
     * @param paths 暫存檔的完整路徑
     */
    suspend fun discard(paths: List<String>) = withContext(ioDispatcher) {
        for (path in paths) {
            val file = File(path)
            if (file.parentFile != stagingDirectory) {
                Log.w(TAG, "要刪除的照片不在暫存目錄")
            } else if (!file.delete() && file.exists()) {
                // 留下的檔案由啟動清理再刪一次
                Log.w(TAG, "沒有刪除照片的暫存檔")
            }
        }
    }

    /**
     * 正規化一張照片並寫成暫存檔
     *
     * @param uri 使用者挑選的照片
     * @return 寫好的暫存檔；讀不到、不能解碼或寫不進去時為 `null`
     */
    private fun write(uri: Uri): OrderPickedPhoto? {
        val id = makeId()
        val file = File(stagingDirectory, "$id.jpg")
        val partial = File(stagingDirectory, "$id.partial")
        return try {
            val bitmap = decode(uri)
            try {
                compress(bitmap, partial)
            } finally {
                bitmap.recycle()
            }
            if (!partial.renameTo(file)) throw IOException("不能改名")
            OrderPickedPhoto(id = id, path = file.path)
        } catch (exception: IOException) {
            reportFailure(exception)
        } catch (exception: RuntimeException) {
            // 提供照片的 App 可能拋出任何執行期例外，例如授權已經過期的 SecurityException
            reportFailure(exception)
        } finally {
            partial.delete()
        }
    }

    /**
     * 記錄一張照片的失敗
     *
     * @param exception 失敗的原因；訊息可能帶有照片的位置，只記錄類別
     * @return 一律為 `null`，代表沒有寫好的檔案
     */
    private fun reportFailure(exception: Exception): OrderPickedPhoto? {
        Log.w(TAG, "照片匯入失敗：${exception::class.java.simpleName}")
        return null
    }

    /**
     * 解碼並縮小到共用模組規定的大小，透明的部分填成白色
     *
     * @param uri 使用者挑選的照片
     * @return 方向正確而且不透明的照片
     * @throws IOException 讀不到或不能解碼
     */
    private fun decode(uri: Uri): Bitmap =
        ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) { decoder, info, _ ->
            // 只用來壓縮，不需要放在顯示卡的記憶體
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.limitLongestSide(info.size, PhotoNormalizationSpec.maxPixelSize)
            decoder.setPostProcessor { canvas ->
                // JPEG 沒有透明度，不處理時會變成黑色；iOS 存成的 JPEG 是白底
                canvas.drawColor(Color.WHITE, BlendMode.DST_OVER)
                PixelFormat.OPAQUE
            }
        }

    /**
     * 以共用模組規定的品質寫成 JPEG
     *
     * @param bitmap 正規化後的照片
     * @param file 要寫入的檔案
     * @throws IOException 寫不進去
     */
    private fun compress(bitmap: Bitmap, file: File) {
        val quality = (PhotoNormalizationSpec.jpegQuality * PERCENT).roundToInt()
        val isWritten = file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG, quality, it) }
        if (!isWritten) throw IOException("不能壓縮")
    }

    /** 壓縮與記錄使用的常數 */
    private companion object {

        /** 系統 log 的標籤 */
        const val TAG = "StagedPhotoWriter"

        /** 壓縮品質由 0 到 1 換算成 0 到 100 */
        const val PERCENT = 100
    }
}
