package com.leoho.buyledger.shared.presentation.aisummary

/** AI 摘要畫面處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface AISummaryIntent {

    /** 使用者要求重試，清除目前的內容再重新產生 */
    public data object RetryRequested : AISummaryIntent

    /** 使用者點選關閉，停止產生並要求關閉畫面 */
    public data object CloseTapped : AISummaryIntent
}

/** 開始產生摘要，Store 建立後立刻送出一次 */
internal data object Started : AISummaryIntent

/**
 * 收到一段摘要
 *
 * @property text 接在目前摘要後面的文字
 */
internal data class SummaryTextReceived(val text: String) : AISummaryIntent

/** 換了憑證重新產生，清除上一次請求收到的文字 */
internal data object SummaryRestarted : AISummaryIntent

/**
 * 摘要結束，而且收到空白以外的內容
 *
 * @property isTruncated 是否因為達到時間上限而中途停止
 */
internal data class SummaryFinished(val isTruncated: Boolean) : AISummaryIntent

/**
 * 摘要失敗
 *
 * @property reason 失敗的原因
 */
internal data class SummaryFailed(val reason: AISummaryFailure) : AISummaryIntent
