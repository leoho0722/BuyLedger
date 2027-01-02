package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchResolutionOption

/**
 * 套用平台送出的啟動準備結果；收到結果就代表沒有處置在執行
 *
 * 原因和內容都沒變時保留畫面上開著的確認訊息與狀態頁，否則整個換新
 *
 * @param readiness 目前的結果
 * @return 新的狀態；已經要求重新啟動 App 時狀態不變
 */
internal fun AppSessionState.receivingReadiness(readiness: LaunchReadiness): AppSessionState {
    // 這個行程的資料檔案已經搬走，之後的任何結果都不能再使用
    if (phase == LaunchPhase.RelaunchRequired) return this
    val next = when (readiness) {
        is LaunchReadiness.Preparing -> LaunchPhase.Preparing(readiness.isUpdatingData)

        is LaunchReadiness.NeedsResolution -> (phase as? LaunchPhase.NeedsResolution)
            ?.takeIf { it.details == readiness }
            ?.copy(resolvingCode = null)
            ?: LaunchPhase.NeedsResolution(readiness)

        LaunchReadiness.RelaunchRequired -> LaunchPhase.RelaunchRequired

        is LaunchReadiness.DataAvailable -> LaunchPhase.DataAvailable
    }
    return copy(phase = next, legacyData = (readiness as? LaunchReadiness.DataAvailable)?.legacyData)
}

/**
 * 目前的狀態對應的啟動準備結果
 *
 * @return 套用後會得到目前階段的結果
 */
internal fun AppSessionState.launchReadiness(): LaunchReadiness = when (val current = phase) {
    is LaunchPhase.Preparing -> LaunchReadiness.Preparing(current.isUpdatingData)
    is LaunchPhase.NeedsResolution -> current.details
    LaunchPhase.RelaunchRequired -> LaunchReadiness.RelaunchRequired
    LaunchPhase.DataAvailable -> LaunchReadiness.DataAvailable(checkNotNull(legacyData) { "缺少舊資料的狀態" })
}

/**
 * 使用者選了一個處置
 *
 * @param code 處置代碼
 * @return 需要確認時顯示確認訊息，否則繼續執行；沒有列出這個處置或正在執行時狀態不變
 */
internal fun AppSessionState.selectingResolution(code: String): SessionStep {
    val prompt = idlePrompt() ?: return SessionStep(this)
    val option = prompt.details.resolutions.firstOrNull { it.code == code } ?: return SessionStep(this)
    val selected = prompt.copy(hasFailedUnlock = false)
    return if (option.needsConfirmation) {
        SessionStep(copy(phase = selected.copy(confirmation = option)))
    } else {
        copy(phase = selected).proceeding(selected, option)
    }
}

/**
 * 使用者在確認訊息同意執行
 *
 * @return 關閉確認訊息並繼續執行；沒有等待確認的處置時狀態不變
 */
internal fun AppSessionState.confirmingResolution(): SessionStep {
    val prompt = idlePrompt() ?: return SessionStep(this)
    val option = prompt.confirmation ?: return SessionStep(this)
    val confirmed = prompt.copy(confirmation = null)
    return copy(phase = confirmed).proceeding(confirmed, option)
}

/**
 * 使用者關閉確認訊息
 *
 * @return 沒有確認訊息的狀態
 */
internal fun AppSessionState.dismissingConfirmation(): AppSessionState {
    val prompt = phase as? LaunchPhase.NeedsResolution ?: return this
    return copy(phase = prompt.copy(confirmation = null))
}

/**
 * 使用者要開啟資料遷移狀態頁；頁面會顯示各種資料的筆數與有問題的編號，鎖定時要先解鎖
 *
 * @return 開啟狀態頁，或記下這件事並要求解鎖；沒有這個入口時狀態不變
 */
internal fun AppSessionState.requestingMigrationStatus(): SessionStep {
    val prompt = idlePrompt()?.takeIf { it.details.offersMigrationStatus } ?: return SessionStep(this)
    val requested = copy(phase = prompt.copy(hasFailedUnlock = false))
    return if (lock.isLocked) {
        requested.copy(pendingUnlock = PendingUnlock.MigrationStatus).authenticating(clearsFailure = true)
    } else {
        SessionStep(requested.copy(pendingUnlock = null).presentingMigrationStatus())
    }
}

/**
 * 關閉資料遷移狀態頁
 *
 * @return 沒有開著狀態頁的狀態
 */
internal fun AppSessionState.closingMigrationStatus(): AppSessionState {
    val prompt = phase as? LaunchPhase.NeedsResolution ?: return this
    return copy(phase = prompt.copy(isMigrationStatusPresented = false))
}

/**
 * 解鎖成功後執行先前記住的事
 *
 * @param pending 記住的事
 * @return 原因和可選的處置都沒變時執行，否則狀態不變
 */
internal fun AppSessionState.performing(pending: PendingUnlock): SessionStep = when (pending) {
    is PendingUnlock.Resolution -> {
        val prompt = idlePrompt()?.takeIf { current ->
            current.details.explanation == pending.explanation &&
                current.details.resolutions.any { it.code == pending.code }
        }
        if (prompt == null) SessionStep(this) else resolving(prompt, pending.code)
    }

    PendingUnlock.MigrationStatus -> SessionStep(presentingMigrationStatus())
}

/**
 * 平台沒有做完處置就丟出錯誤，可以再次操作
 *
 * @return 標記失敗的狀態；畫面已經換到別的階段時狀態不變
 */
internal fun AppSessionState.failingResolution(): AppSessionState {
    val prompt = phase as? LaunchPhase.NeedsResolution ?: return this
    return copy(phase = prompt.copy(details = prompt.details.copy(hasFailedResolution = true), resolvingCode = null))
}

/**
 * 目前可以操作的處置畫面
 *
 * @return 正在等使用者處理、沒有處置在執行時的畫面，否則為 `null`
 */
private fun AppSessionState.idlePrompt(): LaunchPhase.NeedsResolution? =
    (phase as? LaunchPhase.NeedsResolution)?.takeIf { it.resolvingCode == null }

/**
 * 開啟資料遷移狀態頁
 *
 * @return 開著狀態頁的狀態；目前沒有這個入口時狀態不變
 */
private fun AppSessionState.presentingMigrationStatus(): AppSessionState {
    val prompt = idlePrompt()?.takeIf { it.details.offersMigrationStatus } ?: return this
    return copy(phase = prompt.copy(isMigrationStatusPresented = true))
}

/**
 * 使用者已經同意執行處置
 *
 * @param prompt 目前的處置畫面
 * @param option 要執行的處置
 * @return 立刻執行，或在鎖定時記住它並要求解鎖
 */
private fun AppSessionState.proceeding(
    prompt: LaunchPhase.NeedsResolution,
    option: LaunchResolutionOption,
): SessionStep {
    if (option.needsUnlock && lock.isLocked) {
        val pending = PendingUnlock.Resolution(option.code, prompt.details.explanation)
        return copy(pendingUnlock = pending).authenticating(clearsFailure = true)
    }
    val state = if (option.needsUnlock) copy(pendingUnlock = null) else this
    return state.resolving(prompt, option.code)
}

/**
 * 開始執行一個處置
 *
 * @param prompt 目前的處置畫面
 * @param code 處置代碼
 * @return 標記執行中的狀態與執行的工作
 */
private fun AppSessionState.resolving(prompt: LaunchPhase.NeedsResolution, code: String): SessionStep = SessionStep(
    copy(phase = prompt.copy(resolvingCode = code)),
    SessionAction.Resolve(code, prompt.details.explanation),
)
