package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 [PhotoNormalizationSpec] 的數值 */
class PhotoNormalizationSpecTest {

    /** 驗證最長邊與壓縮品質和 iOS 存進帳本的照片一致 */
    @Test
    fun values_讀取正規化規格_最長邊與品質沿用iOS的數值() {
        // Given
        val spec = PhotoNormalizationSpec

        // When
        val values = spec.maxPixelSize to spec.jpegQuality

        // Then
        assertEquals(1_600 to 0.75, values)
    }
}
