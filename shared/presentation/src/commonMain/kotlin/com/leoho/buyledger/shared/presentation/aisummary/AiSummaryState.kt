package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.NetworkFailure

/**
 * AI 摘要畫面的狀態；不含摘要指令與金鑰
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
     * 沒有完成摘要，可以重試
     *
     * @property reason 失敗的原因
     */
    public data class Failed(val reason: AiSummaryFailure) : AiSummaryPhase
}

/** 摘要失敗的原因 */
public sealed interface AiSummaryFailure {

    /** 供應商的金鑰沒有設定，沒有送出請求 */
    public data object NotConfigured : AiSummaryFailure

    /**
     * 供應商或網路回報失敗
     *
     * @property failure 失敗的類別
     */
    public data class Service(val failure: NetworkFailure) : AiSummaryFailure

    /** 結束或達到時間上限時，沒有收到空白以外的內容 */
    public data object EmptySummary : AiSummaryFailure

    /** 無法分類的失敗 */
    public data object Unknown : AiSummaryFailure
}
