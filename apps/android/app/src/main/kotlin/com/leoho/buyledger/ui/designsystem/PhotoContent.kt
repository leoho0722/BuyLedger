package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.graphics.ImageBitmap

/** 一張照片目前可以顯示的內容 */
internal sealed interface PhotoContent {

    /** 還在讀取 */
    data object Loading : PhotoContent

    /**
     * 已經讀到
     *
     * @property image 解碼後的照片
     */
    data class Loaded(val image: ImageBitmap) : PhotoContent

    /** 檔案不在或已經毀損 */
    data object Unavailable : PhotoContent
}

/**
 * 讀取一張照片；換成另一張時重新顯示讀取中，只有大小改變時保留目前的照片直到讀完
 *
 * @param photoKey 識別照片的值
 * @param maxPixelSize 最長邊的像素；還沒量到大小時是 0，這時不讀取
 * @param load 依最長邊的像素讀取照片，讀不到時回傳 `null`
 * @return 目前可以顯示的內容
 */
@Composable
internal fun rememberPhotoContent(
    photoKey: Any,
    maxPixelSize: Int,
    load: suspend (Int) -> ImageBitmap?,
): PhotoContent {
    val currentLoad by rememberUpdatedState(load)
    return key(photoKey) {
        val content by produceState<PhotoContent>(PhotoContent.Loading, maxPixelSize) {
            if (maxPixelSize > 0) {
                value = currentLoad(maxPixelSize)?.let(PhotoContent::Loaded) ?: PhotoContent.Unavailable
            }
        }
        content
    }
}
