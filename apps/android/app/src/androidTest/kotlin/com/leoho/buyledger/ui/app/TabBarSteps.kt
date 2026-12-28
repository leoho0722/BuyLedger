package com.leoho.buyledger.ui.app

import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.junit4.ComposeTestRule
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.ui.navigation.AppTab
import io.github.leoho0722.leokit.tokens.lkDarkColorScheme
import io.github.leoho0722.leokit.tokens.lkLightColorScheme

/*
 * 檢查分頁列徽章的步驟；朗讀的內容不含徽章，所以看實際顯示的顏色
 */

/**
 * 一個分頁目前顯示的樣子，包含圖示、徽章與名稱
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 有分頁列的畫面
 * @param tab 要擷取的分頁
 * @return 分頁範圍內的影像
 */
internal fun ComposeTestRule.captureTab(screen: ScreenDriver, tab: AppTab): ImageBitmap {
    waitForIdle()
    return onNode(isSelectable() and hasText(screen.string(tab.titleId))).captureToImage()
}

/**
 * 分頁上有沒有徽章
 *
 * @receiver 讀取畫面內容的規則
 * @param screen 有分頁列的畫面
 * @param tab 要檢查的分頁
 * @return 分頁的範圍裡有徽章的顏色時為 `true`
 */
internal fun ComposeTestRule.hasTabBadge(screen: ScreenDriver, tab: AppTab): Boolean {
    val isDark = screen.activity.resources.configuration.isNightModeActive
    val badgeColor = (if (isDark) lkDarkColorScheme() else lkLightColorScheme()).danger
    val pixels = captureTab(screen, tab).toPixelMap()
    return (0 until pixels.width).any { x -> (0 until pixels.height).any { y -> pixels[x, y] == badgeColor } }
}
