package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import com.leoho.buyledger.testing.useSavedState
import org.junit.Rule
import kotlin.test.Test

/** 測試表單的原因出現時捲進畫面並朗讀 */
class BLFormProblemTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 顯示表單的畫面 */
    @get:Rule(order = 1)
    val component = ComponentRule(composeRule)

    /** 表單是否換成讀取中的畫面 */
    private var isLoading by mutableStateOf(false)

    /** 表單的原因；沒有時為 `null` */
    private var problem by mutableStateOf<String?>(null)

    // spectra-scenario: shared-presentation-store / The save of a campaign form fails at a large text size
    // spectra-scenario: shared-presentation-store / The save of a lookup form fails at a large text size
    /** 驗證字級兩倍、使用者停在表單上方時出現原因，自動捲到最下面的原因並朗讀 */
    @Test
    fun show_原因在畫面外出現_捲到原因並朗讀() {
        // Given
        val screen = component.show(fontScale = 2f) { LongForm() }
        composeRule.onNodeWithText(FIRST_ROW).assertIsDisplayed()

        // When
        screen.onMain { problem = PROBLEM }
        composeRule.waitForIdle()

        // Then
        composeRule.onNodeWithText(PROBLEM).assertIsDisplayed().assert(isPolitelySpoken)
        composeRule.onNodeWithText(FIRST_ROW).assertIsNotDisplayed()
    }

    /** 驗證表單先換成讀取中的畫面、回來時才有原因，也會捲到原因 */
    @Test
    fun show_表單重新出現時已有原因_捲到原因() {
        // Given
        val screen = component.show { LongForm() }
        screen.onMain { isLoading = true }
        composeRule.waitForIdle()

        // When
        screen.onMain {
            problem = PROBLEM
            isLoading = false
        }
        composeRule.waitForIdle()

        // Then
        composeRule.onNodeWithText(PROBLEM).assertIsDisplayed()
    }

    /** 驗證原因消失後使用者捲回上方，再次失敗時再捲到原因一次 */
    @Test
    fun show_再次出現相同的原因_再捲動一次() {
        // Given
        problem = PROBLEM
        val screen = component.show { LongForm() }
        screen.onMain { problem = null }
        composeRule.waitForIdle()
        composeRule.onNodeWithText(FIRST_ROW).performScrollTo().assertIsDisplayed()

        // When
        screen.onMain { problem = PROBLEM }
        composeRule.waitForIdle()

        // Then
        composeRule.onNodeWithText(PROBLEM).assertIsDisplayed()
    }

    /** 驗證看過原因、捲回上方之後旋轉，畫面停在原本的位置，不再捲到原因 */
    @Test
    fun rotate_已經離開原因_不再捲動() {
        // Given
        problem = PROBLEM
        val screen = component.show { LongForm() }
        composeRule.onNodeWithText(PROBLEM).assertIsDisplayed()
        composeRule.onNodeWithText(FIRST_ROW).performScrollTo().assertIsDisplayed()

        // When
        screen.rotate()

        // Then
        composeRule.onNodeWithText(FIRST_ROW).assertIsDisplayed()
    }

    /** 驗證還原的表單沒有原因，之後再次出現和終止之前相同的原因，仍會捲到原因 */
    @Test
    fun show_還原之後再次出現相同的原因_捲到原因() {
        // Given
        problem = PROBLEM
        val screen = component.show { LongForm() }
        composeRule.onNodeWithText(PROBLEM).assertIsDisplayed()
        composeRule.onNodeWithText(FIRST_ROW).performScrollTo()
        screen.activity.useSavedState { problem = null }
        screen.rotate()
        composeRule.onNodeWithText(FIRST_ROW).assertIsDisplayed()

        // When
        screen.onMain { problem = PROBLEM }
        composeRule.waitForIdle()

        // Then
        composeRule.onNodeWithText(PROBLEM).assertIsDisplayed()
    }

    /** 放不進一個畫面的表單，原因在最下面 */
    @Composable
    private fun LongForm() {
        if (isLoading) {
            Text("Loading")
            return
        }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
            repeat(ROW_COUNT) { Text("Row $it") }
            BLFormProblem(problem)
        }
    }

    /** 測試共用的表單內容 */
    private companion object {

        /** 表單的列數，任何測試裝置都放不下 */
        const val ROW_COUNT = 100

        /** 第一列的文字 */
        const val FIRST_ROW = "Row 0"

        /** 表單的原因 */
        const val PROBLEM = "Could not save"

        /** 出現時會朗讀的節點 */
        val isPolitelySpoken = SemanticsMatcher.expectValue(SemanticsProperties.LiveRegion, LiveRegionMode.Polite)
    }
}
