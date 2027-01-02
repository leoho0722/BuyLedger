package com.leoho.buyledger.ui.orders

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.state.ToggleableState
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotDisplayed
import androidx.compose.ui.test.doubleClick
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.isHeading
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.v2.createEmptyComposeRule
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementContent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementContent
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodRow
import com.leoho.buyledger.testing.LedgerFaults
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.ScriptedWriteFault
import com.leoho.buyledger.testing.SeedFixtures
import com.leoho.buyledger.testing.SeededAppRule
import com.leoho.buyledger.testing.assertFullyShownBelow
import com.leoho.buyledger.testing.hasPaneAncestor
import com.leoho.buyledger.testing.openOrders
import com.leoho.buyledger.ui.app.coordinator
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currencySearchName
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.navigation.AppScreenKey
import org.junit.Rule
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertTrue

/** 測試新增訂單：預設值、各種選擇器、從選擇器新增選項，以及儲存之後出現在清單 */
class OrderEditCreateTest {

    /** 讀取畫面內容的規則 */
    @get:Rule(order = 0)
    val composeRule = createEmptyComposeRule()

    /** 有種子資料的 App */
    @get:Rule(order = 1)
    val app = SeededAppRule(composeRule, "OrderEditCreateTest")

    /** 驗證訂單來源的選項不多，選擇器沒有搜尋欄 */
    @Test
    fun openSourcePicker_訂單來源_沒有搜尋欄() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()

        // When
        screen.openFormPicker(
            R.string.orders_detail_label_order_source,
            R.string.orders_edit_label_select_order_source,
        )

        // Then
        assertTrue(screen.isShown(SeedFixtures.Lookups.SHOPEE))
        assertFalse(screen.isDescribed(screen.string(R.string.common_action_action_search)))
    }

    /** 驗證在主檔改名之後，商品類別的選擇器只列出新的名稱 */
    @Test
    fun openCategoryPicker_商品類別改名後_只列出新名稱() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)
        screen.openOrders()
        val previousName = SeedFixtures.Lookups.CATEGORIES.last()
        renameCategory(screen, previousName, newName = "居家用品")
        screen.openBlankForm()

        // When
        screen.openFormPicker(R.string.orders_list_label_item_category, R.string.orders_list_label_category1)

        // Then
        screen.waitForText("居家用品")
        assertFalse(screen.isShown(previousName), "還列出改名之前的類別")
    }

    // spectra-scenario: sheet-nested-presentation / Adding an option on Android selects it
    /** 驗證從選擇器新增訂單來源後，選擇器關閉而且選取新的來源 */
    @Test
    fun addSource_從訂單來源選擇器新增_關閉選擇器並選取新來源() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        val pickerTitle = screen.openFormPicker(
            R.string.orders_detail_label_order_source,
            R.string.orders_edit_label_select_order_source,
        )

        // When
        screen.click(screen.string(R.string.orders_edit_label_add_source))
        screen.type(screen.string(R.string.orders_edit_label_source_name), NEW_SOURCE)
        screen.click(screen.string(R.string.orders_list_button_add))

        // Then
        screen.waitUntilGone(pickerTitle)
        val row = hasText(screen.string(R.string.orders_detail_label_order_source)) and hasText(NEW_SOURCE)
        composeRule.onNode(row).assertExists("沒有選取新增的訂單來源")
    }

    /** 驗證輸入訂單來源的名稱後取消時不詢問，回到選擇器而且再開啟時沒有上次的輸入 */
    @Test
    fun cancelSource_輸入名稱後取消_不詢問並回到選擇器() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        val pickerTitle = screen.openFormPicker(
            R.string.orders_detail_label_order_source,
            R.string.orders_edit_label_select_order_source,
        )
        val addTitle = screen.string(R.string.orders_edit_label_add_order_source)
        val fieldLabel = screen.string(R.string.orders_edit_label_source_name)
        screen.click(screen.string(R.string.orders_edit_label_add_source))
        screen.type(fieldLabel, NEW_SOURCE)

        // When
        screen.click(screen.string(R.string.common_action_cancel))
        screen.waitUntilGone(addTitle)
        val isPickerOpen = screen.isShown(pickerTitle)
        val isAsking = screen.isShown(screen.string(R.string.orders_list_label_discard_changes))
        screen.click(screen.string(R.string.orders_edit_label_add_source))
        screen.waitForText(addTitle)

        // Then
        assertTrue(isPickerOpen, "取消後選擇器關閉了")
        assertFalse(isAsking, "只有一個名稱卻詢問要不要捨棄")
        assertEquals("", screen.fieldText(fieldLabel))
    }

    // spectra-scenario: option-picker / Saving a new option fails
    // spectra-scenario: sheet-nested-presentation / Adding an option on Android fails
    /** 驗證新增訂單來源失敗時在新增表單說明原因並保留輸入，選擇器與訂單表單仍開著而且沒有選取，再送一次就會成功 */
    @Test
    fun addSource_第一次寫入失敗_保留輸入而且可以再試一次() {
        // Given
        val faults = LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.OTHER_LOOKUP, times = 1))
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY, faults = faults)
        screen.openBlankForm()
        val pickerTitle = screen.openFormPicker(
            R.string.orders_detail_label_order_source,
            R.string.orders_edit_label_select_order_source,
        )
        val fieldLabel = screen.string(R.string.orders_edit_label_source_name)
        val addTitle = screen.string(R.string.orders_edit_label_add_order_source)
        val failure = screen.string(R.string.orders_general_message_order_source_addition_failed)
        screen.click(screen.string(R.string.orders_edit_label_add_source))
        screen.type(fieldLabel, NEW_SOURCE)

        // When
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitForText(failure)
        val keptName = screen.fieldText(fieldLabel)
        val failureInForm = composeRule.onAllNodes(hasText(failure) and isInDialog(addTitle)).fetchSemanticsNodes()
        val isPickerOpen = screen.isShown(pickerTitle)
        val optionSelections = composeRule
            .onAllNodes(isSelectable() and hasPaneAncestor)
            .fetchSemanticsNodes()
            .map { it.config[SemanticsProperties.Selected] }
        val sourceLabel = screen.string(R.string.orders_detail_label_order_source)
        val isSourceFilled = composeRule.hasFormRow(sourceLabel, NEW_SOURCE)
        val isFormOpen = screen.isDescribed(screen.customerNameLabel)
        screen.click(screen.string(R.string.orders_list_button_add))

        // Then
        screen.waitUntilGone(pickerTitle)
        assertEquals(NEW_SOURCE, keptName)
        assertTrue(failureInForm.isNotEmpty(), "新增表單沒有說明沒有新增")
        assertTrue(isPickerOpen, "失敗後選擇器關閉了")
        assertTrue(optionSelections.isNotEmpty(), "選擇器裡沒有選項")
        assertFalse(true in optionSelections, "失敗後有選項被選取")
        assertFalse(isSourceFilled, "失敗後訂單表單仍填入了訂單來源")
        assertTrue(isFormOpen, "失敗後訂單表單關閉了")
    }

    // spectra-scenario: sheet-nested-presentation / Adding an option on Android selects it
    // spectra-scenario: option-picker / Add a payment method via the editor sheet
    /** 驗證選了訂單來源之後新增付款方式時寫入兩個分類並選取它，也成為這個來源接受的付款方式 */
    @Test
    fun addPaymentMethod_選蝦皮後新增_選取並加入接受的清單() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.selectSource(SeedFixtures.Lookups.SHOPEE)
        val pickerTitle = screen.openPaymentPicker()
        val cardlessLabel = screen.string(R.string.common_ui_label_mark_as_cardless)
        val bankTransferLabel = screen.string(R.string.common_ui_label_mark_as_bank)

        // When
        screen.click(screen.string(R.string.orders_edit_label_add_payment_method))
        screen.type(screen.string(R.string.orders_detail_label_payment_method_name), NEW_PAYMENT_METHOD)
        screen.scrollAndClick(cardlessLabel)
        // 只開第一個開關時讀一次，兩個開關接反時看得出來
        val statesAfterCardless = listOf(cardlessLabel, bankTransferLabel).map(::toggleState)
        screen.scrollAndClick(bankTransferLabel)
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitUntilGone(pickerTitle)
        val saved = readPaymentMethods(screen).filter { it.name == NEW_PAYMENT_METHOD }

        // Then
        assertEquals(listOf(ToggleableState.On, ToggleableState.Off), statesAfterCardless)
        assertEquals(listOf(PaymentMethodRow(NEW_PAYMENT_METHOD, isCardless = true, isBankTransfer = true)), saved)
        val row = hasText(screen.string(R.string.orders_list_label_payment_method)) and hasText(NEW_PAYMENT_METHOD)
        composeRule.onNode(row).assertExists("沒有選取新增的付款方式")
        screen.openPaymentPicker()
        assertTrue(screen.isShown(SeedFixtures.Lookups.CREDIT_CARD))
        assertFalse(screen.isShown(SeedFixtures.Lookups.CARDLESS), "列出蝦皮不接受的付款方式")
    }

    /** 驗證系統字級兩倍而且名稱欄在畫面外時，名稱欄與付款方式沒有新增的原因會捲到標題下方，整段都看得到，輸入的名稱還在 */
    @Test
    fun addPaymentMethod_字級兩倍而且寫入失敗_捲到標題下方的原因() {
        // Given
        val faults = LedgerFaults(write = ScriptedWriteFault(LedgerWriteTarget.OTHER_LOOKUP))
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY, faults = faults)
        val title = screen.string(R.string.orders_edit_label_add_payment_method)
        val nameLabel = screen.string(R.string.orders_detail_label_payment_method_name)
        val lastText = screen.string(R.string.common_ui_message_when_enabled_orders_using)
        val reason = screen.string(R.string.orders_general_message_payment_method_addition_failed)
        screen.openBlankForm()
        screen.selectSource(SeedFixtures.Lookups.SHOPEE)
        screen.openPaymentPicker()
        screen.click(title)
        screen.waitForDescription(nameLabel)
        screen.setFontScale(2f)
        // 橫向的高度放不下整張表單
        screen.rotate()
        screen.waitForDescription(nameLabel)
        screen.type(nameLabel, NEW_PAYMENT_METHOD)
        // 先收起鍵盤，表單的高度之後才不會改變
        screen.finishTyping(nameLabel)
        composeRule.onNode(hasText(lastText)).performScrollTo()
        composeRule.onNode(hasSetTextAction() and hasContentDescription(nameLabel)).assertIsNotDisplayed()

        // When
        screen.click(screen.string(R.string.orders_list_button_add))
        screen.waitForText(reason)
        composeRule.waitForIdle()

        // Then
        val heading = composeRule.onNode(hasText(title) and isHeading()).fetchSemanticsNode()
        composeRule.assertFullyShownBelow(NEW_PAYMENT_METHOD, heading.boundsInRoot)
        composeRule.assertFullyShownBelow(reason, heading.boundsInRoot)
        assertEquals(NEW_PAYMENT_METHOD, screen.fieldText(nameLabel))
    }

    // spectra-scenario: sheet-nested-presentation / Selecting from the order editor on Android
    /** 驗證選定訂單來源後，表單上唯一的 sheet 關閉，訂單來源列顯示所選 */
    @Test
    fun selectSource_選定後_選擇器關閉而且列上顯示所選() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        val windowsBeforeOpening = composeRule.countWindows()
        val pickerTitle = screen.openFormPicker(
            R.string.orders_detail_label_order_source,
            R.string.orders_edit_label_select_order_source,
        )
        val windowsWithPicker = composeRule.countWindows()

        // When
        screen.click(SeedFixtures.Lookups.SHOPEE)
        screen.waitUntilGone(pickerTitle)

        // Then
        val windows = listOf(windowsBeforeOpening, windowsWithPicker, composeRule.countWindows())
        assertEquals(listOf(1, 2, 1), windows)
        composeRule
            .formRow(screen.string(R.string.orders_detail_label_order_source), SeedFixtures.Lookups.SHOPEE)
            .assertExists("訂單來源列沒有顯示所選")
    }

    // spectra-scenario: standard-navigation-affordance / Adding an option with only a name from the order editor
    /** 驗證從商品類別的選擇器新增時出現一個對話框，只有一個名稱欄位、一段說明與新增、取消兩個動作 */
    @Test
    fun addCategory_從選擇器開啟_對話框有一個欄位與說明() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.openFormPicker(R.string.orders_list_label_item_category, R.string.orders_list_label_category1)
        val title = screen.string(R.string.orders_edit_label_add_item_category)

        // When
        screen.click(screen.string(R.string.orders_edit_label_add_category))
        screen.waitForText(title)

        // Then
        val inDialog = isInDialog(title)
        composeRule
            .onNode(hasSetTextAction() and inDialog)
            .assert(hasContentDescription(screen.string(R.string.orders_edit_label_category_name)))
        val actions = listOf(
            screen.string(R.string.orders_list_button_add),
            screen.string(R.string.common_action_cancel),
        )
        actions.forEach { composeRule.onNode(hasText(it) and hasClickAction() and inDialog).assertExists() }
        val texts = composeRule
            .onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.Text) and inDialog)
            .fetchSemanticsNodes()
            .flatMap { node -> node.config[SemanticsProperties.Text].map { it.text } }
        val message = screen.string(R.string.orders_edit_message_enter_new_item_category)
        assertEquals((actions + title + message).sorted(), texts.sorted())
    }

    /** 驗證新訂單使用偏好的幣別，而且四個商品類別都可以選 */
    @Test
    fun open_預設幣別是日圓_幣別是日圓而且列出主檔類別() {
        // Given
        val screen = app.launch(
            SeedProfile.LOOKUPS_ONLY,
            preferences = mapOf(PreferencesCodec.DEFAULT_CURRENCY_KEY to "JPY"),
        )

        // When
        screen.openBlankForm()
        assertCurrency(screen, "JPY")
        screen.openFormPicker(R.string.orders_list_label_item_category, R.string.orders_list_label_category1)

        // Then
        val missing = SeedFixtures.Lookups.CATEGORIES.filterNot(screen::isShown)
        assertEquals(emptyList(), missing)
    }

    /** 驗證三個必填欄位都填好之前不能儲存 */
    @Test
    fun save_填完客戶來源與類別_儲存由停用變成可用() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()

        // When
        val isEnabledAtFirst = composeRule.isSaveEnabled(screen)
        screen.type(screen.customerNameLabel, "王小明")
        screen.selectSource(SeedFixtures.Lookups.COMMUNITY)
        val isEnabledWithoutCategory = composeRule.isSaveEnabled(screen)
        screen.selectCategory(SeedFixtures.Lookups.CATEGORIES.first())

        // Then
        assertFalse(isEnabledAtFirst, "空白的表單可以儲存")
        assertFalse(isEnabledWithoutCategory, "還沒選商品類別就可以儲存")
        assertTrue(composeRule.isSaveEnabled(screen), "填完必填欄位還不能儲存")
    }

    /** 驗證儲存後表單關閉，清單出現新的訂單 */
    @Test
    fun save_填寫必填與實付金額_清單出現新訂單() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        screen.type(screen.customerNameLabel, "王小明")
        screen.selectSource(SeedFixtures.Lookups.COMMUNITY)
        screen.selectCategory(SeedFixtures.Lookups.CATEGORIES.first())
        screen.type(screen.chargedAmountLabel, "1200")

        // When
        screen.saveForm()

        // Then
        screen.waitForText("王小明")
        assertEquals<AppScreenKey>(AppScreenKey.OrderList, screen.topScreen)
    }

    /** 驗證編輯時說明訂購日期完整的時間 */
    @Test
    fun open_編輯既有訂單_顯示訂購日期與時間戳() {
        // Given
        val screen = app.launch(SeedProfile.MINIMAL_ORDERS)

        // When
        screen.openOrderForm(SeedFixtures.Orders.MINIMAL_TODAY)

        // Then
        val timestamp = formatDate(
            SeedFixtures.NOW.toEpochMilliseconds(),
            DateStyle.FULL_TIMESTAMP,
            SeedFixtures.TIME_ZONE,
            screen.locale,
        )
        composeRule
            .onNode(hasText(screen.string(R.string.orders_edit_label_order_date_timestamp, timestamp)))
            .performScrollTo()
            .assertIsDisplayed()
    }

    /** 驗證很快點兩下新增鍵時只開啟一層表單 */
    @Test
    fun open_連續點新增_只開啟一層表單() {
        // Given
        val screen = app.launch(SeedProfile.FULL_ORDERS)
        screen.openOrders()
        val addLabel = screen.string(R.string.orders_edit_label_add_order)
        screen.waitForDescription(addLabel)
        val navigation = screen.coordinator.navigation

        // When
        composeRule
            .onNode(hasContentDescription(addLabel) and hasClickAction())
            .performTouchInput { doubleClick() }
        screen.waitForDescription(screen.customerNameLabel)

        // Then
        val forms = screen.onMain {
            navigation.selectedBackStack.entries.count { it.key is AppScreenKey.OrderForm }
        }
        assertEquals(1, forms)
    }

    /** 驗證搜尋後選取另一個幣別時，訂單改用那個幣別 */
    @Test
    fun selectCurrency_搜尋後選取_訂單幣別改變() {
        // Given
        val screen = app.launch(SeedProfile.LOOKUPS_ONLY)
        screen.openBlankForm()
        val pickerTitle = screen.openFormPicker(
            R.string.orders_edit_label_currency,
            R.string.orders_edit_label_select_currency,
        )

        // When
        // 少一個字，才不會和選項的文字相同
        val query = currencySearchName("USD", screen.locale).dropLast(1)
        screen.type(screen.string(R.string.common_action_action_search), query)
        screen.waitUntilGone(currencyName("JPY", screen.locale))
        screen.click(currencyName("USD", screen.locale))

        // Then
        screen.waitUntilGone(pickerTitle)
        assertCurrency(screen, "USD")
    }

    /**
     * 開啟付款方式的選擇器
     *
     * @receiver 顯示著已經選好訂單來源的表單的畫面
     * @return 選擇器的標題
     */
    private fun ScreenDriver.openPaymentPicker(): String = openFormPicker(
        R.string.orders_list_label_payment_method,
        R.string.orders_list_label_select_payment_method,
    )

    /**
     * 在指定標題的對話框裡
     *
     * @param title 對話框的標題
     * @return 比對對話框內元素的條件
     */
    private fun isInDialog(title: String): SemanticsMatcher =
        hasAnyAncestor(isDialog() and hasAnyDescendant(hasText(title)))

    /**
     * 一個開關目前的狀態
     *
     * @param label 開關的名稱
     * @return 目前的狀態
     */
    private fun toggleState(label: String): ToggleableState = composeRule
        .onNode(isToggleable() and hasText(label))
        .fetchSemanticsNode()
        .config[SemanticsProperties.ToggleableState]

    /**
     * 讀取帳本裡的付款方式，不經過畫面
     *
     * @param screen 開著正式 App 的畫面
     * @return 每一種付款方式與它的分類
     */
    private fun readPaymentMethods(screen: ScreenDriver): List<PaymentMethodRow> {
        val environment = app.process.dependencies.environment
        val store = screen.onMain { environment.makePaymentMethodManagementStore() }
        screen.waitUntil { store.state.value.content is PaymentMethodManagementContent.Loaded }
        val content = screen.onMain {
            store.close()
            store.state.value.content
        }
        return assertIs<PaymentMethodManagementContent.Loaded>(content).items
    }

    /**
     * 確認表單上目前的幣別
     *
     * @param screen 顯示著訂單表單的畫面
     * @param currencyCode 幣別代碼
     */
    private fun assertCurrency(screen: ScreenDriver, currencyCode: String) {
        val label = screen.string(R.string.orders_edit_label_currency)
        composeRule
            .onNode(hasText(label) and hasStateDescription(currencyCode))
            .assertExists("幣別不是 $currencyCode")
    }

    /**
     * 在主檔更改一個商品類別的名稱，不經過畫面
     *
     * @param screen 開著正式 App 的畫面
     * @param name 目前的名稱
     * @param newName 新的名稱
     */
    private fun renameCategory(
        screen: ScreenDriver,
        name: String,
        newName: String,
    ) {
        val environment = app.process.dependencies.environment
        val store = screen.onMain { environment.makeLookupManagementStore(LookupManagementKind.CATEGORY) }
        screen.waitUntil { store.state.value.content is LookupManagementContent.Loaded }
        screen.onMain {
            store.send(LookupManagementIntent.EditTapped(name))
            store.send(LookupManagementIntent.NameChanged(newName))
            store.send(LookupManagementIntent.SaveTapped)
        }
        screen.waitUntil {
            val content = store.state.value.content
            content is LookupManagementContent.Loaded && newName in content.items
        }
        screen.onMain { store.close() }
    }

    /** 測試新增的選項 */
    private companion object {

        /** 主檔沒有的訂單來源 */
        const val NEW_SOURCE = "快閃市集"

        /** 主檔沒有的付款方式 */
        const val NEW_PAYMENT_METHOD = "街口支付"
    }
}
