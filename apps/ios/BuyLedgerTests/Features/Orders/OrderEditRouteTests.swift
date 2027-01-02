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

/// 訂單表單導覽與關閉動畫的單元測試，涵蓋選擇器、照片檢視器、新增選項頁與關閉前的畫面
struct OrderEditRouteTests {

    /// 驗證共用模組開啟的選擇器優先，沒有選擇器時才顯示只有畫面知道的目的地
    @Test("選擇器優先於只有畫面知道的目的地")
    func visiblePath_選擇器與照片檢視器_選擇器優先() {
        // Given
        let form = OrderEditViewState.makeSample()
        let picker = OrderEditViewState.makeSample(presentedPicker: .currency)
        let photoViewer = OrderEditRoute.photoViewer(index: 1)

        // When
        let paths = [
            form.visiblePath(localRoute: nil),
            form.visiblePath(localRoute: photoViewer),
            picker.visiblePath(localRoute: nil),
            picker.visiblePath(localRoute: photoViewer),
        ]

        // Then
        #expect(paths == [[], [photoViewer], [.picker(.currency)], [.picker(.currency)]])
    }

    /// 驗證新增選項時新增選項頁疊在選擇器上面
    @Test("新增選項頁疊在選擇器上面")
    func visiblePath_新增選項中_選擇器上面是新增選項頁() {
        // Given
        let viewState = OrderEditViewState.makeSample(
            presentedPicker: .category,
            addOption: OrderEditAddOption(kind: .category, hasFailed: false)
        )

        // When
        let path = viewState.visiblePath(localRoute: nil)

        // Then
        #expect(path == [.picker(.category), .addOption(.category)])
    }

    /// 驗證不能編輯時不留下任何推入的畫面，衝突與訊息才看得到
    @Test("不能編輯時不留下推入的畫面")
    func visiblePath_不能編輯_沒有目的地() {
        // Given
        let phases: [OrderEditViewState.Phase] = [.saving, .conflict(fields: []), .deleted, .closed]

        // When
        let paths = phases.map {
            OrderEditViewState.makeSample(phase: $0, presentedPicker: .category)
                .visiblePath(localRoute: .photoViewer(index: 0))
        }

        // Then
        #expect(paths == [[], [], [], []])
    }

    /// 驗證寫回的路徑少了哪一層就離開哪一層，仍有新增選項頁時不送任何意圖
    @Test("離開幾層就送出幾個意圖")
    func leaveIntents_返回到不同的畫面_依離開的層數() {
        // Given
        let viewState = OrderEditViewState.makeSample(
            presentedPicker: .category,
            addOption: OrderEditAddOption(kind: .category, hasFailed: false)
        )
        let paths: [[OrderEditRoute]] = [
            [.picker(.category), .addOption(.category)],
            [.picker(.category)],
            [],
        ]

        // When
        let intents = paths.map { viewState.leaveIntents(to: $0) }
        let pickerOnly = OrderEditViewState.makeSample(presentedPicker: .category)
            .leaveIntents(to: [])
        let formOnly = OrderEditViewState.makeSample().leaveIntents(to: [])

        // Then
        #expect(intents.map(\.count) == [0, 1, 2])
        #expect(intents[1].first is Intent.AddOptionLeft)
        #expect(intents[2].first is Intent.AddOptionLeft)
        #expect(intents[2].last is Intent.PickerDismissed)
        #expect(pickerOnly.count == 1)
        #expect(pickerOnly.first is Intent.PickerDismissed)
        #expect(formOnly.isEmpty)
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

// MARK: - Nested Types

private extension OrderEditRouteTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent
}
