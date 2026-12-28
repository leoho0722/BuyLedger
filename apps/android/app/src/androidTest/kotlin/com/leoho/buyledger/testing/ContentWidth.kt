package com.leoho.buyledger.testing

import android.view.WindowInsets
import androidx.compose.ui.geometry.Rect
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * 確認內容是最大寬度減去左右邊距，而且在系統列與鏡頭以外的範圍中間；容許 1dp 的捨入誤差
 *
 * @receiver 已經轉成橫向的畫面，視窗要比最大寬度還寬
 * @param bounds 內容在視窗裡的範圍 (像素)
 */
fun ScreenDriver.assertCenteredAtMaxWidth(bounds: Rect) {
    val decorView = activity.window.decorView
    val density = decorView.resources.displayMetrics.density
    val insets = onMain {
        decorView.rootWindowInsets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
    }
    val safeLeft = insets.left
    val safeRight = decorView.width - insets.right
    assertTrue(safeRight - safeLeft > LKSize.contentMax.value * density, "視窗不夠寬，看不出有沒有限制寬度")
    assertEquals((LKSize.contentMax - LKSpacing.spacing16 * 2).value, bounds.width / density, 1f, "寬度不符")
    assertEquals((bounds.left - safeLeft) / density, (safeRight - bounds.right) / density, 1f, "沒有置中")
}
