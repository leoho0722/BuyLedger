//
//  OrderListValueMappingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 訂單清單使用的列舉與類別分組，和共用模組互相對映的單元測試
@MainActor
struct OrderListValueMappingTests {

    /// 驗證四種日期區間兩個方向都逐一對映，沒有遺漏
    @Test("日期區間兩個方向逐一對映")
    func datePeriod_每個區間_兩個方向逐一對映() {
        // Given
        let shared: [SharedPresentation.orderlist.OrderListDatePeriod] = [
            .ALL,
            .THIS_WEEK,
            .THIS_MONTH,
            .LAST_MONTH,
        ]

        // When
        let mapped = shared.map { OrderDatePeriod($0) }

        // Then
        #expect(mapped == [.all, .thisWeek, .thisMonth, .lastMonth])
        #expect(mapped.map(\.sharedDatePeriod) == shared)
        #expect(
            shared.count == SharedPresentation.orderlist.OrderListDatePeriod.allCases.count
        )
        #expect(OrderDatePeriod.allCases.count == 4)
    }

    /// 驗證兩種類別分組兩個方向都逐一對映，沒有遺漏
    @Test("類別分組的種類兩個方向逐一對映")
    func categoryGroupKind_每個種類_兩個方向逐一對映() {
        // Given
        let shared: [SharedPresentation.orderlist.OrderListCategoryGroupKind] = [.ONGOING, .CLOSED]

        // When
        let mapped = shared.map { OrderCategoryGroups.Kind($0) }

        // Then
        #expect(mapped == [.ongoing, .closed])
        #expect(mapped.map(\.sharedCategoryGroupKind) == shared)
        #expect(
            shared.count == SharedPresentation.orderlist.OrderListCategoryGroupKind.allCases.count
        )
        #expect(OrderCategoryGroups.Kind.allCases.count == 2)
    }

    /// 驗證類別分組的可見類別、兩種筆數與展開狀態都對映
    @Test("類別分組的每個欄位逐一對映")
    func categoryGroup_分組內容_欄位逐一對映() {
        // Given
        let group = SharedPresentation.orderlist.OrderListCategoryGroup(
            kind: .CLOSED,
            visibleCategories: ["書籍", "食品"],
            displayedCount: 2,
            selectedCount: 1,
            isExpanded: true
        )

        // When
        let display = OrderCategoryGroups.Display(group)

        // Then
        #expect(
            display == OrderCategoryGroups.Display(
                kind: .closed,
                visibleCategories: ["書籍", "食品"],
                displayedCount: 2,
                selectedCount: 1,
                isExpanded: true
            )
        )
    }

    // spectra-scenario: honest-state-feedback / Order list failure is not shown as an empty result
    /// 驗證三種讀取進度逐一對映，失敗時帶著告訴使用者訂單沒有載入的訊息，不當成沒有訂單
    ///
    /// - Throws: 失敗沒有訊息時由 `#require` 丟出
    @Test("讀取進度逐一對映，失敗時帶著訊息")
    func loadState_每種進度_失敗時帶著訊息() throws {
        // Given
        let shared: [SharedPresentation.orderlist.OrderListLoadState] = [.LOADING, .LOADED, .FAILED]

        // When
        let mapped = shared.map { OrdersLoadState($0) }

        // Then
        let failure = try #require(mapped.last)
        #expect(mapped.dropLast() == [.loading, .loaded])
        #expect(failure == .failed("orders.general.message.ordersLoadedTry"))
        #expect(
            AppLanguage.traditionalChinese.resolve("orders.general.message.ordersLoadedTry")
                == "訂單載入失敗，請稍後再試。"
        )
        #expect(shared.count == SharedPresentation.orderlist.OrderListLoadState.allCases.count)
    }

    /// 驗證每個訂單狀態轉成共用模組的狀態後，再轉回來是同一個
    @Test("訂單狀態轉成共用模組的狀態")
    func sharedOrderStatus_每個狀態_逐一對映() {
        // Given
        let statuses: [OrderStatus] = [
            .quoting,
            .confirmed,
            .purchased,
            .shipping,
            .partiallyArrived,
            .arrived,
            .delivered,
            .pickedUp,
            .cancelled,
            .merged,
        ]

        // When
        let shared = statuses.map(\.sharedOrderStatus)

        // Then
        #expect(
            shared == [
                .QUOTING,
                .CONFIRMED,
                .PURCHASED,
                .SHIPPING,
                .PARTIALLY_ARRIVED,
                .ARRIVED,
                .DELIVERED,
                .PICKED_UP,
                .CANCELLED,
                .MERGED,
            ]
        )
        #expect(shared.map { OrderStatus($0) } == statuses)
        #expect(statuses.count == OrderStatus.allCases.count)
    }

    /// 驗證沒有指定狀態時是全部，指定時是那個狀態，取回的狀態和傳入的相同
    @Test("狀態篩選由選填的狀態建立")
    func statusFilter_有無狀態_對映成全部或指定狀態() {
        // Given
        let statuses: [OrderStatus?] = [nil, .shipping]

        // When
        let filters = statuses.map { OrderStatusFilter($0) }

        // Then
        #expect(filters == [.all, .status(.shipping)])
        #expect(filters.map(\.orderStatus) == statuses)
    }
}
