package com.leoho.buyledger.shared.presentation.aisummary

/** AI 摘要畫面交給父層的輸出 */
public sealed interface AiSummaryOutput {

    /** 要求關閉畫面，產生中的摘要已經停止 */
    public data object CloseRequested : AiSummaryOutput
}
