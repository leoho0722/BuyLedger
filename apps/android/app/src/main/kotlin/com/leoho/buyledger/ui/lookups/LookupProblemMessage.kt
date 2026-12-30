package com.leoho.buyledger.ui.lookups

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem
import com.leoho.buyledger.ui.designsystem.BLFormProblem
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 表單沒有存成功的原因；內容在別處改過時可以載入最新的內容
 *
 * @param problem 沒有存成功的原因；沒有時不顯示，也不佔空間
 * @param saveFailedId 儲存失敗的說明，每種表單不同
 * @param onReload 載入最新的內容；表單不會遇到這種情況時為 `null`，不顯示按鈕
 */
@Composable
internal fun LookupProblemMessage(
    problem: LookupFormProblem?,
    @StringRes saveFailedId: Int,
    onReload: (() -> Unit)? = null,
) {
    var spokenProblem by remember { mutableStateOf(problem) }
    // 重新載入時先變回原本的原因，已經朗讀過，不再朗讀一次
    val isReloading = spokenProblem == LookupFormProblem.RELOAD_FAILED &&
        problem == LookupFormProblem.CHANGED_ELSEWHERE
    SideEffect { if (!isReloading) spokenProblem = problem }

    val canReload = when (problem) {
        LookupFormProblem.CHANGED_ELSEWHERE, LookupFormProblem.RELOAD_FAILED -> true
        LookupFormProblem.SAVE_FAILED, LookupFormProblem.REMOVED_ELSEWHERE, null -> false
    }
    val messageId = when (problem) {
        LookupFormProblem.SAVE_FAILED -> saveFailedId
        LookupFormProblem.CHANGED_ELSEWHERE -> R.string.common_general_message_content_changed_elsewhere
        LookupFormProblem.REMOVED_ELSEWHERE -> R.string.common_general_message_content_removed_elsewhere
        LookupFormProblem.RELOAD_FAILED -> R.string.common_general_message_latest_content_not_loaded
        null -> null
    }
    BLFormProblem(
        message = messageId?.let { stringResource(it) },
        isSpoken = !isReloading,
        actionLabel = stringResource(R.string.common_general_label_load_latest_content).takeIf { canReload },
        onAction = onReload,
    )
}

/** 儲存失敗與可以重新載入的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun LookupProblemMessagePreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            LookupProblemMessage(LookupFormProblem.SAVE_FAILED, R.string.orders_lookup_message_item_addition_failed)
            LookupProblemMessage(
                problem = LookupFormProblem.CHANGED_ELSEWHERE,
                saveFailedId = R.string.orders_lookup_message_payment_method_update_failed,
                onReload = {},
            )
        }
    }
}
