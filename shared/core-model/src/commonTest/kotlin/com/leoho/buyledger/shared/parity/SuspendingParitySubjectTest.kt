package com.leoho.buyledger.shared.parity

import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlinx.coroutines.yield
import kotlinx.serialization.Serializable

/** 計算需要等待的主題的單元測試；和 [ParitySubjectTest] 共用比對的程式，這裡只驗證等待之後仍會比對 */
class SuspendingParitySubjectTest {

    /** 驗證每個案例都等到計算完成，全部相同時通過 */
    @Test
    fun verify_所有案例相同_每個案例都執行完() {
        // Given
        val subject = DoublingSubject()

        // When
        subject.verify(fixture("first" to 2, "second" to 4))

        // Then
        assertEquals(2, subject.computedCount)
    }

    /** 驗證結果不同與等待之後拋出的例外都指出案例，其他案例照樣執行 */
    @Test
    fun verify_結果不同與拋出例外_都指出案例並繼續執行() {
        // Given
        val subject = DoublingSubject(failingCall = 1)

        // When
        val failure = assertFailsWith<AssertionError> { subject.verify(fixture("first" to 2, "second" to 5)) }

        // Then
        val message = assertNotNull(failure.message)
        assertContains(message, "sample／first：計算時發生例外")
        assertContains(message, "sample／second：doubled 的對照檔是 5，計算結果是 4")
    }

    /** 驗證對照檔沒有案例時失敗 */
    @Test
    fun verify_沒有案例_失敗() {
        // When
        val failure = assertFailsWith<AssertionError> { DoublingSubject().verify(fixture()) }

        // Then
        assertEquals("sample 沒有案例", failure.message)
    }

    /**
     * 以案例名稱與預期結果組成對照檔；第 n 個案例的輸入是 n
     *
     * @param cases 案例名稱與 `doubled` 的預期值，依序成為各個案例
     * @return 主題是 `sample` 的對照檔，內容只放一段
     */
    private fun fixture(vararg cases: Pair<String, Int>): ParityFixture {
        val text = cases.withIndex().joinToString(",") { (index, case) ->
            "{\"name\":\"${case.first}\",\"input\":{\"value\":${index + 1}},\"expected\":{\"doubled\":${case.second}}}"
        }
        val json = "{\"cases\":[$text],\"formatVersion\":1,\"subject\":\"sample\"}"
        return ParityFixture("sample", json.encodeToByteArray().size, listOf(json))
    }

    /**
     * 等待一次之後把輸入乘以 2 的主題
     *
     * @property failingCall 第幾次計算時拋出例外；`null` 表示都不拋出
     */
    private class DoublingSubject(private val failingCall: Int? = null) :
        SuspendingParitySubject<DoublingSubject.Input, DoublingSubject.Expected>(
            Input.serializer(),
            Expected.serializer(),
        ) {

        /** 執行過的案例數 */
        var computedCount = 0
            private set

        /**
         * 等待一次後回傳輸入的兩倍，第 [failingCall] 次計算時拋出例外
         *
         * @param input 案例的輸入，`value` 會乘以 2
         * @return `doubled` 是輸入 `value` 的兩倍
         * @throws IllegalStateException 計算到第 [failingCall] 次時
         */
        override suspend fun compute(input: Input): Expected {
            yield()
            computedCount++
            check(computedCount != failingCall) { "失敗" }
            return Expected(input.value * 2)
        }

        /**
         * 案例的輸入
         *
         * @property value 要乘以 2 的整數
         */
        @Serializable
        class Input(val value: Int)

        /**
         * 計算結果
         *
         * @property doubled 輸入的兩倍
         */
        @Serializable
        class Expected(@Suppress("unused") val doubled: Int)
    }
}
