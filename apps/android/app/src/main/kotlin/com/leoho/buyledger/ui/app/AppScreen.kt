package com.leoho.buyledger.ui.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import com.leoho.buyledger.AppDependencies
import com.leoho.buyledger.shared.presentation.lookups.management.LookupManagementKind
import com.leoho.buyledger.ui.aisummary.AiSummaryRoute
import com.leoho.buyledger.ui.campaigns.CampaignDetailRoute
import com.leoho.buyledger.ui.campaigns.CampaignEditFormRoute
import com.leoho.buyledger.ui.campaigns.CampaignListRoute
import com.leoho.buyledger.ui.customers.CustomersRoute
import com.leoho.buyledger.ui.dashboard.DashboardRoute
import com.leoho.buyledger.ui.fx.FxRoute
import com.leoho.buyledger.ui.insights.InsightsRoute
import com.leoho.buyledger.ui.lookups.FeeItemsRoute
import com.leoho.buyledger.ui.lookups.LookupManagementRoute
import com.leoho.buyledger.ui.lookups.OrderSourcesRoute
import com.leoho.buyledger.ui.lookups.PaymentMethodsRoute
import com.leoho.buyledger.ui.more.MoreRoute
import com.leoho.buyledger.ui.navigation.AppCoordinator
import com.leoho.buyledger.ui.navigation.AppScreenKey
import com.leoho.buyledger.ui.navigation.BackStackEntry
import com.leoho.buyledger.ui.orders.detail.OrderDetailRoute
import com.leoho.buyledger.ui.orders.edit.OrderEditRoute
import com.leoho.buyledger.ui.orders.list.OrdersRoute
import com.leoho.buyledger.ui.orders.merge.OrderMergeRoute
import com.leoho.buyledger.ui.quote.QuoteRoute
import com.leoho.buyledger.ui.settings.SettingsRoute
import java.time.ZoneId

/**
 * 返回堆疊上的一個畫面：從 [dependencies] 取出這個畫面用到的物件，再交給它的 Route
 *
 * 每個畫面由這裡決定用到哪些物件，Route 不收整組 [AppDependencies]
 *
 * @param entry 要顯示的那一層
 * @param dependencies 整個行程共用的物件
 * @param timeZone 裝置目前的時區
 * @param coordinator 這個 Activity 的導覽
 */
@Composable
internal fun AppScreen(
    entry: BackStackEntry<AppScreenKey>,
    dependencies: AppDependencies,
    timeZone: ZoneId,
    coordinator: AppCoordinator,
) {
    val back = { coordinator.navigation.remove(entry) }
    when (val key = entry.key) {
        AppScreenKey.Dashboard -> coordinator.rootStores?.let {
            DashboardRoute(store = it.dashboard, timeZone = timeZone)
        }

        AppScreenKey.OrderList -> coordinator.rootStores?.let {
            OrdersRoute(list = it.orderList, coordinator = coordinator.orders, timeZone = timeZone)
        }

        AppScreenKey.CampaignList -> coordinator.rootStores?.let {
            CampaignListRoute(list = it.campaignList, coordinator = coordinator.campaigns)
        }

        AppScreenKey.Insights -> coordinator.rootStores?.let { InsightsRoute(store = it.insights) }

        AppScreenKey.More -> MoreRoute(coordinator.more)

        AppScreenKey.Settings -> SettingsRoute(
            makeStore = { dependencies.environment.makeSettingsStore(dependencies.appVersion) },
            coordinator = coordinator.more,
            onBack = back,
        )

        AppScreenKey.Customers -> CustomersRoute(
            makeStore = dependencies.environment::makeCustomersStore,
            timeZone = timeZone,
            coordinator = coordinator.more,
            onBack = back,
        )

        AppScreenKey.ProductCategories -> LookupManagementRoute(
            kind = LookupManagementKind.CATEGORY,
            makeStore = dependencies.environment::makeLookupManagementStore,
            onBack = back,
        )

        AppScreenKey.ReconciliationStatuses -> LookupManagementRoute(
            kind = LookupManagementKind.RECONCILIATION_STATUS,
            makeStore = dependencies.environment::makeLookupManagementStore,
            onBack = back,
        )

        AppScreenKey.PaymentMethods -> PaymentMethodsRoute(
            makeStore = dependencies.environment::makePaymentMethodManagementStore,
            onBack = back,
        )

        AppScreenKey.OrderSources -> OrderSourcesRoute(
            makeStore = dependencies.environment::makeOrderSourceManagementStore,
            onBack = back,
        )

        AppScreenKey.FeeItems -> FeeItemsRoute(
            makeStore = dependencies.environment::makeFeeItemManagementStore,
            onBack = back,
        )

        is AppScreenKey.CampaignDetail -> coordinator.rootStores?.let { stores ->
            CampaignDetailRoute(
                entryId = entry.id,
                campaignId = key.campaignId,
                list = stores.campaignList,
                makeStore = { isShowingUnpaidOnly ->
                    dependencies.environment.makeCampaignDetailStore(key.campaignId, isShowingUnpaidOnly)
                },
                timeZone = timeZone,
                coordinator = coordinator.campaigns,
                onBack = back,
            )
        }

        is AppScreenKey.CampaignForm -> CampaignEditFormRoute(
            entryId = entry.id,
            makeStore = { dependencies.environment.makeCampaignEditFormStore(key.campaignId) },
            timeZone = timeZone,
            coordinator = coordinator.campaigns,
        )

        is AppScreenKey.OrderDetail -> coordinator.rootStores?.let { stores ->
            OrderDetailRoute(
                entryId = entry.id,
                orderId = key.orderId,
                list = stores.orderList,
                makeStore = { dependencies.environment.makeOrderDetailStore(key.orderId) },
                timeZone = timeZone,
                coordinator = coordinator.orders,
                onBack = back,
            )
        }

        is AppScreenKey.OrderForm -> OrderEditRoute(
            entryId = entry.id,
            opening = key.opening,
            makeStore = dependencies.environment::makeOrderEditStore,
            timeZone = timeZone,
            photoLoader = dependencies.orderPhotoLoader,
            photoWriter = dependencies.stagedPhotoWriter,
            coordinator = coordinator.orders,
        )

        is AppScreenKey.OrderMerge -> OrderMergeRoute(
            entryId = entry.id,
            makeStore = { dependencies.environment.makeOrderMergeStore(key.primaryId) },
            timeZone = timeZone,
            photoLoader = dependencies.orderPhotoLoader,
            coordinator = coordinator.orders,
        )

        AppScreenKey.ExchangeRates -> FxRoute(
            makeStore = dependencies.environment::makeFxStore,
            timeZone = timeZone,
            onBack = back,
        )

        AppScreenKey.Quote -> QuoteRoute(makeStore = dependencies.environment::makeQuoteStore, onBack = back)

        is AppScreenKey.AiSummary -> {
            // 內容關閉後就清掉，只在第一次顯示時讀取
            val request = remember(key) { coordinator.orders.aiSummaryRequest(key.requestId) }
            if (request != null) {
                AiSummaryRoute(
                    makeStore = {
                        dependencies.environment.makeAiSummaryStore(
                            prompt = request.prompt,
                            providerId = request.providerId,
                            chosenModel = request.chosenModel,
                        )
                    },
                    onOutput = { coordinator.orders.handleAiSummary(entry.id, it) },
                )
            }
        }
    }
}
