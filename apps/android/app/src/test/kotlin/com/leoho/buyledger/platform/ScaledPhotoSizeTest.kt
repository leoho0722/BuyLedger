package com.leoho.buyledger.platform

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試照片縮小後的大小 */
class ScaledPhotoSizeTest {

    /** 驗證最長邊縮到上限，另一邊依比例四捨五入 */
    @Test
    fun scaledPhotoSize_超過上限_最長邊等於上限而且比例不變() {
        // When
        val sizes = listOf(4_000 to 3_000, 3_000 to 4_000, 4_032 to 3_024, 1_601 to 1_000)
            .map { (width, height) -> scaledPhotoSize(width, height, maxPixelSize = 1_600) }

        // Then
        assertEquals(listOf(1_600 to 1_200, 1_200 to 1_600, 1_600 to 1_200, 1_600 to 999), sizes)
    }

    /** 驗證沒有超過上限時不縮放 */
    @Test
    fun scaledPhotoSize_沒有超過上限_不縮放() {
        // Then
        assertNull(scaledPhotoSize(width = 1_600, height = 1_200, maxPixelSize = 1_600))
        assertNull(scaledPhotoSize(width = 1, height = 1, maxPixelSize = 1_600))
    }

    /** 驗證很長的照片縮小後短邊至少是 1 */
    @Test
    fun scaledPhotoSize_長寬差距很大_短邊至少是一() {
        // Then
        assertEquals(1_600 to 1, scaledPhotoSize(width = 16_000, height = 2, maxPixelSize = 1_600))
    }
}
