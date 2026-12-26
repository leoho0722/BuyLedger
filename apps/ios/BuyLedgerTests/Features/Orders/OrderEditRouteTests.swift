//
//  OrderEditRouteTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// 訂單表單導覽與關閉動畫的單元測試，涵蓋選擇器、照片檢視器、新增選項後的去向與關閉前的畫面
struct OrderEditRouteTests {

    /// 驗證共用模組開啟的選擇器優先，沒有選擇器時才顯示只有畫面知道的目的地
    @Test("選擇器優先於只有畫面知道的目的地")
    func visibleRoute_選擇器與照片檢視器_選擇器優先() {
        // Given
        let form = OrderEditViewState.makeSample()
        let picker = OrderEditViewState.makeSample(presentedPicker: .currency)
        let photoViewer = OrderEditRoute.photoViewer(index: 1)

        // When
        let routes = [
            form.visibleRoute(localRoute: nil),
            form.visibleRoute(localRoute: photoViewer),
            picker.visibleRoute(localRoute: nil),
            picker.visibleRoute(localRoute: photoViewer),
        ]

        // Then
        #expect(routes == [nil, photoViewer, .picker(.currency), .picker(.currency)])
    }

    /// 驗證不能編輯時不留下任何推入的畫面，衝突與訊息才看得到
    @Test("不能編輯時不留下推入的畫面")
    func visibleRoute_不能編輯_沒有目的地() {
        // Given
        let phases: [OrderEditViewState.Phase] = [.saving, .conflict(fields: []), .deleted, .closed]

        // When
        let routes = phases.map {
            OrderEditViewState.makeSample(phase: $0, presentedPicker: .category)
                .visibleRoute(localRoute: .photoViewer(index: 0))
        }

        // Then
        #expect(routes == [nil, nil, nil, nil])
    }

    /// 驗證新增付款方式後回到付款方式清單，其他主檔新增後直接回到表單
    @Test("新增付款方式後留在清單，其他主檔回到表單")
    func routeAfterSubmission_每一種主檔_只有付款方式留在清單() {
        // Given
        let drafts = OrderEditOptionKind.allCases.map {
            OrderEditOptionDraft(kind: $0, name: "新選項")
        }

        // When
        let routes = drafts.map(\.routeAfterSubmission)

        // Then
        #expect(routes == [nil, nil, .picker(.paymentMethod), nil])
    }

    /// 驗證關閉動畫期間維持關閉前的階段，還沒關閉時一律是目前的階段
    @Test("關閉動畫期間維持關閉前的畫面")
    func displayedPhase_由衝突關閉_維持衝突畫面() {
        // Given
        let closed = OrderEditViewState.makeSample(phase: .closed)
        let editing = OrderEditViewState.makeSample()

        // When
        let phases = [
            closed.displayedPhase(beforeClosing: .conflict(fields: [])),
            closed.displayedPhase(beforeClosing: nil),
            editing.displayedPhase(beforeClosing: .loading),
        ]

        // Then
        #expect(phases == [.conflict(fields: []), .closed, .editing])
    }
}
