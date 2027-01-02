package com.leoho.buyledger.testing

import android.os.Bundle
import androidx.test.runner.lifecycle.ActivityLifecycleCallback
import androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
import androidx.test.runner.lifecycle.Stage

/**
 * 模擬 App 在背景時行程被系統終止，使用者再回到 App：畫面以系統保存的狀態重建，記憶體裡的物件全部換新，
 * 替身、現在時間與時區和原本的行程相同
 *
 * @receiver 有執行中的行程的安裝
 * @param screen 開著的 `MainActivity`
 * @param editSavedState 修改系統保存的畫面狀態
 * @return 新的行程
 */
fun TestInstallation.simulateProcessDeath(screen: ScreenDriver, editSavedState: (Bundle) -> Unit = {}): TestProcess {
    val process = restart()
    val previous = screen.activity
    previous.useSavedState(editSavedState)
    // 重建 Activity 會保留 ViewModel，行程終止不會，所以在新的 Activity 建立之前清除
    val clearer = ActivityLifecycleCallback { activity, stage ->
        if (activity === previous && stage == Stage.DESTROYED) previous.viewModelStore.clear()
    }
    val monitor = ActivityLifecycleMonitorRegistry.getInstance()
    monitor.addLifecycleCallback(clearer)
    try {
        screen.recreating { screen.onMain { previous.recreate() } }
    } finally {
        monitor.removeLifecycleCallback(clearer)
    }
    return process
}
