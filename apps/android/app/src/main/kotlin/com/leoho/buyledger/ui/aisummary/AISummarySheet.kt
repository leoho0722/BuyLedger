package com.leoho.buyledger.ui.aisummary

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryFailure
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryIntent
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryPhase
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryState
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLMarkdownText
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKBanner
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKButtonVariant
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 內容佔 sheet 可用高度的比例；高度固定，文字變長時 sheet 才不會跟著變高 */
private const val SHEET_HEIGHT_FRACTION = 0.85f

/**
 * AI 摘要的內容：資料傳送的揭露、摘要或目前的進度，以及關閉按鈕
 *
 * 標準字級只捲動摘要，揭露一直看得到；大字級整頁一起捲動，揭露才不會佔滿畫面
 *
 * @param state 要顯示的摘要與進度
 * @param onIntent 送出畫面的意圖
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun AISummarySheet(
    state: AISummaryState,
    onIntent: (AISummaryIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier.fillMaxWidth().fillMaxHeight(SHEET_HEIGHT_FRACTION),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
    ) {
        val onRetry = { onIntent(AISummaryIntent.RetryRequested) }
        val contentModifier = Modifier.weight(1f)
        if (usesStackedLayout()) {
            Column(
                modifier = contentModifier.fillMaxWidth().verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                DataTransferDisclosure()
                AISummaryContent(state, onRetry)
            }
        } else {
            DataTransferDisclosure()
            if (state.isShowingSummary) {
                Column(contentModifier.fillMaxWidth().verticalScroll(rememberScrollState())) {
                    AISummaryContent(state, onRetry)
                }
            } else {
                BLCenteredContent(PaddingValues(LKSpacing.spacing0), contentModifier) {
                    AISummaryContent(state, onRetry)
                }
            }
        }
        LKButton(
            label = stringResource(R.string.common_action_label_close),
            onClick = { onIntent(AISummaryIntent.CloseTapped) },
            variant = LKButtonVariant.Tonal,
            fullWidth = true,
        )
    }
}

/** 是否顯示摘要的文字；失敗時不顯示已經收到的部分 */
private val AISummaryState.isShowingSummary: Boolean
    get() = phase !is AISummaryPhase.Failed && summaryText.isNotEmpty()

/** 送出的內容與去向；一開啟就送出，所以每一種進度都顯示，而且不能關閉 */
@Composable
private fun DataTransferDisclosure() {
    LKBanner(stringResource(R.string.ai_summary_message_current_lists_product))
}

/**
 * 失敗的說明、分析中或摘要，三者擇一
 *
 * @param state 要顯示的摘要與進度
 * @param onRetry 清掉內容重新產生
 */
@Composable
private fun AISummaryContent(state: AISummaryState, onRetry: () -> Unit) {
    val phase = state.phase
    when {
        phase is AISummaryPhase.Failed -> {
            val text = aiSummaryFailureText(phase.reason)
            BLLoadFailure(
                title = stringResource(R.string.ai_summary_label_summary_failed),
                message = stringResource(text.messageId, *text.arguments.toTypedArray()),
                onRetry = onRetry.takeIf { phase.canRetry },
            )
        }

        state.summaryText.isEmpty() -> AnalyzingIndicator()

        else -> SummaryText(state.summaryText, phase)
    }
}

/** 還沒收到文字時的進度 */
@Composable
private fun AnalyzingIndicator() {
    val message = stringResource(R.string.ai_summary_label_ai_analyzing_item)
    Column(
        modifier = Modifier.padding(LKSpacing.spacing24),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        // 旁邊的文字會朗讀
        LKSpinner(contentDescription = message, modifier = Modifier.clearAndSetSemantics {})
        Text(
            text = message,
            color = LKTheme.colors.textSecondary,
            textAlign = TextAlign.Center,
            style = LKTheme.typography.subhead,
        )
    }
}

/**
 * 摘要，以及產生中、截斷與 AI 生成內容的說明
 *
 * @param text 目前收到的 Markdown
 * @param phase 產生摘要的進度，不會是失敗
 */
@Composable
private fun SummaryText(text: String, phase: AISummaryPhase) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
        BLMarkdownText(text)
        when (phase) {
            AISummaryPhase.Streaming -> GeneratingIndicator()

            is AISummaryPhase.Finished -> {
                if (phase.isTruncated) {
                    Text(
                        text = stringResource(R.string.ai_summary_message_ai_summary_time_limit_reached),
                        color = LKTheme.colors.textSecondary,
                        style = LKTheme.typography.footnote,
                    )
                }
                AIContentNotice()
            }

            is AISummaryPhase.Failed -> Unit
        }
    }
}

/** 還在收取文字的說明 */
@Composable
private fun GeneratingIndicator() {
    val message = stringResource(R.string.ai_summary_label_generating)
    Row(
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // 旁邊的文字會朗讀
        LKSpinner(contentDescription = message, modifier = Modifier.size(LKSize.iconMd).clearAndSetSemantics {})
        Text(message, color = LKTheme.colors.textSecondary, style = LKTheme.typography.footnote)
    }
}

/** 內容由 AI 產生、可能有錯的提醒 */
@Composable
private fun AIContentNotice() {
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        Row(
            modifier = Modifier
                .background(LKTheme.colors.bgSubtle, LKShapes.lg)
                .padding(horizontal = LKSpacing.spacing12, vertical = LKSpacing.spacing8),
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(
                imageVector = BLIcons.Sparkles,
                contentDescription = null,
                modifier = Modifier.size(LKSize.iconSm),
                tint = LKTheme.colors.textSecondary,
            )
            Text(
                text = stringResource(R.string.ai_summary_message_content_generated_ai),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.caption,
            )
        }
    }
}

/** 完成的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun AISummarySheetFinishedPreview() {
    AISummaryPreviewContent(
        AISummaryState("## 商品明細總結\n\n- **熱門品項**：粉底液 12 件", AISummaryPhase.Finished(isTruncated = true)),
    )
}

/** 產生中的預覽 */
@PreviewLightDark
@Composable
internal fun AISummarySheetStreamingPreview() {
    AISummaryPreviewContent(AISummaryState("## 商品明細總結", AISummaryPhase.Streaming))
}

/** 還沒收到文字的預覽 */
@PreviewLightDark
@Composable
internal fun AISummarySheetAnalyzingPreview() {
    AISummaryPreviewContent(AISummaryState(summaryText = "", phase = AISummaryPhase.Streaming))
}

/** 失敗的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun AISummarySheetFailedPreview() {
    AISummaryPreviewContent(
        AISummaryState(
            summaryText = "",
            phase = AISummaryPhase.Failed(AISummaryFailure.Service(NetworkFailure.Transport)),
        ),
    )
}

/** 自己的金鑰被拒絕的預覽，說明最長；標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun AISummarySheetOwnKeyRejectedPreview() {
    AISummaryPreviewContent(
        AISummaryState(summaryText = "", phase = AISummaryPhase.Failed(AISummaryFailure.OwnKeyRejected)),
    )
}

/**
 * 預覽共用的 sheet 內容，沒有任何動作
 *
 * @param state 要顯示的摘要與進度
 */
@Composable
private fun AISummaryPreviewContent(state: AISummaryState) {
    LKTheme {
        AISummarySheet(
            state = state,
            onIntent = {},
            modifier = Modifier.background(LKTheme.colors.bgElevated).padding(LKSpacing.spacing20),
        )
    }
}
