//
//  SyntheticOrderListMappingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation
import Testing

@testable import BuyLedger

/// `SyntheticOrderListMapping` 的測試，狀態來自真的合成訂單清單 Store
@MainActor
struct SyntheticOrderListMappingTests {

    /// 驗證每一列與金額欄的字串都換算成數值，其他內容照抄
    ///
    /// - Throws: 建立或關閉共用物件失敗，或清單沒有列時丟出錯誤
    @Test("金額換算成數值", .timeLimit(.minutes(1)))
    func makeViewState_正規化的金額_換算成數值() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let faults = EventLog()
            let mapping = SyntheticOrderListMapping(
                reader: SharedFieldReader(screenName: "測試清單", record: { faults.append($0) })
            )

            // When
            let viewState = mapping.makeViewState(from: facade.currentState())

            // Then
            let row = try #require(viewState.sections.first?.rows.first)
            #expect(viewState.rowCount == 240)
            #expect(viewState.amount == Decimal.literal("300"))
            #expect(row.id == "SYN-000000")
            #expect(row.status == .quoting)
            #expect(row.total == Decimal.literal("1000.25"))
            #expect(row.profit == Decimal.literal("-300.5"))
            #expect(faults.events.isEmpty)
        }
    }

    /// 驗證列的金額格式錯誤時顯示空值，重複對映也只記一筆只有欄位名稱的 fault
    ///
    /// - Throws: 建立或關閉共用物件失敗，或清單沒有列時丟出錯誤
    // spectra-scenario: shared-presentation-store / A malformed amount in a row
    @Test("列的金額格式錯誤時顯示空值", .timeLimit(.minutes(1)))
    func makeViewState_列的金額格式錯誤_顯示空值並記一筆fault() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let faults = EventLog()
            let mapping = SyntheticOrderListMapping(
                reader: SharedFieldReader(screenName: "測試清單", record: { faults.append($0) })
            )
            facade.send(
                intent: SyntheticOrderListIntent.RowTotalReplaced(id: "SYN-000000", total: "1,5")
            )
            try await SyntheticOrderListTestSupport.waitForRows(of: facade, generation: 2)

            // When
            _ = mapping.makeViewState(from: facade.currentState())
            let viewState = mapping.makeViewState(from: facade.currentState())

            // Then
            let row = try #require(viewState.sections.first?.rows.first)
            #expect(row.total == nil)
            #expect(row.totalText(locale: Locale(identifier: "zh_Hant_TW")) == "—")
            #expect(row.profit == Decimal.literal("-300.5"))
            #expect(faults.events == ["測試清單的欄位讀不懂：total"])
        }
    }

    /// 驗證篩掉的列再出現時，內容和第一次對映的相同
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("搜尋後清空時還原全部的列", .timeLimit(.minutes(1)))
    func makeViewState_搜尋後清空_列的內容不變() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let mapping = SyntheticOrderListMapping(reader: .failingOnUnreadable)
            let initial = mapping.makeViewState(from: facade.currentState())

            // When
            facade.send(intent: SyntheticOrderListIntent.SearchTextChanged(text: "customer 1"))
            let filtered = mapping.makeViewState(from: facade.currentState())
            facade.send(intent: SyntheticOrderListIntent.SearchTextChanged(text: ""))
            let restored = mapping.makeViewState(from: facade.currentState())

            // Then
            #expect(filtered.rowCount == 62)
            #expect(restored.rowCount == 240)
            #expect(restored.sections == initial.sections)
        }
    }

    /// 驗證資料改變後不沿用之前對映的列
    ///
    /// - Throws: 建立或關閉共用物件失敗，或清單沒有列時丟出錯誤
    @Test("資料改變後重新對映", .timeLimit(.minutes(1)))
    func makeViewState_資料改變_使用新的列() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let mapping = SyntheticOrderListMapping(reader: .failingOnUnreadable)
            _ = mapping.makeViewState(from: facade.currentState())
            facade.send(
                intent: SyntheticOrderListIntent.RowTotalReplaced(id: "SYN-000000", total: "2.5")
            )
            try await SyntheticOrderListTestSupport.waitForRows(of: facade, generation: 2)

            // When
            let viewState = mapping.makeViewState(from: facade.currentState())

            // Then
            let row = try #require(viewState.sections.first?.rows.first)
            #expect(row.id == "SYN-000000")
            #expect(row.total == Decimal.literal("2.5"))
        }
    }
}
