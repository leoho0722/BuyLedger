package com.leoho.buyledger.ui.launch

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchResolutionOption
import com.leoho.buyledger.shared.data.LaunchFailure
import com.leoho.buyledger.shared.data.LaunchFailureReason
import com.leoho.buyledger.shared.data.LaunchResolution
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.LaunchPhase
import com.leoho.buyledger.ui.designsystem.AnnouncedBanner
import com.leoho.buyledger.ui.designsystem.BLConfirmDialog
import com.leoho.buyledger.ui.designsystem.BLDialogAction
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKBannerTone
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKButtonVariant
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 說明帳本不能使用的原因，再依序列出可以做的事：不會改變帳本的在前，移開帳本在後
 *
 * @param phase 原因與可以選的處置
 * @param isScreenLockMissing 沒有通過驗證是不是因為裝置沒有設定螢幕鎖定
 * @param onIntent 送出 App 層級的意圖
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun LedgerFailureScreen(
    phase: LaunchPhase.NeedsResolution,
    isScreenLockMissing: Boolean,
    onIntent: (AppSessionIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    val explanation = phase.details.explanation
    val failure = remember(explanation) {
        checkNotNull(LaunchFailure.decode(explanation))
    }
    var executionCount by remember { mutableIntStateOf(0) }
    val execute: (AppSessionIntent) -> Unit = {
        executionCount += 1
        onIntent(it)
    }
    LaunchScreenColumn(modifier) {
        FailureHeader(failure.reason)
        if (phase.details.hasFailedResolution && !phase.hasFailedUnlock && phase.resolvingCode == null) {
            // 很快就再次失敗時，畫面可能沒有經過執行中的狀態，所以每次執行都換一個，才會再朗讀
            key(executionCount) { FailureBanner(unfinishedMessage(phase, failure)) }
        }
        phase.details.resolutions.forEach { option ->
            val selection = AppSessionIntent.ResolutionSelected(option.code)
            when (checkNotNull(LaunchResolution.find(option.code))) {
                // 這兩種還要再確認一次才執行
                LaunchResolution.MOVE_ASIDE -> Section(R.string.launch_block_button_confirm_move_aside) {
                    SectionMessage(R.string.launch_block_message_original_files_kept)
                    EmptyLedgerAction(
                        labelId = R.string.launch_block_button_move_aside,
                        phase = phase,
                        isScreenLockMissing = isScreenLockMissing,
                        onSelect = { onIntent(selection) },
                    )
                }

                LaunchResolution.START_EMPTY -> EmptyLedgerAction(
                    labelId = R.string.launch_block_button_start_empty,
                    phase = phase,
                    isScreenLockMissing = isScreenLockMissing,
                    onSelect = { onIntent(selection) },
                )

                LaunchResolution.RETRY -> LKButton(
                    label = stringResource(R.string.common_action_button_retry),
                    onClick = { execute(selection) },
                    enabled = phase.resolvingCode == null,
                    fullWidth = true,
                )
            }
        }
    }
    if (phase.confirmation != null) {
        EmptyLedgerConfirmation(
            isLedgerMissing = failure.reason == LaunchFailureReason.MISSING,
            onConfirm = { execute(AppSessionIntent.ResolutionConfirmed) },
            onCancel = { onIntent(AppSessionIntent.ConfirmationCancelled) },
        )
    }
}

/**
 * 從空白帳本開始之前的確認；帳本不見時沒有檔案會移開，所以只說明會建立空白帳本
 *
 * @param isLedgerMissing 帳本是不是不見了
 * @param onConfirm 使用者同意
 * @param onCancel 使用者取消
 */
@Composable
private fun EmptyLedgerConfirmation(
    isLedgerMissing: Boolean,
    onConfirm: () -> Unit,
    onCancel: () -> Unit,
) {
    val (titleId, messageId, confirmId) = if (isLedgerMissing) {
        Triple(
            R.string.launch_block_label_confirm_start_empty_ledger,
            R.string.launch_block_message_confirm_start_empty_ledger,
            R.string.launch_block_button_start_empty,
        )
    } else {
        Triple(
            R.string.launch_block_label_confirm_move_aside,
            R.string.launch_block_message_confirm_move_aside_then_empty,
            R.string.launch_block_button_confirm_move_aside,
        )
    }
    BLConfirmDialog(
        title = stringResource(titleId),
        message = stringResource(messageId),
        actions = listOf(BLDialogAction(stringResource(confirmId), isDestructive = true, onClick = onConfirm)),
        cancelLabel = stringResource(R.string.common_action_cancel),
        onCancel = onCancel,
    )
}

/**
 * 標題與不能使用的原因
 *
 * @param reason 不能使用的原因
 */
@Composable
private fun FailureHeader(reason: LaunchFailureReason) {
    val (titleId, messageId) = when (reason) {
        // 寫不進紀錄只有 iOS 會回報，文字和 iOS 相同
        LaunchFailureReason.UNREADABLE, LaunchFailureReason.RECORD_NOT_WRITTEN ->
            R.string.launch_block_label_ledger_not_opened to R.string.launch_block_message_shared_unreadable

        LaunchFailureReason.DAMAGED ->
            R.string.launch_block_label_ledger_needs_attention to R.string.launch_block_message_shared_damaged

        LaunchFailureReason.OPENING_INTERRUPTED ->
            R.string.launch_block_label_opening_interrupted to
                R.string.launch_block_message_ledger_opening_interrupted

        LaunchFailureReason.MISSING ->
            R.string.launch_block_label_ledger_missing to R.string.launch_block_message_ledger_missing

        LaunchFailureReason.NOT_UPGRADED ->
            R.string.launch_block_label_ledger_not_updated to R.string.launch_block_message_ledger_not_updated

        LaunchFailureReason.NEWER_SCHEMA ->
            R.string.launch_block_label_newer_version_required to R.string.launch_block_message_newer_state

        LaunchFailureReason.NOT_CREATED ->
            R.string.launch_block_label_ledger_not_created to R.string.launch_block_message_ledger_not_created
    }
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
        Text(
            text = stringResource(titleId),
            modifier = Modifier.semantics { heading() },
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.title1,
        )
        Text(stringResource(messageId), color = LKTheme.colors.textSecondary, style = LKTheme.typography.body)
    }
}

/**
 * 之後會從空白帳本開始的按鈕，上方說明沒有通過驗證的原因
 *
 * @param labelId 按鈕的字串資源
 * @param phase 解鎖的結果與正在執行的處置
 * @param isScreenLockMissing 沒有通過驗證是不是因為裝置沒有設定螢幕鎖定，要先設定才能執行
 * @param onSelect 使用者選了這個處置，之後會再確認一次
 */
@Composable
private fun EmptyLedgerAction(
    @StringRes labelId: Int,
    phase: LaunchPhase.NeedsResolution,
    isScreenLockMissing: Boolean,
    onSelect: () -> Unit,
) {
    if (phase.hasFailedUnlock) {
        FailureBanner(
            if (isScreenLockMissing) {
                R.string.app_lock_message_screen_lock_required
            } else {
                R.string.settings_preference_message_authentication_not_completed
            },
        )
    }
    LKButton(
        label = stringResource(labelId),
        onClick = onSelect,
        variant = LKButtonVariant.Destructive,
        enabled = phase.resolvingCode == null,
        fullWidth = true,
    )
}

/**
 * 剛才的操作沒有做完的說明
 *
 * 移開還沒做完時，重新開啟 App 會接著移開，按重試則會取消移開，所以要說明兩者的差別
 *
 * @param phase 可以選的處置
 * @param failure 不能使用的原因
 * @return 說明的字串資源
 */
@StringRes
private fun unfinishedMessage(phase: LaunchPhase.NeedsResolution, failure: LaunchFailure): Int {
    val canRetry = phase.details.resolutions.any { it.code == LaunchResolution.RETRY.code }
    return when {
        !failure.hasUnfinishedMove -> R.string.launch_block_message_action_unfinished
        canRetry -> R.string.launch_block_message_move_unfinished_retry
        else -> R.string.launch_block_message_move_unfinished
    }
}

/**
 * 剛才的操作沒有做完
 *
 * @param messageId 說明的字串資源
 */
@Composable
private fun FailureBanner(@StringRes messageId: Int) {
    AnnouncedBanner(stringResource(messageId), LKBannerTone.Danger)
}

/**
 * 一個選項的卡片
 *
 * @param titleId 標題的字串資源
 * @param content 標題下方的內容
 */
@Composable
private fun Section(@StringRes titleId: Int, content: @Composable ColumnScope.() -> Unit) {
    LKCard(Modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            Text(
                text = stringResource(titleId),
                modifier = Modifier.semantics { heading() },
                color = LKTheme.colors.textPrimary,
                style = LKTheme.typography.headline,
            )
            content()
        }
    }
}

/**
 * 選項的說明
 *
 * @param messageId 說明的字串資源
 */
@Composable
private fun SectionMessage(@StringRes messageId: Int) {
    Text(stringResource(messageId), color = LKTheme.colors.textSecondary, style = LKTheme.typography.callout)
}

/**
 * 預覽使用的階段
 *
 * @param failure 不能使用的原因
 * @param hasFailedResolution 上一次是否沒有做完
 * @return 沒有進行中工作的階段
 */
private fun makePreviewPhase(failure: LaunchFailure, hasFailedResolution: Boolean) = LaunchPhase.NeedsResolution(
    LaunchReadiness.NeedsResolution(
        resolutions = failure.reason.choices.map { (resolution) ->
            LaunchResolutionOption(
                code = resolution.code,
                needsConfirmation = resolution.startsEmptyLedger,
                needsUnlock = resolution.startsEmptyLedger,
            )
        },
        explanation = failure.encode(),
        hasFailedResolution = hasFailedResolution,
        offersMigrationStatus = false,
        hidesContentWhileLocked = false,
    ),
)

/** 檔案毀損的預覽 */
@PreviewLightDark
@Composable
internal fun LedgerFailureScreenDamagedPreview() {
    LKTheme {
        LedgerFailureScreen(
            phase = makePreviewPhase(
                failure = LaunchFailure(LaunchFailureReason.DAMAGED, hasUnfinishedMove = false),
                hasFailedResolution = false,
            ),
            isScreenLockMissing = false,
            onIntent = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas),
        )
    }
}

/** 這次打不開，重試之後仍打不開的預覽 */
@PreviewLightDark
@Composable
internal fun LedgerFailureScreenUnreadablePreview() {
    LKTheme {
        LedgerFailureScreen(
            phase = makePreviewPhase(
                failure = LaunchFailure(LaunchFailureReason.UNREADABLE, hasUnfinishedMove = false),
                hasFailedResolution = true,
            ),
            isScreenLockMissing = false,
            onIntent = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas),
        )
    }
}

/** 連續多次在開啟帳本途中結束的預覽 */
@PreviewLightDark
@Composable
internal fun LedgerFailureScreenInterruptedPreview() {
    LKTheme {
        LedgerFailureScreen(
            phase = makePreviewPhase(
                failure = LaunchFailure(LaunchFailureReason.OPENING_INTERRUPTED, hasUnfinishedMove = false),
                hasFailedResolution = false,
            ),
            isScreenLockMissing = false,
            onIntent = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas),
        )
    }
}

/** 帳本不見了的預覽 */
@PreviewLightDark
@Composable
internal fun LedgerFailureScreenMissingPreview() {
    LKTheme {
        LedgerFailureScreen(
            phase = makePreviewPhase(
                failure = LaunchFailure(LaunchFailureReason.MISSING, hasUnfinishedMove = false),
                hasFailedResolution = false,
            ),
            isScreenLockMissing = false,
            onIntent = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas),
        )
    }
}

/** 帳本沒有更新完成的預覽 */
@PreviewLightDark
@Composable
internal fun LedgerFailureScreenNotUpgradedPreview() {
    LKTheme {
        LedgerFailureScreen(
            phase = makePreviewPhase(
                failure = LaunchFailure(LaunchFailureReason.NOT_UPGRADED, hasUnfinishedMove = false),
                hasFailedResolution = false,
            ),
            isScreenLockMissing = false,
            onIntent = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas),
        )
    }
}

/** 建立不出帳本的預覽 */
@PreviewLightDark
@Composable
internal fun LedgerFailureScreenNotCreatedPreview() {
    LKTheme {
        LedgerFailureScreen(
            phase = makePreviewPhase(
                failure = LaunchFailure(LaunchFailureReason.NOT_CREATED, hasUnfinishedMove = false),
                hasFailedResolution = false,
            ),
            isScreenLockMissing = false,
            onIntent = {},
            modifier = Modifier.background(LKTheme.colors.bgCanvas),
        )
    }
}
