//
//  AppDestinationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `AppDestination` 的單元測試，涵蓋共用模組每種目的地的對映
struct AppDestinationTests {

    /// 驗證帶名稱的目的地保留名稱，沒有名稱的目的地各對映成自己的種類
    ///
    /// - Parameter destination: 預期對映成的目的地
    @Test(
        "共用模組的每種目的地各對映成一種",
        arguments: [
            AppDestination.ordersOfCustomer(customerName: "林小明"),
            .migrationStatus,
            .settings,
            .allCampaigns,
            .orderDetail(orderID: "A1"),
            .orderForm(
                OrderFormSeed(
                    SharedPresentation.orderedit.OrderEditSeed.New(campaignName: "四月韓國團")
                )
            ),
            .orderMerge(primaryID: "A1"),
            .allOrders,
            .ordersOfCategory(categoryName: "美妝"),
            .campaignDetail(campaignID: "C1"),
            .campaignForm(campaignID: "C1"),
            .campaignForm(campaignID: nil),
        ]
    )
    func init_共用模組的目的地_對映成同一種(destination: AppDestination) {
        // Given
        let shared = makeSharedDestination(for: destination)

        // When
        let mapped = AppDestination(shared)

        // Then
        #expect(mapped == destination)
    }
}

// MARK: - Private Method

private extension AppDestinationTests {

    /// 建立和預期值內容相同的共用模組目的地
    ///
    /// - Parameter destination: 預期對映成的目的地
    /// - Returns: 共用模組的目的地
    func makeSharedDestination(
        for destination: AppDestination
    ) -> any SharedPresentation.Destination {
        switch destination {
        case .ordersOfCustomer(let customerName):
            SharedPresentation.Destination.OrdersOfCustomer(customerName: customerName)

        case .migrationStatus:
            SharedPresentation.Destination.MigrationStatus.shared

        case .settings:
            SharedPresentation.Destination.Settings.shared

        case .allCampaigns:
            SharedPresentation.Destination.AllCampaigns.shared

        case .orderDetail(let orderID):
            SharedPresentation.Destination.OrderDetail(orderId: orderID)

        case .orderForm(let seed):
            SharedPresentation.Destination.OrderForm(seed: seed.shared)

        case .orderMerge(let primaryID):
            SharedPresentation.Destination.OrderMerge(primaryId: primaryID)

        case .allOrders:
            SharedPresentation.Destination.AllOrders.shared

        case .ordersOfCategory(let categoryName):
            SharedPresentation.Destination.OrdersOfCategory(categoryName: categoryName)

        case .campaignDetail(let campaignID):
            SharedPresentation.Destination.CampaignDetail(campaignId: campaignID)

        case .campaignForm(let campaignID):
            SharedPresentation.Destination.CampaignForm(campaignId: campaignID)
        }
    }
}
