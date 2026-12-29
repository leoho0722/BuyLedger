package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.async
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.coroutines.cancellation.CancellationException
import kotlin.time.Clock
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds
import kotlin.time.Instant

/**
 * 決定 AI 摘要使用記憶體內的憑證，或向後端重新取得
 *
 * 整個 App 共用一份：同時開始的摘要才會共用一次請求。憑證只放在記憶體，App 結束就消失
 *
 * @property service 向後端取得憑證的平台能力
 * @property scope 執行請求的範圍，壽命和 App 相同：關閉一個視窗不會取消其他視窗正在等待的請求
 * @property clock 現在時間的來源
 */
public class IssuedAiCredentialSource(
    private val service: BackendAiService,
    private val scope: CoroutineScope,
    private val clock: Clock,
) {

    /** 保護 [kept]、[requests] 與 [CredentialRequest.rejected] */
    private val mutex = Mutex()

    /** 每個供應商保留的憑證 */
    private val kept = mutableMapOf<String, KeptCredential>()

    /** 每個供應商進行中的請求 */
    private val requests = mutableMapOf<String, CredentialRequest>()

    /**
     * 取得可以使用的憑證
     *
     * 記憶體內的憑證還能使用時直接回傳，否則向後端取得，最多等待 [MAXIMUM_WAIT]。超過時回報
     * [NetworkFailure.Transport]，請求繼續執行，之後拿到的憑證留給下一次
     *
     * @param providerId 供應商代碼
     * @return 憑證或失敗的類別
     * @throws CancellationException 呼叫端被取消時；請求照常進行
     */
    public suspend fun obtain(providerId: String): AiCredentialResult = resolve(providerId, rejected = null)

    /**
     * 供應商拒絕憑證之後換一個新的，每個摘要只呼叫一次
     *
     * 只用在供應商回報驗證失敗；沒有權限時換新也不會成功。換到的憑證又被拒絕時改呼叫 [discard]
     *
     * @param providerId 供應商代碼
     * @param rejected 被拒絕的憑證
     * @return 和 [rejected] 不同的憑證，或失敗的類別
     * @throws CancellationException 呼叫端被取消時；請求照常進行
     */
    public suspend fun replace(providerId: String, rejected: AiCredential): AiCredentialResult {
        val result = resolve(providerId, rejected)
        return if (result is AiCredentialResult.Available && result.credential == rejected) {
            AiCredentialResult.Failed(NetworkFailure.InvalidKey)
        } else {
            result
        }
    }

    /**
     * 捨棄被供應商拒絕的憑證，不向後端取得新的
     *
     * 用在 [replace] 換到的憑證又被拒絕時：留著它，下一次摘要會先用一次已知無效的憑證
     *
     * @param providerId 供應商代碼
     * @param rejected 被拒絕的憑證
     * @throws CancellationException 呼叫端被取消時
     */
    public suspend fun discard(providerId: String, rejected: AiCredential) {
        mutex.withLock {
            if (kept[providerId]?.credential == rejected) kept.remove(providerId)
            requests[providerId]?.let { it.rejected += rejected }
        }
    }

    /**
     * 使用記憶體內的憑證，或等待向後端的請求
     *
     * @param providerId 供應商代碼
     * @param rejected 不可以再使用的憑證；沒有時為 `null`
     * @return 憑證或失敗的類別
     * @throws CancellationException 呼叫端被取消時；請求照常進行
     */
    private suspend fun resolve(providerId: String, rejected: AiCredential?): AiCredentialResult {
        val request = mutex.withLock {
            val current = kept[providerId]
            if (current != null && current.credential != rejected && current.isUsable(clock.now())) {
                return AiCredentialResult.Available(current.credential, AiCredentialOrigin.ISSUED)
            }
            kept.remove(providerId)
            val request = requests.getOrPut(providerId) { startRequest(providerId) }
            if (rejected != null) request.rejected += rejected
            request
        }
        return withTimeoutOrNull(MAXIMUM_WAIT) { request.awaitResult() }
            ?: AiCredentialResult.Failed(NetworkFailure.Transport)
    }

    /**
     * 開始一次請求，完成後保留拿到的憑證
     *
     * 呼叫時要持有 [mutex]：請求完成時才能確定自己已經在 [requests] 內
     *
     * @param providerId 供應商代碼
     * @return 進行中的請求
     */
    private fun startRequest(providerId: String): CredentialRequest {
        val rejected = mutableSetOf<AiCredential>()
        val result = scope.async {
            val requestedAt = clock.now()
            val answer = service.issueCredentialOrFailure(providerId)
            val result = answer.toResult()
            mutex.withLock {
                requests.remove(providerId)
                if (answer is AiCredentialIssueResult.Issued &&
                    result is AiCredentialResult.Available &&
                    result.credential !in rejected
                ) {
                    val lifetime = answer.credential.expiresAfterSeconds.seconds
                    kept[providerId] = KeptCredential(result.credential, requestedAt, lifetime)
                }
            }
            result
        }
        return CredentialRequest(result, rejected)
    }

    /**
     * 判讀憑證的種類
     *
     * @return 憑證或失敗的類別；種類不認得時是 [AiCredentialResult.NotOffered]
     */
    private fun AiCredentialIssueResult.toResult(): AiCredentialResult = when (this) {
        is AiCredentialIssueResult.Issued -> when (val type = AiCredentialType.find(credential.type)) {
            null -> AiCredentialResult.NotOffered
            else -> AiCredentialResult.Available(AiCredential(type, credential.secret), AiCredentialOrigin.ISSUED)
        }

        AiCredentialIssueResult.NotOffered -> AiCredentialResult.NotOffered

        is AiCredentialIssueResult.Failed -> AiCredentialResult.Failed(failure)
    }

    /**
     * 進行中的請求
     *
     * @property result 請求的結果
     * @property rejected 等待期間知道已經被供應商拒絕的憑證，拿到其中一個時不保留
     */
    private class CredentialRequest(
        private val result: Deferred<AiCredentialResult>,
        val rejected: MutableSet<AiCredential>,
    ) {

        /**
         * 等待請求的結果
         *
         * @return 請求的結果；App 的範圍已經結束時是 [NetworkFailure.Unclassified]
         * @throws CancellationException 呼叫端被取消時；請求照常進行
         */
        suspend fun awaitResult(): AiCredentialResult {
            // `await` 會把請求的取消丟給沒有被取消的呼叫端，摘要會無聲結束
            result.join()
            return if (result.isCancelled) {
                AiCredentialResult.Failed(NetworkFailure.Unclassified)
            } else {
                result.await()
            }
        }
    }

    /**
     * 記憶體內的憑證
     *
     * @property credential 憑證
     * @property requestedAt 送出請求的時刻
     * @property lifetime 從 [requestedAt] 起可以使用多久
     */
    private class KeptCredential(
        val credential: AiCredential,
        private val requestedAt: Instant,
        private val lifetime: Duration,
    ) {

        /**
         * 是否可以用來開始新的摘要
         *
         * @param now 現在時間
         * @return 剩餘時間足夠時為 `true`；時鐘被調到 [requestedAt] 之前時無法判斷，為 `false`
         */
        fun isUsable(now: Instant): Boolean {
            val age = now - requestedAt
            return age >= Duration.ZERO && lifetime - age >= MINIMUM_REMAINING
        }
    }

    /** 使用憑證的時間規則 */
    private companion object {

        /** 等待憑證的上限，超過時不佔用摘要自己的時間 */
        val MAXIMUM_WAIT = 20.seconds

        /** 開始新的摘要時至少要剩下的時間，避免產生到一半失效 */
        val MINIMUM_REMAINING = 60.seconds
    }
}
