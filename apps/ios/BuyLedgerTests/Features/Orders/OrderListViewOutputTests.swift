//
//  OrderListViewOutputTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `OrderListViewOutput` 的單元測試，涵蓋共用模組每種輸出的對映
struct OrderListViewOutputTests {

    /// 驗證清單的五種輸出各對映成同一種，並保留各自的內容；沒有選過模型時仍是 `nil`
    @Test("清單的每種輸出各對映成一種")
    func init_共用模組的每種輸出_逐一對映() {
        // Given
        let outputs: [any SharedPresentation.orderlist.OrderListOutput] = [
            SharedPresentation.orderlist.OrderListOutput.Navigate(
                destination: SharedPresentation.Destination.OrderMerge(primaryId: "O1")
            ),
            SharedPresentation.orderlist.OrderListOutput.AISummaryRequested(
                prompt: "整理成採購清單",
                providerId: "anthropic",
                chosenModel: "claude-haiku-5-5"
            ),
            SharedPresentation.orderlist.OrderListOutput.AISummaryRequested(
                prompt: "整理成採購清單",
                providerId: "anthropic",
                chosenModel: nil
            ),
            SharedPresentation.orderlist.OrderListOutput.FiltersChanged.shared,
            SharedPresentation.orderlist.OrderListOutput.OrdersExcludedByDatePeriod(
                orderIds: ["O1", "O2"]
            ),
            SharedPresentation.orderlist.OrderListOutput.OrderRemoved(orderId: "O3"),
        ]

        // When
        let mapped = outputs.map { OrderListViewOutput($0) }

        // Then
        #expect(
            mapped == [
                .navigate(.orderMerge(primaryID: "O1")),
                .aiSummaryRequested(
                    prompt: "整理成採購清單",
                    providerID: "anthropic",
                    chosenModel: "claude-haiku-5-5"
                ),
                .aiSummaryRequested(
                    prompt: "整理成採購清單",
                    providerID: "anthropic",
                    chosenModel: nil
                ),
                .filtersChanged,
                .ordersExcludedByDatePeriod(orderIDs: ["O1", "O2"]),
                .orderRemoved(orderID: "O3"),
            ]
        )
    }
}
