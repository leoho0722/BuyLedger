package com.leoho.buyledger.ui.designsystem

import androidx.compose.ui.geometry.Offset
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試照片的縮放與位移，規則和 iOS 相同 */
class PhotoZoomTest {

    /** 驗證點兩下在一倍與兩倍之間切換，回到一倍時清除位移 */
    @Test
    fun toggled_連續點兩次兩下_放大後回到原本的樣子() {
        // When
        val zoomedIn = PhotoZoom().toggled()
        val zoomedOut = zoomedIn.transformed(zoomChange = 1f, panChange = Offset(20f, 10f)).toggled()

        // Then
        assertEquals(PhotoZoom(scale = 2f), zoomedIn)
        assertEquals(PhotoZoom(), zoomedOut)
    }

    /** 驗證只有放大時可以平移 */
    @Test
    fun transformed_拖曳_放大時才平移() {
        // When
        val original = PhotoZoom().transformed(zoomChange = 1f, panChange = Offset(20f, 10f))
        val zoomedIn = PhotoZoom(scale = 2f, offset = Offset(5f, 5f)).transformed(1f, Offset(20f, 10f))

        // Then
        assertEquals(Offset.Zero, original.offset)
        assertEquals(Offset(25f, 15f), zoomedIn.offset)
    }

    /** 驗證手勢進行中可以超出範圍，結束後回到一到四倍 */
    @Test
    fun settled_手勢超出範圍_回到一到四倍() {
        // When
        val enlarged = PhotoZoom(scale = 3f, offset = Offset(5f, 5f)).transformed(2f, Offset.Zero)
        val reduced = PhotoZoom(scale = 2f, offset = Offset(5f, 5f)).transformed(0.25f, Offset.Zero)

        // Then
        assertEquals(6f, enlarged.scale)
        assertEquals(PhotoZoom(scale = 4f, offset = Offset(5f, 5f)), enlarged.settled())
        assertEquals(0.5f, reduced.scale)
        assertEquals(PhotoZoom(), reduced.settled())
    }

    /** 驗證剛好一倍時不算放大，可以換頁 */
    @Test
    fun isZoomedIn_一倍與超過一倍_只有超過時是放大() {
        // When／Then
        assertFalse(PhotoZoom(scale = 1f).isZoomedIn)
        assertTrue(PhotoZoom(scale = 1.01f).isZoomedIn)
    }
}
