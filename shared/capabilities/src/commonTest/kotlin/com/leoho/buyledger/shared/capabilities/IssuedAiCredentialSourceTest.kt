@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.coroutines.cancellation.CancellationException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Duration.Companion.hours
import kotlin.time.Duration.Companion.seconds
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [IssuedAiCredentialSource] 何時使用記憶體內的憑證、何時重新取得 */
class IssuedAiCredentialSourceTest {

    // spectra-scenario: api-key-handling / The AI provider denies permission / which credential a summary uses
    /** 驗證沒有憑證時向後端取得，並保留給下一次 */
    @Test
    fun obtain_沒有憑證_取得後保留給下一次() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val source = makeSource(service)

        // When
        val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

        // Then
        assertEquals(List(2) { makeAvailable("example-token-1") }, results)
        assertEquals(listOf(PROVIDER), service.requestedProviderIds)
    }

    // spectra-scenario: api-key-handling / The app is relaunched
    /** 驗證 App 重新啟動後不沿用上一次的憑證，重新向後端取得 */
    @Test
    fun obtain_App重新啟動_重新取得() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        makeSource(service).obtain(PROVIDER)

        // When
        val result = makeSource(service).obtain(PROVIDER)

        // Then
        assertEquals(makeAvailable("example-token-2"), result)
        assertEquals(listOf(PROVIDER, PROVIDER), service.requestedProviderIds)
    }

    // spectra-scenario: api-key-handling / The AI provider denies permission / which credential a summary uses
    /** 驗證沒有憑證又取得失敗時回報失敗，下一次重新取得 */
    @Test
    fun obtain_沒有憑證又取得失敗_回報失敗且下一次重新取得() = runTest {
        // Given
        val service = FakeBackendAiService {
            if (it == 1) AiCredentialIssueResult.Failed(NetworkFailure.Http(503)) else makeIssued("example-token-$it")
        }
        val source = makeSource(service)

        // When
        val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

        // Then
        assertEquals(
            listOf(AiCredentialResult.Failed(NetworkFailure.Http(503)), makeAvailable("example-token-2")),
            results,
        )
    }

    // spectra-scenario: api-key-handling / The backend cannot be reached and a usable credential is in memory
    // spectra-scenario: api-key-handling / The AI provider denies permission / which credential a summary uses
    /** 驗證剛好剩 60 秒時直接使用，後端連不上也沒有影響 */
    @Test
    fun obtain_剩下60秒_不詢問後端直接使用() = runTest {
        // Given
        val service = FakeBackendAiService {
            if (it == 1) makeIssued("example-token-1") else AiCredentialIssueResult.Failed(NetworkFailure.Transport)
        }
        val source = makeSource(service)
        source.obtain(PROVIDER)
        advanceTimeBy((LIFETIME_SECONDS - 60).seconds)

        // When
        val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

        // Then
        assertEquals(List(2) { makeAvailable("example-token-1") }, results)
        assertEquals(1, service.requestedProviderIds.size)
    }

    // spectra-scenario: shared-presentation-store / An issued credential that is about to end
    // spectra-scenario: api-key-handling / The AI provider denies permission / which credential a summary uses
    /** 驗證剩 59 秒時重新取得，並保留新的 */
    @Test
    fun obtain_剩下59秒_取得並保留新的() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val source = makeSource(service)
        source.obtain(PROVIDER)
        advanceTimeBy((LIFETIME_SECONDS - 59).seconds)

        // When
        val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

        // Then
        assertEquals(List(2) { makeAvailable("example-token-2") }, results)
        assertEquals(2, service.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / The AI provider denies permission / which credential a summary uses
    /** 驗證剩 59 秒又取得失敗時回報失敗，之後時鐘往回調也不再使用舊的憑證 */
    @Test
    fun obtain_剩下59秒又取得失敗_不改用舊的憑證() = runTest {
        // Given
        val service = FakeBackendAiService {
            if (it == 1) makeIssued("example-token-1") else AiCredentialIssueResult.Failed(NetworkFailure.Transport)
        }
        val clock = VirtualClock(this)
        val source = makeSource(service, clock)
        source.obtain(PROVIDER)
        advanceTimeBy((LIFETIME_SECONDS - 59).seconds)

        // When
        val first = source.obtain(PROVIDER)
        clock.adjustment = (-60).seconds
        val second = source.obtain(PROVIDER)

        // Then
        assertEquals(List(2) { AiCredentialResult.Failed(NetworkFailure.Transport) }, listOf(first, second))
        assertEquals(3, service.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / The AI provider denies permission / which credential a summary uses
    /** 驗證 25 秒後才拿到憑證時，20 秒就回報連線失敗，拿到的憑證留給下一次 */
    @Test
    fun obtain_25秒後才拿到_20秒回報連線失敗並留給下一次() = runTest {
        // Given
        val service = FakeBackendAiService {
            delay(25.seconds)
            makeIssued("example-token-$it")
        }
        val source = makeSource(service)

        // When
        val first = source.obtain(PROVIDER)
        val waited = currentTime
        advanceTimeBy(6.seconds)
        val second = source.obtain(PROVIDER)

        // Then
        assertEquals(AiCredentialResult.Failed(NetworkFailure.Transport), first)
        assertEquals(20_000, waited)
        assertEquals(makeAvailable("example-token-1"), second)
        assertEquals(1, service.requestedProviderIds.size)
    }

    /** 驗證逾時後立刻重試時，加入還在進行的請求 */
    @Test
    fun obtain_逾時後立刻重試_加入進行中的請求() = runTest {
        // Given
        val service = FakeBackendAiService {
            delay(25.seconds)
            makeIssued("example-token-$it")
        }
        val source = makeSource(service)
        val timedOut = source.obtain(PROVIDER)

        // When
        val result = source.obtain(PROVIDER)

        // Then
        assertEquals(AiCredentialResult.Failed(NetworkFailure.Transport), timedOut)
        assertEquals(makeAvailable("example-token-1"), result)
        assertEquals(25_000, currentTime)
        assertEquals(1, service.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / The AI provider denies permission / which credential a summary uses
    /** 驗證時鐘被調到取得憑證之前時，重新取得並保留新的 */
    @Test
    fun obtain_請求的時刻在未來_取得並保留新的() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val clock = VirtualClock(this)
        val source = makeSource(service, clock)
        source.obtain(PROVIDER)
        clock.adjustment = (-1).hours

        // When
        val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

        // Then
        assertEquals(List(2) { makeAvailable("example-token-2") }, results)
        assertEquals(2, service.requestedProviderIds.size)
    }

    /** 驗證期限從送出請求起算，不是從收到回應起算 */
    @Test
    fun obtain_回應花了10秒_期限從送出請求起算() = runTest {
        // Given
        val service = FakeBackendAiService {
            delay(10.seconds)
            makeIssued("example-token-$it")
        }
        val source = makeSource(service)
        source.obtain(PROVIDER)
        advanceTimeBy((LIFETIME_SECONDS - 69).seconds)

        // When
        val result = source.obtain(PROVIDER)

        // Then
        assertEquals(makeAvailable("example-token-2"), result)
    }

    /** 驗證剛取得的憑證不足 60 秒時，仍交給等待它的摘要 */
    @Test
    fun obtain_剛取得的只剩30秒_仍交給等待的摘要() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it", expiresAfterSeconds = 30) }
        val source = makeSource(service)

        // When
        val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

        // Then
        assertEquals(listOf(makeAvailable("example-token-1"), makeAvailable("example-token-2")), results)
    }

    // spectra-scenario: api-key-handling / Two summaries start at the same time
    /** 驗證同時需要憑證的兩個摘要共用一次請求 */
    @Test
    fun obtain_兩個摘要同時開始_共用一次請求() = runTest {
        // Given
        val answer = CompletableDeferred<AiCredentialIssueResult>()
        val service = FakeBackendAiService { answer.await() }
        val source = makeSource(service)

        // When
        val summaries = List(2) { async { source.obtain(PROVIDER) } }
        runCurrent()
        answer.complete(makeIssued("example-token-1"))

        // Then
        assertEquals(List(2) { makeAvailable("example-token-1") }, summaries.map { it.await() })
        assertEquals(1, service.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / One of two windows is closed
    /** 驗證關閉先開始的視窗後，請求照常完成，另一個視窗拿到憑證而且憑證保留下來 */
    @Test
    fun obtain_先開始的視窗關閉_另一個視窗仍拿到憑證() = runTest {
        // Given
        val answer = CompletableDeferred<AiCredentialIssueResult>()
        val service = FakeBackendAiService { answer.await() }
        val source = makeSource(service)
        val closed = async { source.obtain(PROVIDER) }
        runCurrent()
        val remaining = async { source.obtain(PROVIDER) }
        runCurrent()

        // When
        closed.cancelAndJoin()
        answer.complete(makeIssued("example-token-1"))
        val results = listOf(remaining.await(), source.obtain(PROVIDER))

        // Then
        assertEquals(List(2) { makeAvailable("example-token-1") }, results)
        assertEquals(1, service.requestedProviderIds.size)
    }

    /** 驗證唯一等待的摘要關閉後，請求仍然完成，憑證留給下一次 */
    @Test
    fun obtain_唯一的摘要關閉_憑證留給下一次() = runTest {
        // Given
        val answer = CompletableDeferred<AiCredentialIssueResult>()
        val service = FakeBackendAiService { answer.await() }
        val source = makeSource(service)
        val closed = async { source.obtain(PROVIDER) }
        runCurrent()

        // When
        closed.cancelAndJoin()
        answer.complete(makeIssued("example-token-1"))
        runCurrent()
        val result = source.obtain(PROVIDER)

        // Then
        assertEquals(makeAvailable("example-token-1"), result)
        assertEquals(1, service.requestedProviderIds.size)
    }

    /** 驗證唯一等待的摘要關閉後立刻再開，加入還在進行的請求 */
    @Test
    fun obtain_唯一的摘要關閉後立刻再開_加入進行中的請求() = runTest {
        // Given
        val answer = CompletableDeferred<AiCredentialIssueResult>()
        val service = FakeBackendAiService { answer.await() }
        val source = makeSource(service)
        val closed = async { source.obtain(PROVIDER) }
        runCurrent()
        closed.cancelAndJoin()

        // When
        val reopened = async { source.obtain(PROVIDER) }
        runCurrent()
        answer.complete(makeIssued("example-token-1"))

        // Then
        assertEquals(makeAvailable("example-token-1"), reopened.await())
        assertEquals(1, service.requestedProviderIds.size)
    }

    /** 驗證不同供應商的憑證分開取得與保留 */
    @Test
    fun obtain_不同的供應商_各自取得與保留() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val source = makeSource(service)

        // When
        val results = listOf(PROVIDER, "example-provider", PROVIDER).map { source.obtain(it) }

        // Then
        assertEquals(
            listOf(1, 2, 1).map { makeAvailable("example-token-$it") },
            results,
        )
        assertEquals(listOf(PROVIDER, "example-provider"), service.requestedProviderIds)
    }

    /** 驗證 `api_key` 種類的憑證帶著它的種類 */
    @Test
    fun obtain_種類是ApiKey_憑證帶著種類() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-key", credentialType = "api_key") }
        val source = makeSource(service)

        // When
        val result = source.obtain(PROVIDER)

        // Then
        assertEquals(makeAvailable("example-key", AiCredentialType.API_KEY), result)
    }

    // spectra-scenario: api-key-handling / The backend issues a type that the app does not know
    /** 驗證不認得的種類視為不再提供，而且不保留 */
    @Test
    fun obtain_種類不認得_視為不再提供且不保留() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token", credentialType = "example_future_type") }
        val source = makeSource(service)

        // When
        val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

        // Then
        assertEquals(List(2) { AiCredentialResult.NotOffered }, results)
        assertEquals(2, service.requestedProviderIds.size)
    }

    /** 驗證後端不支援這個供應商時視為不再提供 */
    @Test
    fun obtain_後端不支援供應商_視為不再提供() = runTest {
        // Given
        val source = makeSource(FakeBackendAiService { AiCredentialIssueResult.NotOffered })

        // When
        val result = source.obtain(PROVIDER)

        // Then
        assertEquals(AiCredentialResult.NotOffered, result)
    }

    /** 驗證平台丟出一般錯誤或自行丟出取消時回報無法分類的失敗，下一次仍能取得 */
    @Test
    fun obtain_平台丟出錯誤_回報失敗且下一次重新取得() = runTest {
        for (error in listOf(IllegalStateException("example-failure"), CancellationException("example-cancel"))) {
            // Given
            val service = FakeBackendAiService {
                if (it == 1) throw error
                makeIssued("example-token-$it")
            }
            val source = makeSource(service)

            // When
            val results = listOf(source.obtain(PROVIDER), source.obtain(PROVIDER))

            // Then
            assertEquals(
                listOf(AiCredentialResult.Failed(NetworkFailure.Unclassified), makeAvailable("example-token-2")),
                results,
            )
        }
    }

    /** 驗證 App 的範圍在等待期間結束時，等待的摘要收到失敗而不是無聲結束 */
    @Test
    fun obtain_App的範圍結束_回報失敗() = runTest {
        // Given
        val appScope = CoroutineScope(coroutineContext + SupervisorJob())
        val service = FakeBackendAiService { CompletableDeferred<AiCredentialIssueResult>().await() }
        val source = IssuedAiCredentialSource(service, appScope, VirtualClock(this))
        val summary = async { source.obtain(PROVIDER) }
        runCurrent()

        // When
        appScope.cancel()

        // Then
        assertEquals(AiCredentialResult.Failed(NetworkFailure.Unclassified), summary.await())
    }

    // spectra-scenario: api-key-handling / The provider ended the credential early
    /** 驗證憑證被拒絕後，只取得一次新的並保留 */
    @Test
    fun replace_後端給了新的_使用並保留新的() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val source = makeSource(service)
        source.obtain(PROVIDER)

        // When
        val results = listOf(
            source.replace(PROVIDER, makeCredential("example-token-1")),
            source.obtain(PROVIDER),
        )

        // Then
        assertEquals(List(2) { makeAvailable("example-token-2") }, results)
        assertEquals(2, service.requestedProviderIds.size)
    }

    // spectra-scenario: api-key-handling / The backend still issues the rejected credential
    /** 驗證後端仍給被拒絕的憑證時回報驗證失敗，不保留，下一次重新取得 */
    @Test
    fun replace_後端仍給同一個_回報驗證失敗且不保留() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued(if (it < 3) "example-token-1" else "example-token-3") }
        val source = makeSource(service)
        source.obtain(PROVIDER)

        // When
        val replaced = source.replace(PROVIDER, makeCredential("example-token-1"))
        val requestCount = service.requestedProviderIds.size
        val next = source.obtain(PROVIDER)

        // Then
        assertEquals(AiCredentialResult.Failed(NetworkFailure.InvalidKey), replaced)
        assertEquals(2, requestCount)
        assertEquals(makeAvailable("example-token-3"), next)
    }

    /** 驗證換新時取得失敗，回報取得的失敗原因 */
    @Test
    fun replace_後端連不上_回報連線失敗() = runTest {
        // Given
        val service = FakeBackendAiService {
            if (it == 1) makeIssued("example-token-1") else AiCredentialIssueResult.Failed(NetworkFailure.Transport)
        }
        val source = makeSource(service)
        source.obtain(PROVIDER)

        // When
        val result = source.replace(PROVIDER, makeCredential("example-token-1"))

        // Then
        assertEquals(AiCredentialResult.Failed(NetworkFailure.Transport), result)
    }

    /** 驗證另一個摘要已經換新時，直接使用記憶體內的憑證 */
    @Test
    fun replace_另一個摘要已換新_不再詢問後端() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val source = makeSource(service)
        source.obtain(PROVIDER)
        source.replace(PROVIDER, makeCredential("example-token-1"))

        // When
        val result = source.replace(PROVIDER, makeCredential("example-token-1"))

        // Then
        assertEquals(makeAvailable("example-token-2"), result)
        assertEquals(2, service.requestedProviderIds.size)
    }

    /** 驗證被拒絕時已經有請求在進行，就共用它；它給了被拒絕的憑證時不保留 */
    @Test
    fun replace_請求進行中且給了被拒絕的_不保留() = runTest {
        // Given
        val answer = CompletableDeferred<AiCredentialIssueResult>()
        val service = FakeBackendAiService {
            when (it) {
                1 -> makeIssued("example-token-1")
                2 -> answer.await()
                else -> makeIssued("example-token-$it")
            }
        }
        val source = makeSource(service)
        source.obtain(PROVIDER)
        advanceTimeBy((LIFETIME_SECONDS - 59).seconds)
        val waiting = async { source.obtain(PROVIDER) }
        runCurrent()

        // When
        val replacing = async { source.replace(PROVIDER, makeCredential("example-token-1")) }
        runCurrent()
        answer.complete(makeIssued("example-token-1"))
        val results = listOf(waiting.await(), replacing.await())
        val requestCount = service.requestedProviderIds.size
        val next = source.obtain(PROVIDER)

        // Then
        assertEquals(
            listOf(makeAvailable("example-token-1"), AiCredentialResult.Failed(NetworkFailure.InvalidKey)),
            results,
        )
        assertEquals(2, requestCount)
        assertEquals(makeAvailable("example-token-3"), next)
    }

    // spectra-scenario: api-key-handling / The provider rejects the new credential as well
    /** 驗證換到的憑證又被拒絕時只捨棄它，下一次與另一個摘要的換新都重新取得 */
    @Test
    fun discard_換到的又被拒絕_不請求且之後重新取得() = runTest {
        for (isReplacedByOther in listOf(false, true)) {
            // Given
            val service = FakeBackendAiService { makeIssued("example-token-$it") }
            val source = makeSource(service)
            source.obtain(PROVIDER)
            source.replace(PROVIDER, makeCredential("example-token-1"))

            // When
            source.discard(PROVIDER, makeCredential("example-token-2"))
            runCurrent()
            val requestCount = service.requestedProviderIds.size
            val next = if (isReplacedByOther) {
                source.replace(PROVIDER, makeCredential("example-token-1"))
            } else {
                source.obtain(PROVIDER)
            }

            // Then
            assertEquals(2, requestCount)
            assertEquals(makeAvailable("example-token-3"), next)
        }
    }

    /** 驗證記憶體內已經是別的憑證時不捨棄它 */
    @Test
    fun discard_記憶體內是別的憑證_保留它() = runTest {
        // Given
        val service = FakeBackendAiService { makeIssued("example-token-$it") }
        val source = makeSource(service)
        source.obtain(PROVIDER)

        // When
        source.discard(PROVIDER, makeCredential("example-token-0"))
        val result = source.obtain(PROVIDER)

        // Then
        assertEquals(makeAvailable("example-token-1"), result)
        assertEquals(1, service.requestedProviderIds.size)
    }

    /** 驗證請求還在進行時捨棄的憑證，請求又拿到它也不保留 */
    @Test
    fun discard_請求進行中且拿到被捨棄的_不保留() = runTest {
        // Given
        val answer = CompletableDeferred<AiCredentialIssueResult>()
        val service = FakeBackendAiService { if (it == 1) answer.await() else makeIssued("example-token-$it") }
        val source = makeSource(service)
        val waiting = async { source.obtain(PROVIDER) }
        runCurrent()

        // When
        source.discard(PROVIDER, makeCredential("example-token-1"))
        answer.complete(makeIssued("example-token-1"))
        waiting.await()
        val next = source.obtain(PROVIDER)

        // Then
        assertEquals(makeAvailable("example-token-2"), next)
    }

    /**
     * 建立請求在測試的背景範圍執行的來源
     *
     * @param service 後端的替身
     * @param clock 現在時間的來源
     * @return 記憶體內沒有憑證的來源
     */
    private fun TestScope.makeSource(
        service: BackendAiService,
        clock: VirtualClock = VirtualClock(this),
    ): IssuedAiCredentialSource = IssuedAiCredentialSource(service, backgroundScope, clock)

    /**
     * 建立後端發放憑證的回應
     *
     * @param secret 憑證的內容
     * @param credentialType 憑證種類的原文
     * @param expiresAfterSeconds 幾秒後不可以再使用
     * @return 發放的回應
     */
    private fun makeIssued(
        secret: String,
        credentialType: String = "access_token",
        expiresAfterSeconds: Long = LIFETIME_SECONDS,
    ): AiCredentialIssueResult =
        AiCredentialIssueResult.Issued(IssuedAiCredential(credentialType, SecretText(secret), expiresAfterSeconds))

    /**
     * 建立憑證
     *
     * @param secret 憑證的內容
     * @param type 憑證的種類
     * @return 憑證
     */
    private fun makeCredential(
        secret: String,
        type: AiCredentialType = AiCredentialType.ACCESS_TOKEN,
    ): AiCredential = AiCredential(type, SecretText(secret))

    /**
     * 建立有憑證可用的結果
     *
     * @param secret 憑證的內容
     * @param type 憑證的種類
     * @return 有憑證可用的結果
     */
    private fun makeAvailable(
        secret: String,
        type: AiCredentialType = AiCredentialType.ACCESS_TOKEN,
    ): AiCredentialResult = AiCredentialResult.Available(makeCredential(secret, type), AiCredentialOrigin.ISSUED)

    /** 測試共用的固定值 */
    private companion object {

        /** 供應商代碼 */
        const val PROVIDER = "anthropic"

        /** 憑證從送出請求起可以使用的秒數 */
        const val LIFETIME_SECONDS = 3_540L
    }
}
