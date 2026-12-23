package com.leoho.buyledger.shared.parity

import kotlin.test.assertTrue
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.Json

/**
 * 一個主題的 Kotlin 實作，以它重算對照檔的每個案例
 *
 * 輸入有未知的欄位或少了欄位都算失敗，兩個平台才不會各自漏看
 */
internal abstract class ParitySubject<Input, Expected>(
    private val inputSerializer: KSerializer<Input>,
    private val expectedSerializer: KSerializer<Expected>,
) {

    /** 以 Kotlin 的公式計算一個案例 */
    abstract fun compute(input: Input): Expected

    /** 重算 [fixture] 的每個案例；結果不同時列出每個失敗案例與第一個不同的欄位，沒有案例也算失敗 */
    fun verify(fixture: ParityFixture) {
        verifyCases(fixture, inputSerializer, expectedSerializer) { compute(it) }
    }
}

/** 計算過程需要等待的 [ParitySubject]，例如讀寫資料庫 */
internal abstract class SuspendingParitySubject<Input, Expected>(
    private val inputSerializer: KSerializer<Input>,
    private val expectedSerializer: KSerializer<Expected>,
) {

    /** 以 Kotlin 的實作計算一個案例 */
    abstract suspend fun compute(input: Input): Expected

    /** 重算 [fixture] 的每個案例，失敗的條件和 [ParitySubject.verify] 相同 */
    fun verify(fixture: ParityFixture): TestResult = runTest {
        verifyCases(fixture, inputSerializer, expectedSerializer) { compute(it) }
    }
}

/** 以 [compute] 重算每個案例並比對；`inline` 讓 [compute] 可以等待 */
private inline fun <Input, Expected> verifyCases(
    fixture: ParityFixture,
    inputSerializer: KSerializer<Input>,
    expectedSerializer: KSerializer<Expected>,
    compute: (Input) -> Expected,
) {
    assertTrue(fixture.cases.isNotEmpty(), "${fixture.subject} 沒有案例")
    val failures = fixture.cases.mapNotNull { case ->
        failure(case, inputSerializer, expectedSerializer, compute)?.let { "${fixture.subject}／${case.name}：$it" }
    }
    println("${fixture.subject}：執行 ${fixture.cases.size} 個案例")
    assertTrue(failures.isEmpty(), failures.joinToString("\n"))
}

/** 一個案例失敗的原因；相同時為 `null` */
private inline fun <Input, Expected> failure(
    case: ParityCase,
    inputSerializer: KSerializer<Input>,
    expectedSerializer: KSerializer<Expected>,
    compute: (Input) -> Expected,
): String? {
    val input = try {
        Json.decodeFromJsonElement(inputSerializer, case.input)
    } catch (error: IllegalArgumentException) {
        return "讀不懂輸入，${error.message}"
    }
    // 結果含 NaN 或無限大時，寫成 JSON 也會拋出例外
    val actual = try {
        Json.encodeToJsonElement(expectedSerializer, compute(input))
    } catch (error: Exception) {
        return "計算時發生例外，$error"
    }
    return firstDifference(case.expected, actual)
}
