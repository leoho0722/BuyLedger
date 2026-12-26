//
//  OrdersAlertPlanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `OrdersAlertPlan` 與 `OrdersConfirmation` 的單元測試，涵蓋同時有多項時的先後與確認框的文字
struct OrdersAlertPlanTests {

    /// 驗證所有內容同時存在時，拿掉前一項才輪到下一項
    @Test("多項同時存在時依固定的先後，一次只呈現一項")
    func init_多項同時存在_依先後只呈現一項() throws {
        // Given
        let deletion = OrderListDeleteConfirmation(orderID: "A1", customerName: "林書宇")
        let confirmingDetail = OrderDetailViewState.makeSample(
            content: .loaded(.sample),
            isConfirmingDeletion: true,
            notice: .statusUpdateFailed
        )
        let detailMessage = try #require(confirmingDetail.deletionMessage)
        let noticingDetail = OrderDetailViewState.makeSample(notice: .statusUpdateFailed)

        // When
        let plans = [
            makePlan(
                list: .makeSample(
                    deleteConfirmation: deletion,
                    notice: .deleteFailed,
                    isAISummaryDisabledAlertPresented: true
                ),
                detail: confirmingDetail
            ),
            makePlan(
                list: .makeSample(
                    notice: .deleteFailed,
                    isAISummaryDisabledAlertPresented: true
                ),
                detail: confirmingDetail
            ),
            makePlan(
                list: .makeSample(
                    notice: .deleteFailed,
                    isAISummaryDisabledAlertPresented: true
                ),
                detail: noticingDetail
            ),
            makePlan(list: .makeSample(notice: .deleteFailed), detail: noticingDetail),
            makePlan(list: .makeSample(notice: .deleteFailed), detail: nil),
            makePlan(
                list: .makeSample(notice: .deleteFailed),
                detail: nil,
                closedDetailNotice: nil
            ),
        ]

        // Then
        #expect(
            plans == [
                OrdersAlertPlan(confirmation: .listDeletion(deletion)),
                OrdersAlertPlan(confirmation: .detailDeletion(message: detailMessage)),
                OrdersAlertPlan(confirmation: .aiSummaryDisabled),
                OrdersAlertPlan(detailNotice: .statusUpdateFailed),
                OrdersAlertPlan(closedDetailNotice: .removedElsewhere),
                OrdersAlertPlan(listNotice: .deleteFailed),
            ]
        )
    }

    /// 驗證 sheet 還在畫面上時全部等待
    @Test("sheet 還在畫面上時不呈現任何內容")
    func init_sheet還在畫面上_全部等待() {
        // When
        let plan = OrdersAlertPlan(
            isOccupiedBySheet: true,
            list: .makeSample(notice: .deleteFailed),
            detail: .makeSample(notice: .statusUpdateFailed),
            closedDetailNotice: .removedElsewhere
        )

        // Then
        #expect(plan == .empty)
    }

    /// 驗證兩種刪除使用同一個標題，並寫出客戶姓名
    @Test("從清單與詳情刪除時的標題與說明相同")
    func message_從清單與詳情刪除_標題與說明相同() throws {
        // Given
        let locale = Locale(identifier: "zh-Hant")
        let detail = OrderDetailViewState.makeSample(
            content: .loaded(.sample),
            isConfirmingDeletion: true
        )
        let fromList = OrdersConfirmation.listDeletion(
            OrderListDeleteConfirmation(
                orderID: "A1",
                customerName: OrderDetailContent.sample.customerName
            )
        )
        let fromDetail = OrdersConfirmation.detailDeletion(
            message: try #require(detail.deletionMessage)
        )

        // When
        let texts = [fromList, fromDetail].map { confirmation in
            var title = confirmation.title
            var message = confirmation.message
            title.locale = locale
            message.locale = locale
            return [String(localized: title), String(localized: message)]
        }

        // Then
        #expect(texts[0] == texts[1])
        #expect(texts[0][1].contains(OrderDetailContent.sample.customerName))
    }
}

// MARK: - Private Method

private extension OrdersAlertPlanTests {

    /// 沒有 sheet 時決定要呈現的內容
    ///
    /// - Parameters:
    ///   - list: 清單的畫面值
    ///   - detail: 詳情的畫面值；沒有開啟詳情時為 `nil`
    ///   - closedDetailNotice: 已經關閉的詳情要告知使用者的事
    /// - Returns: 要呈現的內容
    func makePlan(
        list: OrderListViewState,
        detail: OrderDetailViewState?,
        closedDetailNotice: OrderDetailNotice? = .removedElsewhere
    ) -> OrdersAlertPlan {
        OrdersAlertPlan(
            isOccupiedBySheet: false,
            list: list,
            detail: detail,
            closedDetailNotice: closedDetailNotice
        )
    }
}
