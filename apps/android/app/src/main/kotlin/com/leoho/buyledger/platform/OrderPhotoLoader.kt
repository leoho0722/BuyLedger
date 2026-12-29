package com.leoho.buyledger.platform

import android.graphics.ImageDecoder
import android.util.Log
import android.util.Size
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.withContext
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.security.MessageDigest
import kotlin.math.roundToInt

/** 訂單照片的檔案 */
sealed interface OrderPhotoReference {

    /**
     * 已經存進帳本的照片
     *
     * @property sha256 照片內容的雜湊，也是檔名
     */
    data class Saved(val sha256: String) : OrderPhotoReference

    /**
     * 新挑選、還沒存進帳本的照片
     *
     * @property path 暫存檔的完整路徑
     */
    data class Staged(val path: String) : OrderPhotoReference
}

/**
 * 讀取訂單照片並縮小成畫面需要的大小
 *
 * @property photosDirectory 已存照片的目錄
 * @property ioDispatcher 讀檔與解碼使用的派送器
 */
class OrderPhotoLoader(private val photosDirectory: File, private val ioDispatcher: CoroutineDispatcher) {

    /**
     * 讀取一張照片；原圖比較小時不放大
     *
     * @param photo 要讀的照片
     * @param maxPixelSize 最長邊的像素上限
     * @return 方向正確的照片；檔案不在、內容和紀錄不符或不能解碼時為 `null`
     */
    suspend fun load(photo: OrderPhotoReference, maxPixelSize: Int): ImageBitmap? = withContext(ioDispatcher) {
        try {
            val source = when (photo) {
                is OrderPhotoReference.Saved -> verifiedSource(photo.sha256)
                is OrderPhotoReference.Staged -> ImageDecoder.createSource(File(photo.path))
            }
            source?.let { decode(it, maxPixelSize) }
        } catch (exception: IOException) {
            // 例外的訊息帶有檔案路徑，只記錄類別
            Log.w(TAG, "訂單照片無法顯示：${exception::class.java.simpleName}")
            null
        }
    }

    /**
     * 讀出已存的照片並核對內容
     *
     * @param sha256 帳本記錄的雜湊
     * @return 內容和紀錄相同的來源；不符時為 `null`
     * @throws IOException 檔案不在或讀不到
     */
    private fun verifiedSource(sha256: String): ImageDecoder.Source? {
        val content = File(photosDirectory, sha256).readBytes()
        val digest = MessageDigest.getInstance("SHA-256").digest(content)
        if (digest.toHexString() != sha256) {
            Log.w(TAG, "訂單照片的內容和紀錄不符")
            return null
        }
        return ImageDecoder.createSource(ByteBuffer.wrap(content))
    }

    /**
     * 解碼並縮小
     *
     * @param source 照片的來源
     * @param maxPixelSize 最長邊的像素上限
     * @return 解碼後的照片
     * @throws IOException 內容不能解碼
     */
    private fun decode(source: ImageDecoder.Source, maxPixelSize: Int): ImageBitmap = ImageDecoder
        .decodeBitmap(source) { decoder, info, _ ->
            decoder.limitLongestSide(info.size, maxPixelSize)
        }.asImageBitmap()

    /** 記錄使用的常數 */
    private companion object {

        /** 系統 log 的標籤 */
        const val TAG = "OrderPhotoLoader"
    }
}

/**
 * 限制解碼後的最長邊；原圖沒有超過時維持原本的大小
 *
 * [ImageDecoder] 回報的大小與解碼的結果都已經套用照片的方向
 *
 * @receiver 正在解碼的照片
 * @param size 原圖的大小
 * @param maxPixelSize 最長邊的像素上限
 */
internal fun ImageDecoder.limitLongestSide(size: Size, maxPixelSize: Int) {
    val target = scaledPhotoSize(size.width, size.height, maxPixelSize) ?: return
    setTargetSize(target.first, target.second)
}

/**
 * 計算縮小後的大小，長寬比不變
 *
 * @param width 原圖的寬
 * @param height 原圖的高
 * @param maxPixelSize 最長邊的像素上限
 * @return 縮小後的寬與高，每一邊至少 1；原圖沒有超過上限時為 `null`
 */
internal fun scaledPhotoSize(
    width: Int,
    height: Int,
    maxPixelSize: Int,
): Pair<Int, Int>? {
    val longestSide = maxOf(width, height)
    if (longestSide <= maxPixelSize) return null
    val scale = maxPixelSize.toDouble() / longestSide
    return (width * scale).roundToInt().coerceAtLeast(1) to (height * scale).roundToInt().coerceAtLeast(1)
}
