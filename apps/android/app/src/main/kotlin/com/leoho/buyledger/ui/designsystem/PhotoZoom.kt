package com.leoho.buyledger.ui.designsystem

import androidx.compose.ui.geometry.Offset

/**
 * 檢視照片時的縮放與位移，規則和 iOS 相同
 *
 * @property scale 倍率，手勢進行中可以暫時超出 1 到 4 倍
 * @property offset 放大後的位移 (像素)
 */
internal data class PhotoZoom(val scale: Float = MIN_SCALE, val offset: Offset = Offset.Zero) {

    /** 是否已經放大；放大時拖曳是平移，不是換頁 */
    val isZoomedIn: Boolean
        get() = scale > MIN_SCALE

    /**
     * 點兩下照片
     *
     * @return 沒有放大時是兩倍，放大時回到原本的大小
     */
    fun toggled(): PhotoZoom = if (isZoomedIn) PhotoZoom() else PhotoZoom(DOUBLE_TAP_SCALE)

    /**
     * 手勢進行中的變化
     *
     * @param zoomChange 倍率相對於前一次的變化
     * @param panChange 相對於前一次的位移，沒有放大時忽略
     * @return 變化後的縮放與位移
     */
    fun transformed(zoomChange: Float, panChange: Offset): PhotoZoom {
        val zoomed = copy(scale = scale * zoomChange)
        return if (zoomed.isZoomedIn) zoomed.copy(offset = offset + panChange) else zoomed
    }

    /**
     * 手勢結束
     *
     * @return 倍率回到 1 到 4 倍之間；沒有放大時也清除位移
     */
    fun settled(): PhotoZoom = if (isZoomedIn) copy(scale = scale.coerceAtMost(MAX_SCALE)) else PhotoZoom()

    /** 倍率的範圍 */
    companion object {

        /** 完整顯示照片的倍率 */
        const val MIN_SCALE = 1f

        /** 點兩下放大到的倍率 */
        const val DOUBLE_TAP_SCALE = 2f

        /** 手勢可以放大到的倍率 */
        const val MAX_SCALE = 4f
    }
}
