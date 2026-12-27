package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.NetworkFailure

/**
 * AI 摘要畫面的狀態；不含摘要指令與憑證
 *
 * @property summaryText 目前收到的摘要 (Markdown)；失敗時保留已經收到的部分
 * @property phase 產生摘要的進度
 */
public data class AiSummaryState(val summaryText: String, val phase: AiSummaryPhase)

/** 產生摘要的進度 */
public sealed interface AiSummaryPhase {

    /** 產生中，還沒收到文字時也是這個值 */
    public data object Streaming : AiSummaryPhase

    /**
     * 已經結束，摘要有空白以外的內容
     *
     * @property isTruncated 是否因為達到時間上限而中途停止，後面的內容沒有收到
     */
    public data class Finished(val isTruncated: Boolean) : AiSummaryPhase

    /**
     * 沒有完成摘要
     *
     * @property reason 失敗的原因
     */
    public data class Failed(val reason: AiSummaryFailure) : AiSummaryPhase {

        /** 是否提供重試；後端不再提供時重試也不會成功 */
        public val canRetry: Boolean
            get() = reason != AiSummaryFailure.NotOffered
    }
}

/** 摘要失敗的原因 */
public sealed interface AiSummaryFailure {

    /** 後端不再對這個版本的 App 提供，沒有送出請求 */
    public data object NotOffered : AiSummaryFailure

    /** 供應商拒絕使用者自己的金鑰，或沒有給它需要的權限；只有使用者能更換，不改用後端發放的憑證 */
    public data object OwnKeyRejected : AiSummaryFailure

    /**
     * 取得憑證或產生摘要時失敗
     *
     * @property failure 失敗的類別
     */
    public data class Service(val failure: NetworkFailure) : AiSummaryFailure

    /** 結束或達到時間上限時，沒有收到空白以外的內容 */
    public data object EmptySummary : AiSummaryFailure
}
