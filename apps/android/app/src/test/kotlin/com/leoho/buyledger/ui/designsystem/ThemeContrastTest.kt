package com.leoho.buyledger.ui.designsystem

import androidx.compose.ui.graphics.Color
import io.github.leoho0722.leokit.components.LKBadgeTone
import io.github.leoho0722.leokit.tokens.LKColorScheme
import io.github.leoho0722.leokit.tokens.lkDarkColorScheme
import io.github.leoho0722.leokit.tokens.lkLightColorScheme
import kotlin.test.Test
import kotlin.test.assertEquals

/**
 * 測試畫面用到的 LeoKit 顏色組合在淺色與深色主題都看得清楚
 *
 * 組合照元件實際使用的顏色列出；LeoKit 沒有公開元件的配色，升級 LeoKit 時要一起核對
 */
class ThemeContrastTest {

    // spectra-scenario: design-system-color-contrast / Badge text is legible in every tone
    /** 驗證每一種標記色調的文字和自己的底色都有足夠的對比 */
    @Test
    fun badgeTones_每一種色調的文字與底色_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            LKBadgeTone.entries.map { colors.badgePair(it) }
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    // spectra-scenario: design-system-color-contrast / Customer rank badge is legible at every rank
    /** 驗證客戶名次徽章的數字在第一名與其他名次的底色上都有足夠的對比 */
    @Test
    fun rankBadge_第一名與其他名次_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(
                colors.badgePair(LKBadgeTone.Brand).copy(name = "第一名"),
                colors.badgePair(LKBadgeTone.Neutral).copy(name = "第二名之後"),
            )
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證頭像的縮寫和中性底色有足夠的對比 */
    @Test
    fun avatar_縮寫與中性底色_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(ColorPair("頭像縮寫", colors.textSecondary, colors.bgSubtle))
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證主要文字在每一種底色上都有足夠的對比 */
    @Test
    fun textPrimary_每一種底色_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(
                ColorPair("主要文字在 bgCanvas", colors.textPrimary, colors.bgCanvas),
                ColorPair("主要文字在 bgSurface", colors.textPrimary, colors.bgSurface),
                ColorPair("主要文字在 bgElevated", colors.textPrimary, colors.bgElevated),
                ColorPair("主要文字在 bgSubtle", colors.textPrimary, colors.bgSubtle),
                ColorPair("主要文字在 brandSubtle", colors.textPrimary, colors.brandSubtle),
            )
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    // spectra-scenario: design-system-color-contrast / Section headings are legible
    // spectra-scenario: design-system-color-contrast / Form and list footers are held to the floor
    /** 驗證次要文字在頁面、卡片、浮層與淡底上都有足夠的對比 */
    @Test
    fun textSecondary_頁面卡片浮層與淡底_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(
                ColorPair("次要文字在 bgCanvas", colors.textSecondary, colors.bgCanvas),
                ColorPair("次要文字在 bgSurface", colors.textSecondary, colors.bgSurface),
                ColorPair("次要文字在 bgElevated", colors.textSecondary, colors.bgElevated),
                ColorPair("次要文字在 bgSubtle", colors.textSecondary, colors.bgSubtle),
            )
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證提示與輔助文字在頁面與卡片上都有足夠的對比 */
    @Test
    fun textTertiary_頁面與卡片_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(
                ColorPair("輔助文字在 bgCanvas", colors.textTertiary, colors.bgCanvas),
                ColorPair("輔助文字在 bgSurface", colors.textTertiary, colors.bgSurface),
            )
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    // spectra-scenario: design-system-color-contrast / Chart axis labels are legible
    /** 驗證圖表的座標文字在卡片上有足夠的對比 */
    @Test
    fun chartAxisLabel_卡片上_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(ColorPair("圖表座標文字在 bgSurface", colors.textSecondary, colors.bgSurface))
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證品牌色的按鈕文字與強調文字在用到的底色上都有足夠的對比 */
    @Test
    fun brandText_按鈕與強調文字_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(
                ColorPair("文字按鈕在 bgCanvas", colors.brand, colors.bgCanvas),
                ColorPair("文字按鈕在 bgSurface", colors.brand, colors.bgSurface),
                ColorPair("文字按鈕在 bgElevated", colors.brand, colors.bgElevated),
                ColorPair("狀態列的重試按鈕在 warningSubtle", colors.brand, colors.warningSubtle),
                ColorPair("品牌強調文字在 bgCanvas", colors.brandInk, colors.bgCanvas),
                ColorPair("品牌強調文字在 bgSurface", colors.brandInk, colors.bgSurface),
                ColorPair("品牌強調文字在 brandSubtle", colors.brandInk, colors.brandSubtle),
            )
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證成功、危險與警告文字在用到的底色上都有足夠的對比 */
    @Test
    fun statusText_成功危險與警告_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(
                ColorPair("成功文字在 bgCanvas", colors.successInk, colors.bgCanvas),
                ColorPair("成功文字在 bgSurface", colors.successInk, colors.bgSurface),
                ColorPair("成功文字在 successSubtle", colors.successInk, colors.successSubtle),
                ColorPair("危險文字在 bgCanvas", colors.dangerInk, colors.bgCanvas),
                ColorPair("危險文字在 bgSurface", colors.dangerInk, colors.bgSurface),
                ColorPair("危險文字在 bgElevated", colors.dangerInk, colors.bgElevated),
                ColorPair("危險文字在 dangerSubtle", colors.dangerInk, colors.dangerSubtle),
                ColorPair("對話框的破壞性按鈕在 bgElevated", colors.danger, colors.bgElevated),
                ColorPair("警告文字在 warningSubtle", colors.warningInk, colors.warningSubtle),
            )
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證實心按鈕的文字和底色有足夠的對比 */
    @Test
    fun filledButton_主要與破壞性按鈕_對比至少4點5() {
        // When
        val insufficient = insufficientPairs(MINIMUM_TEXT_CONTRAST) { colors ->
            listOf(
                ColorPair("主要按鈕", colors.textOnBrand, colors.brand),
                ColorPair("破壞性按鈕", colors.textOnDanger, colors.danger),
            )
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證輸入框一般、取得焦點與錯誤的邊框，在頁面、卡片與浮層上都看得出來 */
    @Test
    fun fieldBorder_三種狀態與三種底色_對比至少3() {
        // When
        val insufficient = insufficientPairs(MINIMUM_GRAPHIC_CONTRAST) { colors ->
            val borders = listOf(
                "一般邊框" to colors.borderControl,
                "焦點邊框" to colors.borderFocus,
                "錯誤邊框" to colors.danger,
            )
            val backgrounds = listOf(
                "bgCanvas" to colors.bgCanvas,
                "bgSurface" to colors.bgSurface,
                "bgElevated" to colors.bgElevated,
            )
            borders.flatMap { (borderName, border) ->
                backgrounds.map { (backgroundName, background) ->
                    ColorPair("$borderName 在 $backgroundName", border, background)
                }
            }
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /** 驗證只有圖示的刪除按鈕在卡片上看得出來 */
    @Test
    fun deleteIcon_卡片上_對比至少3() {
        // When
        val insufficient = insufficientPairs(MINIMUM_GRAPHIC_CONTRAST) { colors ->
            listOf(ColorPair("刪除圖示在 bgSurface", colors.danger, colors.bgSurface))
        }

        // Then
        assertEquals(emptyList(), insufficient)
    }

    /**
     * 找出淺色與深色主題裡對比不足的組合
     *
     * @param minimum 需要的對比
     * @param pairs 從一個主題的顏色列出要比較的組合
     * @return 每一組不足的主題、名稱與實際的對比
     */
    private fun insufficientPairs(minimum: Float, pairs: (LKColorScheme) -> List<ColorPair>): List<String> =
        listOf("淺色" to lkLightColorScheme(), "深色" to lkDarkColorScheme()).flatMap { (appearance, colors) ->
            pairs(colors).mapNotNull { pair ->
                val ratio = contrastRatio(pair.foreground, pair.background)
                "$appearance ${pair.name}: $ratio".takeIf { ratio < minimum }
            }
        }

    /**
     * 一種標記色調的文字與底色，和 `LKBadge` 相同
     *
     * @receiver 一個主題的顏色
     * @param tone 色調
     * @return 以色調命名的組合
     */
    private fun LKColorScheme.badgePair(tone: LKBadgeTone): ColorPair = when (tone) {
        LKBadgeTone.Neutral -> ColorPair("中性標記", textSecondary, bgSubtle)
        LKBadgeTone.Brand -> ColorPair("品牌標記", brandInk, brandSubtle)
        LKBadgeTone.Success -> ColorPair("成功標記", successInk, successSubtle)
        LKBadgeTone.Warning -> ColorPair("警告標記", warningInk, warningSubtle)
        LKBadgeTone.Danger -> ColorPair("危險標記", dangerInk, dangerSubtle)
        LKBadgeTone.Count -> ColorPair("數量標記", textOnDanger, danger)
    }

    /**
     * 一組疊在一起的顏色
     *
     * @property name 失敗訊息裡的名稱
     * @property foreground 文字、邊框或圖示的顏色
     * @property background 底色
     */
    private data class ColorPair(
        val name: String,
        val foreground: Color,
        val background: Color,
    )

    /** 測試共用的標準 */
    private companion object {

        /** 一般大小的文字需要的對比 */
        const val MINIMUM_TEXT_CONTRAST = 4.5f

        /** 大字與非文字需要的對比 */
        const val MINIMUM_GRAPHIC_CONTRAST = 3f
    }
}
