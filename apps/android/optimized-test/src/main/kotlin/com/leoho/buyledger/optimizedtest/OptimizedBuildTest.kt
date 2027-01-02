package com.leoho.buyledger.optimizedtest

import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test

/** 測試的客戶名稱 */
private const val CUSTOMER_NAME = "王小明"

/** 測試的開團名稱 */
private const val CAMPAIGN_NAME = "五月日本團"

/**
 * 測試縮減過的 App：序列化與反射只在縮減之後才會出錯，其他測試跑的是沒有縮減的版本
 *
 * 從最近使用的畫面移除 App 也在這裡測試，和 App 同一個行程的測試會跟著結束
 */
class OptimizedBuildTest {

    /** 縮減過的 App */
    private val app = OptimizedApp()

    /** 每個測試都從沒有資料的 App 開始 */
    @Before
    fun startFresh() {
        app.startFresh()
    }

    /** 驗證新增的訂單在 App 強制停止之後仍在清單裡 */
    @Test
    fun saveOrder_強制停止再開啟_訂單仍在清單() {
        // Given
        createOrder()

        // When
        app.forceStopAndReopen()
        app.tap("orders_list_title")

        // Then
        app.waitForText(CUSTOMER_NAME)
    }

    /** 驗證新增訂單輸入到一半時系統終止行程，回來之後表單與輸入都還在 */
    @Test
    fun restart_新增訂單輸入到一半_輸入還在() {
        // Given
        openNewOrder()
        app.type("orders_list_label_customer_name", CUSTOMER_NAME)

        // When
        app.killInBackgroundAndReopen()

        // Then
        assertEquals(CUSTOMER_NAME, app.fieldText("orders_list_label_customer_name"))
    }

    /** 驗證開著訂單詳情時系統終止行程，回來之後停在同一筆訂單的詳情 */
    @Test
    fun restart_開著訂單詳情_停在同一筆詳情() {
        // Given
        createOrder()
        app.tapText(CUSTOMER_NAME)
        app.waitForBackButton()

        // When
        app.killInBackgroundAndReopen()

        // Then
        app.waitForBackButton()
        app.waitForText(CUSTOMER_NAME)
    }

    // spectra-scenario: android-app / A launch after the user closed the app
    // spectra-scenario: interface-consistency / Relaunch returns to the overview tab
    /** 驗證開著開團詳情時從最近使用的畫面移除 App，再開啟時從總覽開始 */
    @Test
    fun open_開著開團詳情時移除App_從總覽開始() {
        // Given
        createCampaign()
        app.tapText(CAMPAIGN_NAME)
        app.waitForBackButton()

        // When
        app.removeFromRecents()
        app.open()

        // Then
        // 分頁列一直有「總覽」，所以看總覽在還沒有訂單時才有的文字
        app.waitForLabel("dashboard_overview_label_welcome_buyledger")
        app.waitUntilGone("orders_general_label_campaign_details")
    }

    /** 新增一個只有名稱的開團，回到開團清單 */
    private fun createCampaign() {
        app.tap("orders_detail_title_campaigns")
        app.tap("campaigns_list_label_add_campaign")
        app.type("orders_detail_label_campaign_name", CAMPAIGN_NAME)
        app.tap("orders_edit_button_save")
        app.waitUntilGone("orders_edit_button_save")
    }

    /** 開啟新增訂單的表單 */
    private fun openNewOrder() {
        app.tap("orders_list_title")
        app.tap("orders_edit_label_add_order")
    }

    /** 新增一筆只有必填欄位的訂單，訂單來源與類別也在表單裡新增 */
    private fun createOrder() {
        openNewOrder()
        app.type("orders_list_label_customer_name", CUSTOMER_NAME)
        addOption(
            rowName = "orders_detail_label_order_source",
            addName = "orders_edit_label_add_source",
            fieldName = "orders_edit_label_source_name",
            option = "社團",
        )
        addOption(
            rowName = "orders_list_label_item_category",
            addName = "orders_edit_label_add_category",
            fieldName = "orders_edit_label_category_name",
            option = "食品",
        )
        app.tap("orders_edit_button_save")
        app.waitUntilGone("orders_edit_button_save")
    }

    /**
     * 在表單的選擇器新增一個選項，新增後自動選取
     *
     * @param rowName 開啟選擇器的那一列
     * @param addName 選擇器裡新增的按鈕
     * @param fieldName 名稱的欄位
     * @param option 新的選項
     */
    private fun addOption(
        rowName: String,
        addName: String,
        fieldName: String,
        option: String,
    ) {
        app.tap(rowName)
        app.tap(addName)
        app.type(fieldName, option)
        app.tap("orders_list_button_add")
        app.waitUntilGone(addName)
    }
}
