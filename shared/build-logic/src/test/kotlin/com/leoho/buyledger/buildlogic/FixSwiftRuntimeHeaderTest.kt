package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** Swift Export 執行期標頭檔修正的單元測試 */
class FixSwiftRuntimeHeaderTest {

    /** 驗證兩個建立包裝的方法都補上標註，其他內容不變 */
    @Test
    fun annotateOwnership_缺少標註_兩個方法都補上() {
        // When
        val result = FixSwiftRuntimeHeader.annotateOwnership(header(annotation = ""))

        // Then
        assertEquals(header(annotation = "NS_RETURNS_RETAINED /* KT-90382 */ "), result)
    }

    /** 驗證增量建置再次讀到補過的標頭檔時，內容不變 */
    @Test
    fun annotateOwnership_已經補過_內容不變() {
        // Given
        val annotated = FixSwiftRuntimeHeader.annotateOwnership(header(annotation = ""))

        // When
        val result = FixSwiftRuntimeHeader.annotateOwnership(annotated)

        // Then
        assertEquals(annotated, result)
    }

    // spectra-scenario: swift-export-interop / The Kotlin version already contains the correction
    /** 驗證 Kotlin 自己標註之後建置失敗，提醒刪除這個修正；標註寫在宣告的哪個位置都認得 */
    @Test
    fun annotateOwnership_Kotlin已經標註_失敗() {
        // Given
        val original = header(annotation = "")
        val headers = listOf(
            header(annotation = "NS_RETURNS_RETAINED "),
            original.replace("externalRCRef:));", "externalRCRef:)) NS_RETURNS_RETAINED;"),
            original.replace("+ (instancetype)", "+ (instancetype) __attribute__((ns_returns_retained)) "),
        )

        // When
        val results = headers.map { runCatching { FixSwiftRuntimeHeader.annotateOwnership(it) } }

        // Then
        assertEquals(
            List(headers.size) { "Kotlin 已經修正 KT-90382，刪除 FixSwiftRuntimeHeader 與使用它的地方 (見 shared/README.md)" },
            results.map { it.exceptionOrNull()?.message },
        )
    }

    /** 驗證其他方法的標註不影響判斷 */
    @Test
    fun annotateOwnership_其他方法有標註_仍補上缺少的標註() {
        // Given
        val otherMethod = "+ (instancetype)copyWrapper NS_RETURNS_RETAINED;\n"

        // When
        val result = FixSwiftRuntimeHeader.annotateOwnership(otherMethod + header(annotation = ""))

        // Then
        assertEquals(otherMethod + header(annotation = "NS_RETURNS_RETAINED /* KT-90382 */ "), result)
    }

    /** 驗證標頭檔找不到要標註的方法時失敗，不會默默略過 */
    @Test
    fun annotateOwnership_找不到方法_失敗() {
        assertFailsWith<IllegalStateException> { FixSwiftRuntimeHeader.annotateOwnership("@interface KotlinBase") }
    }

    /**
     * 組出含建立包裝的兩個方法的標頭檔內容
     *
     * @param annotation 插在兩個 `NS_SWIFT_NAME` 前面的文字，空字串代表沒有標註
     * @return 兩個方法與一個不需要標註的 `init`
     */
    private fun header(annotation: String): String = """
        + (instancetype)_createClassWrapperForExternalRCRef:(void *)ref ${annotation}NS_SWIFT_NAME(__createClassWrapper(externalRCRef:));
        + (KotlinBase *)_createProtocolWrapperForExternalRCRef:(void *)ref
                                                    conformsTo:(nullable id)conformsTo ${annotation}NS_SWIFT_NAME(__createProtocolWrapper(externalRCRef:conformsTo:));
        - (instancetype)init NS_DESIGNATED_INITIALIZER;
    """.trimIndent()
}
