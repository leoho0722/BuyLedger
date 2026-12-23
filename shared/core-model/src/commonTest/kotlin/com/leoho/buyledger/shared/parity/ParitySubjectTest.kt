@file:UseSerializers(OrderStatusSerializer::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.OrderStatus
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 對照檔載入與比對的單元測試；這份程式由每個模組的測試共用，只在這裡測試一次 */
class ParitySubjectTest {

    /** 驗證每個案例都執行，全部相同時通過 */
    @Test
    fun verify_所有案例相同_每個案例都執行() {
        // Given
        val subject = SampleSubject()

        // When
        subject.verify(fixture(case("first", total = "10"), case("second", total = "10")))

        // Then
        assertEquals(2, subject.computedCount)
    }

    // spectra-scenario: financial-formula-parity / A Kotlin formula diverges
    /** 驗證結果不同時指出主題、案例與第一個不同的欄位 */
    @Test
    fun verify_結果不同_指出主題案例與欄位() {
        // Given
        val fixture = fixture(case("first", total = "10"), case("second", total = "11"))

        // When
        val failure = assertFailsWith<AssertionError> { SampleSubject().verify(fixture) }

        // Then
        assertEquals("sample／second：lines[0].total 的對照檔是 \"11\"，計算結果是 \"10\"", failure.message)
    }

    // spectra-scenario: financial-formula-parity / An unknown enumeration value
    /** 驗證讀到不認得的列舉值時指出主題、案例與那個值，不略過案例 */
    @Test
    fun verify_不認得的列舉值_指出主題案例與內容() {
        // Given
        val fixture = fixture(case("first", total = "10", status = "archived"))

        // When
        val failure = assertFailsWith<AssertionError> { SampleSubject().verify(fixture) }

        // Then
        assertEquals("sample／first：讀不懂輸入，OrderStatus 沒有保存值「archived」", failure.message)
    }

    // spectra-scenario: financial-formula-parity / A Kotlin formula throws
    /** 驗證公式拋出例外時指出主題與案例，其他案例照樣執行並列出 */
    @Test
    fun verify_公式拋出例外_指出案例並繼續執行() {
        // Given
        val subject = SampleSubject(failingCall = 1)
        val fixture = fixture(case("first", total = "10"), case("second", total = "11"))

        // When
        val failure = assertFailsWith<AssertionError> { subject.verify(fixture) }

        // Then
        val message = assertNotNull(failure.message)
        assertContains(message, "sample／first：計算時發生例外")
        assertContains(message, "Can not divide by zero")
        assertContains(message, "sample／second：lines[0].total")
    }

    /** 驗證計算結果無法寫成 JSON (例如 NaN) 時指出主題與案例，其他案例照樣執行並列出 */
    @Test
    fun verify_結果是NaN_指出案例並繼續執行() {
        // Given
        val subject = SampleSubject(ratio = Double.NaN)
        val fixture = fixture(case("first", total = "10"), case("second", total = "10"))

        // When
        val failure = assertFailsWith<AssertionError> { subject.verify(fixture) }

        // Then
        val message = assertNotNull(failure.message)
        assertContains(message, "sample／first：計算時發生例外")
        assertContains(message, "sample／second：計算時發生例外")
    }

    // spectra-scenario: financial-formula-parity / A fixture file without cases
    /** 驗證對照檔沒有案例時失敗，不會什麼都沒比對就通過 */
    @Test
    fun verify_沒有案例_失敗() {
        // Given
        val subject = SampleSubject()

        // When
        val failure = assertFailsWith<AssertionError> { subject.verify(fixture()) }

        // Then
        assertEquals("sample 沒有案例", failure.message)
    }

    /** 驗證輸入多出沒有讀取的欄位時失敗 */
    @Test
    fun verify_輸入有未知的欄位_失敗並指出欄位() {
        // Given
        val fixture = fixture(case("first", total = "10", extra = ",\"extra\":1"))

        // When
        val failure = assertFailsWith<AssertionError> { SampleSubject().verify(fixture) }

        // Then
        assertContains(assertNotNull(failure.message), "extra")
    }

    /** 驗證接回的內容和原檔長度不同時失敗 */
    @Test
    fun cases_內容少了一段_失敗() {
        // Given
        val fixture = ParityFixture(subject = "sample", byteCount = 3, chunks = listOf("{", ""))

        // When / Then
        assertFailsWith<IllegalStateException> { fixture.cases }
    }

    /** 以案例組成對照檔，切成兩段 */
    private fun fixture(vararg cases: String): ParityFixture {
        val json = "{\"cases\":[${cases.joinToString(",")}],\"formatVersion\":1,\"subject\":\"sample\"}"
        return ParityFixture("sample", json.encodeToByteArray().size, listOf(json.take(9), json.drop(9)))
    }

    private fun case(name: String, total: String, status: String = "quoting", extra: String = ""): String =
        "{\"name\":\"$name\",\"input\":{\"status\":\"$status\"$extra},\"expected\":{\"lines\":[{\"total\":\"$total\"}],\"ratio\":0.5}}"

    /**
     * 結果固定的主題
     *
     * @param failingCall 第幾次計算時拋出例外；`null` 表示都不拋出
     * @param ratio 結果中的比例
     */
    private class SampleSubject(private val failingCall: Int? = null, private val ratio: Double = 0.5) :
        ParitySubject<SampleSubject.Input, SampleSubject.Expected>(Input.serializer(), Expected.serializer()) {

        /** 執行過的案例數 */
        var computedCount = 0
            private set

        override fun compute(input: Input): Expected {
            computedCount++
            if (computedCount == failingCall) throw ArithmeticException("Can not divide by zero")
            return Expected(listOf(Line("10")), ratio)
        }

        @Serializable
        class Input(@Suppress("unused") val status: OrderStatus)

        @Serializable
        class Expected(@Suppress("unused") val lines: List<Line>, @Suppress("unused") val ratio: Double)

        @Serializable
        class Line(@Suppress("unused") val total: String)
    }
}
