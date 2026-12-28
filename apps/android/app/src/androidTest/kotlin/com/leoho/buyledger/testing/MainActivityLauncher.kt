package com.leoho.buyledger.testing

import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.test.core.app.ActivityScenario
import com.leoho.buyledger.MainActivity

/**
 * 開啟正式的 `MainActivity`；要先以 [TestInstallation.start] 開始行程
 *
 * @receiver 讀取畫面內容的規則
 * @return 操作畫面的物件，用完要關閉
 */
fun ComposeTestRule.launchMainActivity(): ScreenDriver =
    ScreenDriver(this, ActivityScenario.launch(MainActivity::class.java))
