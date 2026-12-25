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

        /// 指定開團的詳情
        case campaignNamed = "指定開團的詳情"

        /// 新增訂單的表單
        case newOrder = "新增訂單的表單"

        /// 全部訂單的清單
        case allOrders = "全部訂單的清單"

        /// 指定商品類別的訂單
        case ordersOfCategory = "指定商品類別的訂單"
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

        case .campaignNamed:
            .campaignNamed(campaignName: "四月韓國團")

        case .newOrder:
            .newOrder

        case .allOrders:
            .allOrders

        case .ordersOfCategory:
            .ordersOfCategory(categoryName: "美妝")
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

        case .campaignNamed:
            SharedPresentation.Destination.CampaignNamed(campaignName: "四月韓國團")

        case .newOrder:
            SharedPresentation.Destination.NewOrder.shared

        case .allOrders:
            SharedPresentation.Destination.AllOrders.shared

        case .ordersOfCategory:
            SharedPresentation.Destination.OrdersOfCategory(categoryName: "美妝")
        }
    }
}
