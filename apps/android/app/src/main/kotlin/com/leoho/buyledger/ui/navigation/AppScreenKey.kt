package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.R
import kotlinx.serialization.Serializable

/** App 的每一個畫面 */
@Serializable
sealed interface AppScreenKey : ScreenKey {

    /** 沒有另外指定時是分頁裡的一般畫面 */
    override val presentation: ScreenPresentation
        get() = ScreenPresentation.Screen

    /** 總覽，總覽分頁的第一個畫面 */
    @Serializable
    data object Dashboard : AppScreenKey

    /** 訂單清單，訂單分頁的第一個畫面 */
    @Serializable
    data object OrderList : AppScreenKey

    /**
     * 一筆訂單的詳情
     *
     * @property orderId 訂單編號
     */
    @Serializable
    data class OrderDetail(val orderId: String) : AppScreenKey

    /**
     * 新增、編輯訂單，或確認合併後內容的表單
     *
     * @property opening 開啟表單的方式
     */
    @Serializable
    data class OrderForm(val opening: OrderFormOpening) : AppScreenKey {

        /** 蓋住分頁列，避免編輯途中切換分頁 */
        override val presentation: ScreenPresentation
            get() = ScreenPresentation.Form
    }

    /**
     * 選擇要和一筆訂單合併的另一筆，以及要保留的照片
     *
     * @property primaryId 主訂單編號
     */
    @Serializable
    data class OrderMerge(val primaryId: String) : AppScreenKey {

        /** 蓋住分頁列，避免合併途中切換分頁 */
        override val presentation: ScreenPresentation
            get() = ScreenPresentation.Form
    }

    /**
     * 目前列出訂單的 AI 摘要
     *
     * 內容含商品明細，而且重新開啟會再產生一次費用，所以只記編號，內容由 [OrdersCoordinator] 放在記憶體
     *
     * @property requestId [OrdersCoordinator.aiSummaryRequest] 使用的編號
     */
    @Serializable
    data class AISummary(val requestId: Long) : AppScreenKey {

        /** 從訂單清單開啟的 sheet */
        override val presentation: ScreenPresentation
            get() = ScreenPresentation.Sheet(R.string.orders_general_label_ai_item_summary)

        /** 行程終止後內容已經不在，不還原 */
        override val isPersistent: Boolean
            get() = false
    }

    /** 開團清單，開團分頁的第一個畫面 */
    @Serializable
    data object CampaignList : AppScreenKey

    /**
     * 一個開團的詳情
     *
     * @property campaignId 開團的識別碼
     */
    @Serializable
    data class CampaignDetail(val campaignId: String) : AppScreenKey

    /**
     * 新增或編輯開團的表單
     *
     * @property campaignId 要編輯的開團識別碼；新增時為 `null`
     */
    @Serializable
    data class CampaignForm(val campaignId: String?) : AppScreenKey {

        /** 蓋住分頁列，避免編輯途中切換分頁 */
        override val presentation: ScreenPresentation
            get() = ScreenPresentation.Form
    }

    /** 分析，分析分頁的第一個畫面 */
    @Serializable
    data object Insights : AppScreenKey

    /** 工具、主檔與設定的入口，更多分頁的第一個畫面 */
    @Serializable
    data object More : AppScreenKey

    /** 匯率工具 */
    @Serializable
    data object ExchangeRates : AppScreenKey

    /** 客戶名單 */
    @Serializable
    data object Customers : AppScreenKey

    /** 訂單來源的管理 */
    @Serializable
    data object OrderSources : AppScreenKey

    /** 商品類別的管理 */
    @Serializable
    data object ProductCategories : AppScreenKey

    /** 付款方式的管理 */
    @Serializable
    data object PaymentMethods : AppScreenKey

    /** 費用項目的管理 */
    @Serializable
    data object FeeItems : AppScreenKey

    /** 對帳狀態的管理 */
    @Serializable
    data object ReconciliationStatuses : AppScreenKey

    /** 報價試算 */
    @Serializable
    data object Quote : AppScreenKey

    /** 設定 */
    @Serializable
    data object Settings : AppScreenKey
}
