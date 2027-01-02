package com.leoho.buyledger.shared.data

import kotlin.test.Test
import kotlin.test.assertEquals

/** 驗證 [sha256] 與 [startSha256] 的計算結果 */
class Sha256Test {

    /** 驗證空字串與 `abc` 的 [sha256] 結果與公開的測試向量相同 */
    @Test
    fun sha256_公開的測試向量_結果相同() {
        val expectedHashes = mapOf(
            "" to "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
            "abc" to "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
        )

        for ((text, expected) in expectedHashes) {
            assertEquals(expected, sha256(text.encodeToByteArray()), text)
        }
    }

    /** 驗證分段加入內容，每段只計入指定的位元組數，`finish` 的結果與一次計算相同 */
    @Test
    fun finish_內容分成多段加入_和一次加入相同() {
        // Given
        val bytes = ByteArray(1_000) { it.toByte() }
        val sha256 = startSha256()

        // When
        sha256.update(bytes, 100)
        sha256.update(ByteArray(0), 0)
        sha256.update(bytes.copyOfRange(100, 1_000) + ByteArray(50), 900)

        // Then
        assertEquals(sha256(bytes), sha256.finish().toHexString())
    }
}
