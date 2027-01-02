//
//  OrderFormSeedTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Testing

@testable import BuyLedger

/// `OrderFormSeed` 的單元測試，涵蓋正在編輯的訂單編號與以內容比較
struct OrderFormSeedTests {

    /// 驗證只有編輯既有訂單時才有訂單編號，刪除那筆訂單時才會關閉它的表單
    ///
    /// - Parameter scenario: 開啟表單的方式與預期的訂單編號
    @Test("只有編輯既有訂單時才有訂單編號", arguments: Scenario.allCases)
    func editedOrderID_開啟方式_只有編輯時才有編號(scenario: Scenario) {
        // Given
        let seed = scenario.seed

        // When
        let editedOrderID = seed.editedOrderID

        // Then
        #expect(editedOrderID == scenario.expectedOrderID)
    }

    /// 驗證分別建立的兩個值，種類與內容都相同才相等
    ///
    /// - Parameter scenario: 開啟表單的方式
    @Test("種類與內容相同才相等", arguments: Scenario.allCases)
    func equality_分別建立的兩個值_依內容比較(scenario: Scenario) {
        // Given
        let seed = scenario.seed
        let others = Scenario.allCases.filter { $0 != scenario }

        // When
        let isSame = seed == scenario.seed
        let isEqualToOther = others.contains { $0.seed == seed }

        // Then
        #expect(isSame)
        #expect(!isEqualToOther)
    }
}

// MARK: - Nested Types

extension OrderFormSeedTests {

    /// 一種開啟表單的方式
    enum Scenario: String, CaseIterable, CustomTestStringConvertible {

        /// 新增訂單
        case new = "新增訂單"

        /// 從開團新增訂單
        case newInCampaign = "從開團新增訂單"

        /// 編輯一筆訂單
        case existing = "編輯一筆訂單"

        /// 編輯另一筆訂單
        case anotherExisting = "編輯另一筆訂單"

        /// 確認合併
        case merge = "確認合併"
    }
}

// MARK: - Computed Properties

extension OrderFormSeedTests.Scenario {

    /// 顯示在測試結果裡的情境名稱
    var testDescription: String {
        rawValue
    }

    /// 這種方式建立的值，每次都重新建立
    var seed: OrderFormSeed {
        switch self {
        case .new:
            OrderFormSeed(OrderEditSeed.New(campaignName: nil))

        case .newInCampaign:
            OrderFormSeed(OrderEditSeed.New(campaignName: "四月韓國團"))

        case .existing:
            OrderFormSeed(OrderEditSeed.Existing(orderId: "A1"))

        case .anotherExisting:
            OrderFormSeed(OrderEditSeed.Existing(orderId: "A2"))

        case .merge:
            OrderFormSeed(
                OrderEditSeed.Merge(primaryId: "A1", secondaryId: "A2", keptPhotoHashes: ["h1"])
            )
        }
    }

    /// 預期的正在編輯的訂單編號
    var expectedOrderID: String? {
        switch self {
        case .existing:
            "A1"

        case .anotherExisting:
            "A2"

        case .merge, .new, .newInCampaign:
            nil
        }
    }
}

private extension OrderFormSeedTests.Scenario {

    /// 共用模組開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}
