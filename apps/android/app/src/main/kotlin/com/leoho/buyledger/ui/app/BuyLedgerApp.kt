package com.leoho.buyledger.ui.app

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Scaffold
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.repeatOnLifecycle
import com.leoho.buyledger.AppDependencies
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.ui.launch.LedgerFailureScreen
import com.leoho.buyledger.ui.launch.PreparingScreen
import com.leoho.buyledger.ui.launch.RelaunchRequiredScreen
import com.leoho.buyledger.ui.launch.SettingsResetNoticeScreen
import com.leoho.buyledger.ui.launch.TelemetryConsentScreen
import com.leoho.buyledger.ui.navigation.AppCoordinator
import com.leoho.buyledger.ui.navigation.RootStores
import com.leoho.buyledger.ui.navigation.TabbedNavDisplay
import com.leoho.buyledger.ui.overlay.LocalPresentationTracker
import io.github.leoho0722.leokit.LKTheme
import java.time.ZoneId

/**
 * App 的根畫面：依啟動階段顯示內容，並在最上層顯示離開的畫面寫入失敗的通知
 *
 * @param dependencies 整個行程共用的物件
 * @param coordinator 這個 Activity 的導覽
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun BuyLedgerApp(
    dependencies: AppDependencies,
    coordinator: AppCoordinator,
    modifier: Modifier = Modifier,
) {
    // 在背景時也要更新：回到前景的第一格就必須是鎖定畫面，不可以先畫出上次的內容
    val session by coordinator.sessionState.collectAsState()
    val timeZone by dependencies.timeZone.collectAsStateWithLifecycle()
    RecentsPrivacy(isProtected = session.lock.isEnabled)
    CompositionLocalProvider(LocalPresentationTracker provides coordinator.presentations) {
        Box(modifier.fillMaxSize().background(LKTheme.colors.bgCanvas)) {
            when (val screen = rootScreen(session)) {
                RootScreen.Blank -> Unit

                RootScreen.Preparing -> PreparingScreen()

                is RootScreen.LedgerUnavailable -> LedgerFailureScreen(
                    phase = screen.phase,
                    isScreenLockMissing = session.lock.isScreenLockMissing,
                    onIntent = coordinator::send,
                )

                RootScreen.RelaunchRequired -> RelaunchRequiredScreen()

                RootScreen.Tabs -> MainContent(session, dependencies, timeZone, coordinator)
            }
        }
    }
    if (coordinator.shownLateFailureCount != null && !session.showsLockScreen) {
        LateFailureNotice(onDismiss = coordinator::dismissLateFailureNotice)
    }
}

/**
 * 分頁與它們的內容；有 [MainCover] 時換成那個畫面，每個分頁的返回堆疊與輸入中的內容都保留
 *
 * @param session App 層級的狀態
 * @param dependencies 整個行程共用的物件
 * @param timeZone 裝置目前的時區
 * @param coordinator 這個 Activity 的導覽
 */
@Composable
private fun MainContent(
    session: AppSessionState,
    dependencies: AppDependencies,
    timeZone: ZoneId,
    coordinator: AppCoordinator,
) {
    val rootStores = coordinator.rootStores ?: return
    CollectRootOutputs(rootStores)
    val isSettingsResetNoticeNeeded by dependencies.settingsResetNotice.isNeeded.collectAsStateWithLifecycle()
    val cover = mainCover(session, isSettingsResetNoticeNeeded)
    Scaffold(
        bottomBar = {
            if (cover == null && !coordinator.navigation.selectedBackStack.isShowingForm) {
                val dashboard by rootStores.dashboard.state.collectAsStateWithLifecycle()
                AppTabBar(
                    selectedTab = coordinator.selectedTab,
                    activeOrderCount = dashboard.activeOrderCount,
                    onSelect = coordinator::select,
                )
            }
        },
        containerColor = LKTheme.colors.bgCanvas,
        // 每個畫面的標題列與內容自己避開系統列，這裡只留出分頁列
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
    ) { padding ->
        TabbedNavDisplay(
            navigation = coordinator.navigation,
            isContentVisible = cover == null,
            modifier = Modifier.padding(padding).consumeWindowInsets(padding),
        ) { entry -> AppScreen(entry, dependencies, timeZone, coordinator) }
    }
    when (cover) {
        MainCover.LOCK_SCREEN ->
            AppLockScreen(session.lock, onUnlock = { coordinator.send(AppSessionIntent.UnlockRequested) })

        MainCover.SETTINGS_RESET_NOTICE -> SettingsResetNoticeScreen(
            isAppLockEnabled = session.lock.isEnabled,
            onAcknowledge = dependencies.settingsResetNotice::acknowledge,
        )

        MainCover.TELEMETRY_CONSENT ->
            TelemetryConsentScreen(onChoose = { coordinator.send(AppSessionIntent.TelemetryConsentChosen(it)) })

        null -> Unit
    }
}

/**
 * App 在前景時處理四個根畫面的輸出；根畫面沒有顯示時也要處理，所以不寫在各自的畫面裡
 *
 * @param rootStores 四個根畫面的 Store
 */
@Composable
private fun CollectRootOutputs(rootStores: RootStores) {
    val lifecycleOwner = LocalLifecycleOwner.current
    LaunchedEffect(rootStores, lifecycleOwner) {
        lifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) { rootStores.collectOutputs() }
    }
}
