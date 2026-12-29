package com.leoho.buyledger.platform.backend

import com.google.android.gms.common.api.ApiException
import com.google.android.play.core.integrity.model.IntegrityErrorCode
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.coremodel.callPlatform
import com.leoho.buyledger.shared.network.AppCheckTokenKind
import com.leoho.buyledger.shared.network.AppCheckTokenResult
import com.leoho.buyledger.shared.network.AppCheckTokenSource
import java.io.IOException

/**
 * 取得 App Check token，並把失敗分成連不上與給不出兩種
 *
 * @property fetcher 向 App Check 要求 token；沒有 Firebase 的設定時為 `null`，這時每次都給不出 token
 * @property logWarning 記錄失敗，只寫錯誤的種類與代碼
 */
internal class DeviceAppCheckTokenSource(
    private val fetcher: AppCheckTokenFetcher?,
    private val logWarning: (String) -> Unit,
) : AppCheckTokenSource {

    /**
     * 取得一個 token
     *
     * @param kind 要取得哪一種
     * @return token 或給不出的原因
     */
    override suspend fun token(kind: AppCheckTokenKind): AppCheckTokenResult {
        if (fetcher == null) {
            logWarning("沒有 Firebase 的設定，不能取得 App Check token")
            return AppCheckTokenResult.Refused
        }
        return callPlatform(onFailure = ::failure) {
            val token = when (kind) {
                AppCheckTokenKind.CACHED -> fetcher.fetchReusable(isRenewed = false)
                AppCheckTokenKind.RENEWED -> fetcher.fetchReusable(isRenewed = true)
                AppCheckTokenKind.LIMITED_USE -> fetcher.fetchLimitedUse()
            }
            AppCheckTokenResult.Issued(SecretText(token))
        }
    }

    /**
     * 記錄錯誤並分類；只有確定是網路的問題才請使用者檢查網路
     *
     * @param error App Check 或 Play Integrity 丟出的錯誤
     * @return 連不上伺服器，或其他給不出 token 的原因
     */
    private fun failure(error: Throwable): AppCheckTokenResult {
        // Play Integrity 的錯誤也是 `ApiException`，代碼和 Google Play services 的不重複；
        // App Check 拒絕時只在訊息裡寫狀態碼，訊息的其他部分是伺服器的回應，不記錄
        val code = (error as? ApiException)?.statusCode
            ?: statusCodePattern
                .find(error.message.orEmpty())
                ?.groupValues
                ?.get(1)
                ?.toInt()
        logWarning("取得 App Check token 失敗：${error.javaClass.simpleName}，代碼 ${code ?: "無"}")
        return if (error is IOException || code == IntegrityErrorCode.NETWORK_ERROR) {
            AppCheckTokenResult.Unreachable
        } else {
            AppCheckTokenResult.Refused
        }
    }

    /** 讀取錯誤的方式 */
    private companion object {

        /** App Check 的伺服器拒絕時，訊息裡的 HTTP 狀態碼 */
        val statusCodePattern = Regex("""\bcode: (\d{3})\b""")
    }
}
