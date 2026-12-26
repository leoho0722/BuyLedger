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
    /// - Parameter scenario: 共用模組的目的地與預期的對映
    @Test("共用模組的每種目的地各對映成一種", arguments: DestinationScenario.allCases)
    func init_共用模組的目的地_對映成同一種(scenario: DestinationScenario) {
        // Given
        let shared = makeSharedDestination(for: scenario)

        // When
        let destination = AppDestination(shared)

        // Then
        #expect(destination == scenario.expectedDestination)
    }
}

// MARK: - Nested Types

extension AppDestinationTests {

    /// 共用模組的一種目的地
    enum DestinationScenario: String, CaseIterable, CustomTestStringConvertible {

        /// 指定客戶的訂單
        case ordersOfCustomer = "指定客戶的訂單"

        /// 資料遷移狀態頁
        case migrationStatus = "資料遷移狀態頁"

        /// 設定頁
        case settings = "設定頁"

        /// 開團清單
        case allCampaigns = "開團清單"

        /// 一筆訂單的詳情
        case orderDetail = "一筆訂單的詳情"

        /// 訂單表單
        case orderForm = "訂單表單"

        /// 選擇要合併的另一筆訂單
        case orderMerge = "選擇要合併的另一筆訂單"

        /// 全部訂單的清單
        case allOrders = "全部訂單的清單"

        /// 指定商品類別的訂單
        case ordersOfCategory = "指定商品類別的訂單"

        /// 一個開團的詳情
        case campaignDetail = "一個開團的詳情"

        /// 編輯既有開團的表單
        case campaignEditForm = "編輯既有開團的表單"

        /// 新增開團的表單
        case campaignAdditionForm = "新增開團的表單"
    }
}

// MARK: - Computed Properties

extension AppDestinationTests.DestinationScenario {

    /// 顯示在測試結果裡的情境名稱
    var testDescription: String {
        rawValue
    }

    /// 預期對映成的目的地
    var expectedDestination: AppDestination {
        switch self {
        case .ordersOfCustomer:
            .ordersOfCustomer(customerName: "林小明")

        case .migrationStatus:
            .migrationStatus

        case .settings:
            .settings

        case .allCampaigns:
            .allCampaigns

        case .orderDetail:
            .orderDetail(orderID: "A1")

        case .orderForm:
            .orderForm(
                OrderFormSeed(
                    SharedPresentation.orderedit.OrderEditSeed.New(campaignName: "四月韓國團")
                )
            )

        case .orderMerge:
            .orderMerge(primaryID: "A1")

        case .allOrders:
            .allOrders

        case .ordersOfCategory:
            .ordersOfCategory(categoryName: "美妝")

        case .campaignDetail:
            .campaignDetail(campaignID: "C1")

        case .campaignEditForm:
            .campaignForm(campaignID: "C1")

        case .campaignAdditionForm:
            .campaignForm(campaignID: nil)
        }
    }
}

// MARK: - Private Method

private extension AppDestinationTests {

    /// 建立情境對應的共用模組目的地
    ///
    /// - Parameter scenario: 目的地的種類
    /// - Returns: 共用模組的目的地
    func makeSharedDestination(
        for scenario: DestinationScenario
    ) -> any SharedPresentation.Destination {
        switch scenario {
        case .ordersOfCustomer:
            SharedPresentation.Destination.OrdersOfCustomer(customerName: "林小明")

        case .migrationStatus:
            SharedPresentation.Destination.MigrationStatus.shared

        case .settings:
            SharedPresentation.Destination.Settings.shared

        case .allCampaigns:
            SharedPresentation.Destination.AllCampaigns.shared

        case .orderDetail:
            SharedPresentation.Destination.OrderDetail(orderId: "A1")

        case .orderForm:
            SharedPresentation.Destination.OrderForm(
                seed: SharedPresentation.orderedit.OrderEditSeed.New(campaignName: "四月韓國團")
            )

        case .orderMerge:
            SharedPresentation.Destination.OrderMerge(primaryId: "A1")

        case .allOrders:
            SharedPresentation.Destination.AllOrders.shared

        case .ordersOfCategory:
            SharedPresentation.Destination.OrdersOfCategory(categoryName: "美妝")

        case .campaignDetail:
            SharedPresentation.Destination.CampaignDetail(campaignId: "C1")

        case .campaignEditForm:
            SharedPresentation.Destination.CampaignForm(campaignId: "C1")

        case .campaignAdditionForm:
            SharedPresentation.Destination.CampaignForm(campaignId: nil)
        }
    }
}
