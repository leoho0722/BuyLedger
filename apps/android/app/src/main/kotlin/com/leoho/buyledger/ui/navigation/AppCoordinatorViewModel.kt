package com.leoho.buyledger.ui.navigation

import android.util.Log
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import androidx.savedstate.SavedState
import androidx.savedstate.serialization.decodeFromSavedState
import androidx.savedstate.serialization.encodeToSavedState
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.session.AppSessionIntent
import com.leoho.buyledger.shared.presentation.session.AppSessionOutput
import com.leoho.buyledger.shared.presentation.session.AppSessionState
import com.leoho.buyledger.ui.overlay.PresentationTracker
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.launch

/**
 * 持有 [AppCoordinator] 直到 Activity 結束，並保存返回堆疊
 *
 * 畫面關閉時要把輸出交給 Coordinator，由 Composable 持有時，旋轉之後會拿到上一個 Activity 的物件
 *
 * @param session 整個行程共用的 App 層級 Store
 * @param rootStores 建立四個根畫面的 Store
 * @param savedStateHandle 系統保存的狀態，行程終止後也能還原
 * @property logWarning 記錄不能處理的情況；內容不含客戶名稱與編號等使用者的資料
 */
class AppCoordinatorViewModel(
    session: Store<AppSessionState, AppSessionIntent, AppSessionOutput>,
    rootStores: RootStoreFactories,
    savedStateHandle: SavedStateHandle,
    private val logWarning: (String) -> Unit = { Log.w(TAG, it) },
) : ViewModel() {

    /** 這個 Activity 的導覽 */
    val coordinator = AppCoordinator(
        sessionState = session.state,
        sendToSession = session::send,
        rootStoreFactories = rootStores,
        restored = restoreNavigation(savedStateHandle),
        scope = viewModelScope,
        presentations = PresentationTracker(),
    )

    init {
        savedStateHandle.setSavedStateProvider(NAVIGATION_KEY) {
            encodeToSavedState(snapshotSerializer, coordinator.navigation.snapshot())
        }
    }

    /**
     * Activity 已經結束：等每一層都關閉並處理完輸出，再關閉根畫面的 Store
     *
     * 這個 ViewModel 最早建立，也最早清除；顯示中的那一層更晚，視窗移除、Compose 的內容消失之後才清除。
     * 它們的輸出可能還要交給根畫面的 Store。這些都在主執行緒的同一輪完成，所以排到下一輪才關閉
     */
    override fun onCleared() {
        MainScope().launch { coordinator.close() }
    }

    /**
     * 讀取之前保存的返回堆疊
     *
     * @param savedStateHandle 系統保存的狀態
     * @return 保存的內容；沒有保存，或更新 App 之後讀不懂時為 `null`
     */
    private fun restoreNavigation(savedStateHandle: SavedStateHandle): TabNavigationSnapshot<AppScreenKey>? {
        val savedState = savedStateHandle.get<SavedState>(NAVIGATION_KEY) ?: return null
        return try {
            decodeFromSavedState(snapshotSerializer, savedState)
        } catch (exception: IllegalArgumentException) {
            // 例外的訊息可能帶有保存的內容，只記錄類別
            logWarning("不能還原返回堆疊：${exception::class.java.simpleName}")
            null
        }
    }

    /** 保存與記錄使用的常數 */
    private companion object {

        /** 保存返回堆疊的名稱 */
        const val NAVIGATION_KEY = "navigation"

        /** 系統 log 的標籤 */
        const val TAG = "AppCoordinator"

        /** 返回堆疊的格式 */
        val snapshotSerializer = TabNavigationSnapshot.serializer(AppScreenKey.serializer())
    }
}
