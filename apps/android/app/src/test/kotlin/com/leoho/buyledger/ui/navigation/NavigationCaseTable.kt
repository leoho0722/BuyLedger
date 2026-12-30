package com.leoho.buyledger.ui.navigation

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File

/** 案例表的位置；單元測試的工作目錄是模組的目錄 */
private val tableFile = File("../../../shared/fixtures/platform/navigation-cases.json")

/**
 * 兩個平台共用的導覽案例表
 *
 * 畫面寫成 `種類:參數`，例如 `orderDetail:A`、`orderForm:existing:A`；`aboveSettings` 是設定上面的任何一個畫面
 *
 * @property formatVersion 檔案格式的版本
 * @property subject 主題名稱
 * @property cases 全部案例
 */
@Serializable
internal data class NavigationCaseTable(
    val formatVersion: Int,
    val subject: String,
    val cases: List<NavigationCase>,
) {

    /** 讀取案例表 */
    companion object {

        /**
         * 讀出 repo 內的案例表；有不認得的欄位時失敗
         *
         * @return 案例表的內容
         */
        fun read(): NavigationCaseTable = Json.decodeFromString(tableFile.readText())
    }
}

/**
 * 一個案例
 *
 * @property name 案例名稱
 * @property row 導覽規則的編號，同一條規則可以有多個案例
 * @property platforms 適用的平台
 * @property input 一開始的狀態與依序發生的事
 * @property expected 全部發生之後的結果
 */
@Serializable
internal data class NavigationCase(
    val name: String,
    val row: Int,
    val platforms: List<String> = listOf("android", "ios"),
    val input: NavigationInput,
    val expected: NavigationExpectation,
)

/**
 * 案例的輸入
 *
 * @property start 一開始的狀態
 * @property events 依序發生的事
 */
@Serializable
internal data class NavigationInput(val start: NavigationStart, val events: List<NavigationEvent>)

/**
 * 一開始的狀態
 *
 * @property tab 目前的分頁
 * @property stacks 每個分頁在第一個畫面之上的畫面；沒有列出的分頁停在第一個畫面
 * @property form 目前分頁開著的表單；沒有時為 `null`
 * @property listedOrders 訂單清單列出的訂單編號
 * @property isDataAvailable 帳本是否可以使用
 */
@Serializable
internal data class NavigationStart(
    val tab: String,
    val stacks: Map<String, List<String>> = emptyMap(),
    val form: String? = null,
    val listedOrders: List<String> = emptyList(),
    val isDataAvailable: Boolean = true,
)

/** 發生的一件事，以 `type` 區分 */
@Serializable
internal sealed interface NavigationEvent {

    /**
     * 使用者選擇分頁
     *
     * @property tab 分頁
     */
    @Serializable
    @SerialName("selectTab")
    data class SelectTab(val tab: String) : NavigationEvent

    /**
     * 畫面或通知要求開啟一個目的地
     *
     * @property destination 目的地
     * @property listedOrders 篩選條件改變之後清單列出的訂單；`null` 時不改變
     */
    @Serializable
    @SerialName("navigate")
    data class Navigate(val destination: String, val listedOrders: List<String>? = null) : NavigationEvent

    /**
     * 使用者從更多分頁開啟一個工具
     *
     * @property screen 工具的畫面
     */
    @Serializable
    @SerialName("openTool")
    data class OpenTool(val screen: String) : NavigationEvent

    /**
     * 一個畫面送出輸出；畫面已經關閉時是晚到的輸出
     *
     * @property screen 送出的畫面
     * @property output 輸出的名稱
     * @property value 輸出的內容；沒有內容時為 `null`
     * @property isTaken 是否立刻取走；`false` 時留到畫面關閉
     */
    @Serializable
    @SerialName("screenOutput")
    data class ScreenOutput(
        val screen: String,
        val output: String,
        val value: String? = null,
        val isTaken: Boolean = true,
    ) : NavigationEvent

    /**
     * 使用者在同一輪連續改變清單的篩選條件，最後才取走輸出
     *
     * @property results 每次改變之後列出的訂單編號
     */
    @Serializable
    @SerialName("listFiltersChanged")
    data class ListFiltersChanged(val results: List<List<String>>) : NavigationEvent

    /**
     * 篩選條件沒有改變，但列出的訂單不同
     *
     * @property listedOrders 目前列出的訂單編號
     */
    @Serializable
    @SerialName("listContentChanged")
    data class ListContentChanged(val listedOrders: List<String>) : NavigationEvent

    /**
     * 換日之後不在日期區間裡的訂單
     *
     * @property orders 訂單編號
     */
    @Serializable
    @SerialName("ordersExcludedByDatePeriod")
    data class OrdersExcludedByDatePeriod(val orders: List<String>) : NavigationEvent

    /**
     * 訂單已經刪除
     *
     * @property orders 訂單編號
     */
    @Serializable
    @SerialName("orderRemoved")
    data class OrderRemoved(val orders: List<String>) : NavigationEvent

    /** 使用者返回上一層 */
    @Serializable
    @SerialName("back")
    data object Back : NavigationEvent

    /** 使用者看過詳情關閉的原因 */
    @Serializable
    @SerialName("acknowledgeNotice")
    data object AcknowledgeNotice : NavigationEvent
}

/**
 * 案例的結果
 *
 * @property tab 目前的分頁
 * @property stacks 每個分頁在第一個畫面之上的畫面，不含表單；沒有列出的分頁和一開始相同
 * @property form 開著的表單；沒有時為 `null`
 * @property opened 過程中建立的畫面，不含一開始就有的；重建的畫面同時列在 [closed]
 * @property closed 過程中關閉的畫面
 * @property listRequest 訂單清單收到的篩選要求；沒有時為 `null`
 * @property closedDetailNotice 還沒看過的詳情關閉原因；沒有時為 `null`
 * @property isShowingUnpaidOnly 下一個開團詳情是否只看未收款的訂單
 * @property tabVisibility 根畫面的 Store 建立之後，依序被告知顯示或離開的分頁，寫成 `orders:visible` 或 `orders:hidden`；
 * `null` 時不檢查
 */
@Serializable
internal data class NavigationExpectation(
    val tab: String,
    val stacks: Map<String, List<String>> = emptyMap(),
    val form: String? = null,
    val opened: List<String> = emptyList(),
    val closed: List<String> = emptyList(),
    val listRequest: String? = null,
    val closedDetailNotice: String? = null,
    val isShowingUnpaidOnly: Boolean = false,
    val tabVisibility: List<String>? = null,
)
