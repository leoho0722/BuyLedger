package com.leoho.buyledger.testing

import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.Composable
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.test.core.app.ActivityScenario
import androidx.test.runner.lifecycle.ActivityLifecycleCallback
import androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
import androidx.test.runner.lifecycle.Stage

/**
 * 在空的 [ComponentActivity] 顯示測試自己的內容；Activity 重建後放上相同的內容
 *
 * @property content 要顯示的內容，主題由它自己套用
 */
class TestContentHost(private val content: @Composable () -> Unit) : AutoCloseable {

    /** Activity 生命週期的通知 */
    private val monitor = ActivityLifecycleMonitorRegistry.getInstance()

    /** 在每個新的 Activity 放上內容；[monitor] 只保留弱參考，所以由這個物件持有 */
    private val contentSetter = ActivityLifecycleCallback { activity, stage ->
        if (stage == Stage.CREATED && activity is ComponentActivity) activity.setContent { content() }
    }

    /**
     * 開啟 Activity 並顯示內容
     *
     * @param composeRule 讀取畫面內容的規則
     * @return 操作畫面的物件，用完要關閉
     */
    fun launch(composeRule: ComposeTestRule): ScreenDriver {
        monitor.addLifecycleCallback(contentSetter)
        return ScreenDriver(composeRule, ActivityScenario.launch(ComponentActivity::class.java))
    }

    /** 之後開啟的 Activity 不再放上內容 */
    override fun close() {
        monitor.removeLifecycleCallback(contentSetter)
    }
}
