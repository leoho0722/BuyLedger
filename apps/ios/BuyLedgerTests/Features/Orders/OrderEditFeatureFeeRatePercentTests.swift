//
//  OrderEditFeatureFeeRatePercentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/7.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditFeature` 的費率百分比換算測試，直接驗證 `State` 的百分比屬性，綁定測試以 `TestStore` 送出畫面實際送出的 binding action
struct OrderEditFeatureFeeRatePercentTests {

    // MARK: - Properties

    /// 規格範例的輸入百分比、儲存費率與再次顯示的百分比
    private static let examples: [ConversionExample] = [
        ConversionExample(
            entered: Decimal(string: "4.56"),
            stored: Decimal(string: "0.0456"),
            displayed: Decimal(string: "4.56")
        ),
        ConversionExample(
            entered: Decimal(string: "1.5"),
            stored: Decimal(string: "0.015"),
            displayed: Decimal(string: "1.5")
        ),
        ConversionExample(
            entered: Decimal(string: "2.8"),
            stored: Decimal(string: "0.028"),
            displayed: Decimal(string: "2.8")
        ),
        ConversionExample(
            entered: Decimal(string: "4.567"),
            stored: Decimal(string: "0.0457"),
            displayed: Decimal(string: "4.57")
        ),
        ConversionExample(
            entered: Decimal(string: "4.565"),
            stored: Decimal(string: "0.0457"),
            displayed: Decimal(string: "4.57")
        ),
    ]

    /// 驗證規格範例的百分比先四捨五入到小數點後兩位，再除以一百寫回刷卡費率
    ///
    /// - Parameter example: 規格範例與獨立的期望字面值
    /// - Throws: 範例字面值無法建立 `Decimal` 時丟出測試失敗
    @Test(arguments: Self.examples)
    func cardFeeRatePercentage_範例百分比_捨入兩位小數後寫回費率(example: ConversionExample) throws {
        // Given
        let entered = try #require(example.entered)
        let expectedRate = try #require(example.stored)
        var state = OrderEditFeature.State(id: UUID(0), currentDate: TestDependencies.fixedNow)

        // When
        state.cardFeeRatePercentage = entered

        // Then
        #expect(state.draft.cardFeeRate == expectedRate)
    }

    /// 驗證規格範例的儲存費率換算為百分比後，符合捨入到小數點後兩位的字面值
    ///
    /// - Parameter example: 規格範例與獨立的期望字面值
    /// - Throws: 範例字面值無法建立 `Decimal` 時丟出測試失敗
    @Test(arguments: Self.examples)
    func cardFeeRatePercentage_範例費率_換算回捨入後的百分比(example: ConversionExample) throws {
        // Given
        let storedRate = try #require(example.stored)
        let expectedPercentage = try #require(example.displayed)
        var state = OrderEditFeature.State(id: UUID(0), currentDate: TestDependencies.fixedNow)
        state.draft.cardFeeRate = storedRate

        // When
        let percentage = state.cardFeeRatePercentage

        // Then
        #expect(percentage == expectedPercentage)
    }

    /// 驗證負數百分比的中點 (如 -4.565) 向遠離零的方向捨入成 -0.0457，範圍夾限仍由存檔流程處理
    ///
    /// - Throws: 百分比字面值無法建立 `Decimal` 時丟出測試失敗
    @Test
    func cardFeeRatePercentage_負百分比中點_捨入方向遠離零() throws {
        // Given
        let entered = try #require(Decimal(string: "-4.565"))
        var state = OrderEditFeature.State(id: UUID(0), currentDate: TestDependencies.fixedNow)

        // When
        state.cardFeeRatePercentage = entered

        // Then
        #expect(state.draft.cardFeeRate == Decimal(string: "-0.0457"))
    }

    /// 驗證三種費率欄輸入規格範例時，畫面送出的 binding action 寫入捨入後的費率，讀回的百分比符合規格，且草稿標為已修改
    ///
    /// - Parameters:
    ///   - example: 規格範例與獨立的期望字面值
    ///   - field: 要驗證的費率欄位
    /// - Throws: 範例字面值無法建立 `Decimal` 時丟出測試失敗
    @Test(arguments: Self.examples, FeeRateField.allCases)
    @MainActor
    func binding_輸入範例百分比_送出捨入後的費率並顯示捨入值(
        example: ConversionExample,
        field: FeeRateField
    ) async throws {
        // Given
        let entered = try #require(example.entered)
        let expectedRate = try #require(example.stored)
        let expectedPercentage = try #require(example.displayed)
        let initial = OrderEditFeature.State(id: UUID(0), currentDate: TestDependencies.fixedNow)
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.binding(.set(field.percentageKeyPath, entered))) {
            $0.draft[keyPath: field.draftKeyPath] = expectedRate
        }

        // Then
        #expect(store.state[keyPath: field.percentageKeyPath] == expectedPercentage)
        #expect(store.state.isDirty)
    }

    /// 驗證三種費率欄讀出顯示的百分比再原樣寫回時，費率與草稿內容不變，且不標為已修改
    ///
    /// - Parameter field: 要驗證的費率欄位
    /// - Note: 同值寫回不改動草稿，`TestStore` 不帶閉包即斷言狀態不變；寫入次數無法在 `State` 上觀察，改由值不變涵蓋
    @Test(arguments: FeeRateField.allCases)
    @MainActor
    func binding_讀取後寫回目前顯示值_草稿不變且未修改(field: FeeRateField) async {
        // Given
        let order = LedgerOrder.fixture(
            id: "A",
            date: TestDependencies.fixedNow,
            cardFeeRate: Decimal.literal("0.0456"),
            platformFeeRate: Decimal.literal("0.0456"),
            paymentFeeRate: Decimal.literal("0.0456")
        )
        let initial = OrderEditFeature.State(
            original: order,
            id: UUID(0),
            currentDate: TestDependencies.fixedNow
        )
        let displayed = initial[keyPath: field.percentageKeyPath]
        let store = TestStore(initialState: initial) {
            OrderEditFeature()
        }

        // When
        await store.send(.binding(.set(field.percentageKeyPath, displayed)))

        // Then
        #expect(displayed == Decimal.literal("4.56"))
        #expect(store.state.isDirty == false)
    }
}

// MARK: - Nested Types

extension OrderEditFeatureFeeRatePercentTests {

    /// 單列規格範例，預期值由十進位字面值建立
    struct ConversionExample: Sendable {

        /// 使用者輸入的百分比
        let entered: Decimal?

        /// 規格要求儲存的比例值
        let stored: Decimal?

        /// 規格要求再次顯示的百分比
        let displayed: Decimal?
    }

    /// 三個費率欄位在 `State` 的百分比屬性與草稿的費率欄位
    enum FeeRateField: CaseIterable, Sendable {

        /// 刷卡手續費
        case cardFee

        /// 平台手續費
        case platformFee

        /// 金流手續費
        case paymentFee

        /// 畫面綁定的百分比屬性 key path
        var percentageKeyPath: WritableKeyPath<OrderEditFeature.State, Decimal> & Sendable {
            switch self {
            case .cardFee:
                \.cardFeeRatePercentage

            case .platformFee:
                \.platformFeeRatePercentage

            case .paymentFee:
                \.paymentFeeRatePercentage
            }
        }

        /// 草稿中儲存比例值的費率欄位 key path
        var draftKeyPath: WritableKeyPath<OrderDraft, Decimal> {
            switch self {
            case .cardFee:
                \.cardFeeRate

            case .platformFee:
                \.platformFeeRate

            case .paymentFee:
                \.paymentFeeRate
            }
        }
    }
}
