package com.leoho.buyledger.shared.network

import com.leoho.buyledger.shared.capabilities.SecretText

/** 要取得哪一種 App Check token */
public enum class AppCheckTokenKind {

    /** 可以重複使用，還沒過期時交回保存的那一個 */
    CACHED,

    /** 可以重複使用，要求 App Check 換新 */
    RENEWED,

    /** 有效時間較短，每次都是新的 */
    LIMITED_USE,
}

/** 取得 App Check token 的結果 */
public sealed interface AppCheckTokenResult {

    /**
     * 取得 token
     *
     * @property token 放進請求標頭的 token
     */
    public data class Issued(val token: SecretText) : AppCheckTokenResult

    /** 連不上 App Check 的伺服器 */
    public data object Unreachable : AppCheckTokenResult

    /** 其他原因給不出 token，例如裝置通不過驗證 */
    public data object Refused : AppCheckTokenResult
}

/**
 * 取得 App Check token 的能力，由 App 實作，只有後端的請求使用
 *
 * 實作不必設等待的上限，但被取消時要立刻返回
 */
public interface AppCheckTokenSource {

    /**
     * 取得一個 token
     *
     * @param kind 要取得哪一種
     * @return token 或給不出的原因
     */
    public suspend fun token(kind: AppCheckTokenKind): AppCheckTokenResult
}
