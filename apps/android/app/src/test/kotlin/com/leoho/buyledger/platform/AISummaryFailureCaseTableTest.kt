package com.leoho.buyledger.platform

import com.leoho.buyledger.shared.capabilities.AICredential
import com.leoho.buyledger.shared.capabilities.AICredentialType
import com.leoho.buyledger.shared.capabilities.AISummaryEmitter
import com.leoho.buyledger.shared.capabilities.AISummaryRequest
import com.leoho.buyledger.shared.capabilities.AISummaryResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.SecretText
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockEngineConfig
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File
import java.io.IOException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 以 iOS 錄製的案例表測試 Android 讀取供應商回應的結果：依序交出的片段，以及失敗的類別 */
class AISummaryFailureCaseTableTest {

    // spectra-scenario: network-error-handling / Failures of the AI provider keep their categories
    /** 驗證每個案例交出的片段與失敗的類別都和 iOS 相同，失敗各記錄一次 */
    @Test
    fun generate_錄製的每個案例_和iOS的結果相同() = runTest {
        // Given
        val cases = Json.decodeFromString<CaseTable>(tableFile.readText()).cases

        // When
        val differences = cases.mapNotNull { case ->
            val warnings = mutableListOf<String>()
            val actual = run(case.input.response, warnings::add)
            val isRecordedOnce = case.expected.failure == null || warnings.size == 1
            if (case.expected == actual && isRecordedOnce) {
                null
            } else {
                "${case.name}：預期 ${case.expected}，實際 $actual，紀錄 $warnings"
            }
        }

        // Then
        assertTrue(cases.isNotEmpty(), "案例表是空的")
        assertEquals(emptyList(), differences)
    }

    /**
     * 執行一個案例
     *
     * @receiver 提供派送器的測試
     * @param response 供應商的回應；`null` 代表連線中斷
     * @param logWarning 接收寫進 log 的內容
     * @return 交出的片段與失敗的類別
     */
    private suspend fun TestScope.run(response: CaseResponse?, logWarning: (String) -> Unit): CaseOutput {
        val configuration = MockEngineConfig().apply {
            dispatcher = StandardTestDispatcher(testScheduler)
            addHandler {
                val answer = response ?: throw IOException("連線中斷")
                respond(answer.body, HttpStatusCode.fromValue(answer.statusCode))
            }
        }
        val chunks = mutableListOf<String>()
        val emitter = object : AISummaryEmitter {
            override fun emit(chunk: String) {
                chunks += chunk
            }
        }
        val request = AISummaryRequest(
            prompt = "example prompt",
            providerId = "anthropic",
            model = "example-model",
            credential = AICredential(AICredentialType.ACCESS_TOKEN, SecretText("example-token-not-real")),
        )
        val result = MockEngine(configuration).use { LkaiSummaryGenerator(it, logWarning).generate(request, emitter) }
        return CaseOutput(chunks, (result as? AISummaryResult.Failed)?.failure?.toCase())
    }

    /** 案例表的位置 */
    private companion object {

        /** 案例表；單元測試的工作目錄是模組的目錄 */
        val tableFile = File("../../../shared/fixtures/platform/ai-summary-failure-cases.json")
    }
}

/**
 * 案例表
 *
 * @property formatVersion 檔案格式的版本
 * @property subject 主題名稱
 * @property cases 全部案例
 */
@Serializable
private data class CaseTable(
    val formatVersion: Int,
    val subject: String,
    val cases: List<Case>,
)

/**
 * 一個案例
 *
 * @property name 名稱
 * @property input 輸入
 * @property expected iOS 的結果
 */
@Serializable
private data class Case(
    val name: String,
    val input: CaseInput,
    val expected: CaseOutput,
)

/**
 * 案例的輸入
 *
 * @property response 供應商的回應；`null` 代表連線中斷
 */
@Serializable
private data class CaseInput(val response: CaseResponse?)

/**
 * 供應商的回應
 *
 * @property statusCode HTTP 狀態碼
 * @property body 回應內容
 */
@Serializable
private data class CaseResponse(val statusCode: Int, val body: String)

/**
 * 案例的結果
 *
 * @property chunks 依序交出的片段；失敗時是失敗之前已經收到的片段
 * @property failure 失敗的類別；完成時為 `null`
 */
@Serializable
private data class CaseOutput(val chunks: List<String>, val failure: CaseFailure?)

/**
 * 案例表裡失敗的類別
 *
 * @property kind 類別的名稱
 * @property code 服務回報的代碼，只有 `api` 有
 * @property statusCode HTTP 狀態碼，只有 `http` 有
 */
@Serializable
private data class CaseFailure(
    val kind: String,
    val code: String?,
    val statusCode: Int?,
)

/**
 * 換成案例表的寫法
 *
 * @receiver 共用的失敗類別
 * @return 案例表裡的類別
 */
private fun NetworkFailure.toCase(): CaseFailure = when (this) {
    NetworkFailure.Transport -> CaseFailure("transport", code = null, statusCode = null)
    is NetworkFailure.Http -> CaseFailure("http", code = null, statusCode = statusCode)
    NetworkFailure.Decoding -> CaseFailure("decoding", code = null, statusCode = null)
    is NetworkFailure.Api -> CaseFailure("api", code = code, statusCode = null)
    NetworkFailure.QuotaExceeded -> CaseFailure("quotaExceeded", code = null, statusCode = null)
    NetworkFailure.InvalidKey -> CaseFailure("invalidKey", code = null, statusCode = null)
    NetworkFailure.PermissionDenied -> CaseFailure("permissionDenied", code = null, statusCode = null)
    NetworkFailure.AppVerificationFailed -> CaseFailure("appVerificationFailed", code = null, statusCode = null)
    NetworkFailure.Unclassified -> CaseFailure("unclassified", code = null, statusCode = null)
}
