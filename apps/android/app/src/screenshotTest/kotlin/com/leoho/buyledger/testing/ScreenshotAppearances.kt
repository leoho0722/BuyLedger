package com.leoho.buyledger.testing

import android.content.res.Configuration
import androidx.compose.ui.tooling.preview.Preview

/** 一個畫面要比對的外觀：正體中文的淺色與深色，大小和手機的螢幕相同 */
@Preview(name = "Light", locale = "zh-rTW")
@Preview(name = "Dark", locale = "zh-rTW", uiMode = Configuration.UI_MODE_NIGHT_YES)
annotation class ScreenScreenshots

/** 內容比螢幕長的畫面要比對的外觀，和 [ScreenScreenshots] 相同，但高度放得下整份內容 */
@Preview(name = "Light", locale = "zh-rTW", widthDp = 411, heightDp = 2200)
@Preview(name = "Dark", locale = "zh-rTW", widthDp = 411, heightDp = 2200, uiMode = Configuration.UI_MODE_NIGHT_YES)
annotation class TallScreenshots
