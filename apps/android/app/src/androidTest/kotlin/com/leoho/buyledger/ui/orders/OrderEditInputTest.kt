package com.leoho.buyledger.ui.orders

import android.view.KeyEvent
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isFocused
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewmodel.ViewModelStoreProvider
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.testing.FakeBiometricAuthenticator
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.TestGate
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.designsystem.ImeInput
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.OrderFormOpening
import com.leoho.buyledger.ui.orders.edit.OrderEditViewModel
import org.junit.Rule
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試訂單表單的輸入：無卡折抵的檢查、組字、外接鍵盤切換欄位、旋轉與鎖定 */
class OrderEditInputTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditInputTest")

    /** 驗證結果回覆之前等待的關卡 */
    private val gate = TestGate()

    /** 放行還在等待的驗證，畫面才能關閉 */
    @AfterTest
    fun tearDown() {
        gate.release()
    }

    // spectra-scenario: order-financial-formula / Excessive deduction is kept and blocks saving
    /** 驗證折抵超過實付時保留輸入，提示在計算說明的下方，這時不能儲存 */
    @Test
    fun cardlessDeduction_超過實付金額_保留輸入並提示而且不能儲存() {
        // Given
        val screen = launchCardlessOrder()

        // When
        screen.replaceText(screen.deductionLabel, "5000")
        screen.pressImeAction(screen.deductionLabel)

        // Then
        assertEquals("5000", screen.fieldText(screen.deductionLabel))
        assertFalse(composeRule.isSaveEnabled(screen))
        val supplementLabel = screen.string(R.string.orders_detail_label_cardless_topup)
        val supplement = composeRule
            .onNode(hasSetTextAction() and hasContentDescription(supplementLabel))
            .getUnclippedBoundsInRoot()
        val note = composeRule
            .onNodeWithText(screen.string(R.string.orders_edit_message_only_cardless_payment))
            .getUnclippedBoundsInRoot()
        val warning = composeRule
            .onNodeWithText(screen.string(R.string.orders_edit_message_cardless_deduction_cannot))
            .getUnclippedBoundsInRoot()
        assertTrue(supplement.bottom <= note.top, "計算說明不在補款欄的下方")
        assertTrue(note.bottom <= warning.top, "提示不在計算說明的下方")
    }

    // spectra-scenario: order-financial-formula / Adjusting the deduction allows saving
    /** 驗證折抵改回實付以內時說明消失，可以儲存 */
    @Test
    fun cardlessDeduction_改回實付以內_提示消失而且可以儲存() {
        // Given
        val screen = launchCardlessOrder()
        val message = screen.string(R.string.orders_edit_message_cardless_deduction_cannot)
        screen.replaceText(screen.deductionLabel, "5000")
        screen.waitForText(message)

        // When
        screen.replaceText(screen.deductionLabel, "800")
        screen.pressImeAction(screen.deductionLabel)

        // Then
        assertEquals("800", screen.fieldText(screen.deductionLabel))
        assertFalse(screen.isShown(message))
        assertTrue(composeRule.isSaveEnabled(screen))
    }

    /** 驗證逐字輸入更高的實付時，中途比較小的金額不會壓低折抵，重新開啟後折抵不變 */
    @Test
    fun save_已有折抵時提高實付_重開後折抵不變() {
        // Given
        val screen = launchCardlessOrder()

        // When
        composeRule.tapField(screen.chargedAmountLabel)
        "3000".forEach { screen.type(screen.chargedAmountLabel, it.toString()) }
        screen.saveForm()
        screen.openOrderForm(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION)

        // Then
        assertEquals("3000", screen.fieldText(screen.chargedAmountLabel))
        assertEquals("100", screen.fieldText(screen.deductionLabel))
    }

    /** 驗證在備註逐鍵輸入注音並選字後，儲存再開啟的文字相同 */
    @Test
    fun compose_備註尾端逐鍵組字_儲存重開後文字相同() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.type(screen.notesLabel, "林")
        val label = screen.notesLabel
        val input = ImeInput(composeRule, screen, screen.openInputConnection(), label) { screen.fieldText(label) }

        // When
        input.enter("林ㄒ") { setComposingText("ㄒ", 1) }
        input.enter("林ㄒㄧㄠˇ") { setComposingText("ㄒㄧㄠˇ", 1) }
        input.enter("林小") { commitText("小", 1) }
        input.enter("林小姐") { commitText("姐", 1) }
        screen.saveForm()
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // Then
        assertEquals("林小姐", screen.fieldText(label))
    }

    // spectra-scenario: android-app / Composing Zhuyin text
    /** 驗證組字途中表單有其他改變時，注音不會中斷，選定的字只加入一次 */
    @Test
    fun compose_組字途中主檔改變_注音保留而且只加入一次() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.type(screen.notesLabel, "林")
        val label = screen.notesLabel
        val input = ImeInput(composeRule, screen, screen.openInputConnection(), label) { screen.fieldText(label) }
        input.enter("林ㄒㄧㄠˇ") { setComposingText("ㄒㄧㄠˇ", 1) }

        // When
        // 別的訂單用到新的類別時，表單會收到新的選項
        val category = "沒有列在主檔的類別"
        screen.changeOrderElsewhere(
            app.process,
            SeedFixtures.Orders.MINIMAL_YESTERDAY,
            OrderEditIntent.CategorySelected(category),
        )
        screen.waitForCategoryOption(category)
        composeRule.waitForIdle()
        val textAfterChange = screen.fieldText(label)

        // Then
        assertEquals("林ㄒㄧㄠˇ", textAfterChange)
        input.enter("林小") { commitText("小", 1) }
    }

    // spectra-scenario: text-input-ergonomics / Focus follows visual order
    /** 驗證以外接鍵盤的 Tab 鍵切換欄位時，焦點依畫面由上而下的順序經過表單上半部 */
    @Test
    fun pressTab_新增訂單_焦點依畫面順序移到下一個欄位() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val lastLabel = screen.chargedAmountLabel
        // 還沒有訂單來源，付款方式停用，不取得焦點
        val expected = listOf(
            screen.customerNameLabel,
            screen.string(R.string.orders_detail_label_order_source),
            screen.string(R.string.orders_list_label_item_category),
            screen.string(R.string.orders_edit_label_order_date),
            screen.string(R.string.orders_list_label_status),
            screen.string(R.string.orders_edit_label_currency),
            lastLabel,
        )

        // When
        val visited = mutableListOf(screen.customerNameLabel)
        var remainingPresses = MAX_TAB_PRESSES
        while (visited.last() != lastLabel && remainingPresses > 0) {
            // 按鍵要經過系統的視窗才會離開觸控模式，可以點選的列在觸控模式下不取得焦點
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_TAB)
            composeRule.waitForIdle()
            focusedName()?.takeIf { it != visited.last() }?.let { visited.add(it) }
            remainingPresses--
        }
        // 觸控模式是整個系統的狀態，要還原給之後的測試
        instrumentation.setInTouchMode(true)

        // Then
        assertEquals(expected, visited)
    }

    /** 驗證新增訂單時旋轉，客戶名稱、焦點與鍵盤都保留，可以接著輸入 */
    @Test
    fun rotate_新增訂單輸入客戶名稱_草稿與焦點保留而且可以續打() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openBlankForm()
        screen.type(screen.customerNameLabel, "王小")
        val wasKeyboardShown = screen.isKeyboardShown()

        // When
        screen.rotate()
        screen.waitForDescription(screen.customerNameLabel)
        // 沒有螢幕鍵盤的裝置只確認焦點
        if (wasKeyboardShown) screen.waitUntil { screen.isKeyboardShown() }
        val isFocused = screen.isFocused(screen.customerNameLabel)
        screen.type(screen.customerNameLabel, "明")

        // Then
        assertTrue(isFocused, "旋轉後客戶名稱失去焦點")
        assertEquals("王小明", screen.fieldText(screen.customerNameLabel))
    }

    /** 驗證編輯訂單時轉成橫向再轉回直向，客戶名稱與焦點都保留而且可以接著輸入，仍是同一張表單，關閉前會詢問 */
    @Test
    fun rotate_編輯訂單改客戶名稱_草稿與焦點保留而且可以續打() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.FULL_LATEST)
        screen.type(screen.customerNameLabel, "小")

        // When
        screen.rotate()
        screen.waitForDescription(screen.customerNameLabel)
        val isFocusedInLandscape = screen.isFocused(screen.customerNameLabel)
        screen.type(screen.customerNameLabel, "姐")
        screen.rotateBack()
        screen.waitForDescription(screen.customerNameLabel)
        val isFocusedInPortrait = screen.isFocused(screen.customerNameLabel)
        val customerName = screen.fieldText(screen.customerNameLabel)
        val navigation = screen.coordinator.navigation
        val openScreens = screen.onMain { navigation.selectedBackStack.entries.map { it.key } }
        screen.closeForm()

        // Then
        screen.waitForText(R.string.orders_edit_message_order_has_unsaved)
        assertTrue(isFocusedInLandscape, "轉成橫向後客戶名稱失去焦點")
        assertTrue(isFocusedInPortrait, "轉回直向後客戶名稱失去焦點")
        assertEquals("林書宇小姐", customerName)
        assertEquals<List<AppScreenKey>>(
            listOf(
                AppScreenKey.OrderList,
                AppScreenKey.OrderDetail(SeedFixtures.Orders.FULL_LATEST),
                AppScreenKey.OrderForm(OrderFormOpening.Existing(SeedFixtures.Orders.FULL_LATEST)),
            ),
            openScreens,
            "旋轉後不是只有一張表單",
        )
    }

    /** 驗證新增訂單收起鍵盤之後旋轉，鍵盤不會因為重新要求焦點而再出現 */
    @Test
    fun rotate_新增訂單收起鍵盤後_鍵盤保持收起() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.type(screen.customerNameLabel, "王小明")
        screen.finishTyping(screen.customerNameLabel)

        // When
        screen.rotate()
        screen.waitForDescription(screen.customerNameLabel)

        // Then
        assertFalse(screen.isFocused(screen.customerNameLabel), "旋轉後客戶名稱重新取得焦點")
        assertFalse(screen.isKeyboardShown(), "旋轉後鍵盤又彈出")
        assertEquals("王小明", screen.fieldText(screen.customerNameLabel))
    }

    // spectra-scenario: android-app / A detail is requested while a form is open
    /** 驗證編輯途中要求開啟另一筆訂單的詳情時，表單與輸入都保留，下層也沒有多出詳情 */
    @Test
    fun navigate_編輯途中要求另一筆訂單的詳情_表單與輸入都保留() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.type(screen.notesLabel, "放在管理室")
        val label = screen.notesLabel
        val coordinator = screen.coordinator
        val entries = screen.onMain { coordinator.navigation.selectedBackStack.entries }

        // When
        screen.onMain { coordinator.navigate(Destination.OrderDetail(SeedFixtures.Orders.MINIMAL_YESTERDAY)) }
        composeRule.waitForIdle()

        // Then
        assertEquals(entries, screen.onMain { coordinator.navigation.selectedBackStack.entries })
        assertEquals("放在管理室", screen.fieldText(label))
    }

    // spectra-scenario: android-app / Locking the app while a sheet is open
    /** 驗證編輯途中 App 鎖定時看不到表單，解鎖後回到同一張表單而且輸入還在 */
    @Test
    fun lock_編輯途中進入背景_解鎖後輸入還在() {
        // Given
        val screen = app.launch(
            SeedProfile.MINIMAL_ORDERS,
            preferences = mapOf(PreferencesCodec.BIOMETRIC_UNLOCK_KEY to true),
            biometric = FakeBiometricAuthenticator(gate = gate),
        )
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)
        screen.type(screen.notesLabel, "放在管理室")
        val label = screen.notesLabel
        val lockedTitle = screen.string(R.string.settings_preference_label_app_locked)
        val session = app.process.dependencies.session

        // When
        gate.hold()
        screen.moveToBackground()
        screen.waitUntil { session.state.value.lock.isLocked }
        screen.returnToForeground()
        screen.waitForText(lockedTitle)
        val isFormShownWhileLocked = screen.isDescribed(label)
        gate.release()
        screen.waitForDescription(label)

        // Then
        assertFalse(isFormShownWhileLocked, "鎖定時看得到表單")
        assertFalse(screen.isShown(lockedTitle))
        assertEquals("放在管理室", screen.fieldText(label))
    }

    /**
     * 開啟一筆無卡付款的訂單，實付 2,000、折抵 100
     *
     * @return 顯示著編輯表單的畫面
     */
    private fun launchCardlessOrder(): ScreenDriver = app
        .launch(SeedProfile.PAYMENT_METHOD_CORRECTION)
        .also { it.openOrderForm(SeedFixtures.Orders.PAYMENT_METHOD_CORRECTION) }

    /**
     * 等到開著的表單收到新的商品類別；選項只出現在選擇器裡，開啟選擇器會中斷組字，所以讀取表單自己的 Store
     *
     * @receiver 目前分頁最上層是訂單表單的畫面
     * @param category 新的商品類別
     */
    private fun ScreenDriver.waitForCategoryOption(category: String) {
        val navigation = coordinator.navigation
        val activity = activity
        val store = onMain {
            // 名稱和 `TabbedNavDisplay` 保存每一層的方式相同，不同時取不到 ViewModel，測試會失敗
            val tabId = navigation.selectedTabId
            val entryId = navigation.selectedBackStack.entries
                .last()
                .id
            val entryStores = ViewModelStoreProvider(activity, "TabbedNavDisplay:$tabId")
            ViewModelProvider.create(entryStores.getOrCreate("$tabId/$entryId"))[OrderEditViewModel::class].store
        }
        waitUntil {
            category in store.state.value.content.editor
                ?.options
                ?.categories
                .orEmpty()
        }
    }

    /**
     * 目前有焦點的元素的名稱
     *
     * @return 欄位朗讀的說明，可以點選的列是第一段文字；沒有元素有焦點時為 `null`
     */
    private fun focusedName(): String? {
        val focused = composeRule.onAllNodes(isFocused()).fetchSemanticsNodes().firstOrNull() ?: return null
        return focused.config.getOrNull(SemanticsProperties.ContentDescription)?.firstOrNull()
            ?: focused.config
                .getOrNull(SemanticsProperties.Text)
                ?.firstOrNull()
                ?.text
    }

    /** 等待的時間與按鍵次數 */
    private companion object {

        /** 按 Tab 鍵的次數上限，比表單上半部的欄位多 */
        const val MAX_TAB_PRESSES = 12
    }
}
