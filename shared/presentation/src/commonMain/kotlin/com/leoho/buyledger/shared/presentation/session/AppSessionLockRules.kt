package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AuthenticationResult

/**
 * 依場景階段上鎖或要求解鎖
 *
 * 回到前景時要求一次驗證；進入背景才上鎖，暫時不能操作時不上鎖
 *
 * @param scenePhase 目前的場景階段
 * @return 新的狀態與要啟動的工作
 */
internal fun AppSessionState.changingScenePhase(scenePhase: SessionScenePhase): SessionStep = when (scenePhase) {
    SessionScenePhase.ACTIVE ->
        if (lock.isEnabled && lock.isLocked) authenticating(clearsFailure = false) else SessionStep(this)

    SessionScenePhase.INACTIVE -> SessionStep(this)

    SessionScenePhase.BACKGROUND ->
        SessionStep(copy(lock = lock.copy(isLocked = lock.isLocked || lock.isEnabled)).closingPresentedContent())
}

/**
 * 進入背景時收起開著的內容：狀態頁一律關閉，要先解鎖才能看的畫面連同確認訊息一起關閉
 *
 * @return 沒有開著內容的狀態
 */
private fun AppSessionState.closingPresentedContent(): AppSessionState {
    val closed = closingMigrationStatus()
    return if (closed.showsLockScreen) closed.dismissingConfirmation() else closed
}

/**
 * 使用者在鎖定畫面要求解鎖
 *
 * @return 清掉上一次失敗並要求驗證；沒有鎖住時狀態不變
 */
internal fun AppSessionState.requestingUnlock(): SessionStep =
    if (lock.isEnabled && lock.isLocked) authenticating(clearsFailure = true) else SessionStep(this)

/**
 * 開始一次解鎖驗證；已經在驗證時等那一次的結果，不再要求一次
 *
 * @param clearsFailure 是否清掉畫面上的上一次失敗
 * @return 驗證中的狀態與驗證的工作
 */
internal fun AppSessionState.authenticating(clearsFailure: Boolean): SessionStep {
    if (lock.isAuthenticating) return SessionStep(this)
    val authenticating = lock.copy(
        isAuthenticating = true,
        hasFailedAuthentication = lock.hasFailedAuthentication && !clearsFailure,
    )
    return SessionStep(copy(lock = authenticating), SessionAction.Authenticate)
}

/**
 * 解鎖驗證結束
 *
 * 成功時解鎖並執行一次記住的事；沒有通過時丟掉它，在處置畫面提示
 *
 * @param result 驗證結果
 * @return 新的狀態與要啟動的工作
 */
internal fun AppSessionState.finishingAuthentication(result: AuthenticationResult): SessionStep {
    val isSuccess = result == AuthenticationResult.SUCCESS
    val awaited = pendingUnlock
    val finished = copy(
        lock = lock.copy(
            isLocked = lock.isLocked && !isSuccess,
            isAuthenticating = false,
            hasFailedAuthentication = !isSuccess,
            isScreenLockMissing = result == AuthenticationResult.UNAVAILABLE,
        ),
        pendingUnlock = null,
    )
    val prompt = phase as? LaunchPhase.NeedsResolution ?: return SessionStep(finished)
    // 之前沒有通過、之後自動驗證成功時，畫面上的提示也要清掉
    val concernsPrompt = awaited != null || (isSuccess && prompt.hasFailedUnlock)
    if (!concernsPrompt) return SessionStep(finished)
    val noticed = finished.copy(phase = prompt.copy(hasFailedUnlock = !isSuccess))
    return if (isSuccess && awaited != null) noticed.performing(awaited) else SessionStep(noticed)
}

/**
 * 套用保存的 App 鎖定設定；關閉後不再鎖定，啟用時不立刻鎖定
 *
 * @param isEnabled 是否啟用
 * @return 新的狀態
 */
internal fun AppSessionState.changingProtection(isEnabled: Boolean): AppSessionState = copy(
    lock = if (isEnabled) {
        lock.copy(isEnabled = true)
    } else {
        lock.copy(
            isEnabled = false,
            isLocked = false,
            hasFailedAuthentication = false,
            isScreenLockMissing = false,
        )
    },
)
