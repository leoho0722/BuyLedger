//
//  SnapshotCustomersTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `CustomersView` 的快照測試，涵蓋有資料與無資料兩種狀態
@MainActor
struct SnapshotCustomersTests {

    // spectra-scenario: shared-presentation-store / Previewing a screen
    /// 驗證客戶頁有客戶時，前三名以名次徽章與排行卡強調，畫面符合基準圖
    ///
    /// - Note: 包在 `NavigationStack` 內，與預覽相同
    /// - Note: 以固定的值建立畫面，不建立共用 Store
    /// - Note: 名單較長，高度加到 1800 露出完整列表
    /// - Note: 版面不依尺寸分類分流
    @Test
    func customersView_一般客戶資料_顯示名次徽章與排行卡() {
        // Given
        let viewState = CustomersViewState(content: .loaded(makeSampleCustomers()))

        // When
        let view = NavigationStack {
            CustomersView(viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1_800)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證客戶頁沒有任何客戶時顯示空狀態，不顯示名次徽章與排行卡，畫面符合基準圖
    ///
    /// - Note: 包在 `NavigationStack` 內，與預覽相同
    /// - Note: 以固定的值建立畫面，不建立共用 Store
    /// - Note: 尺寸與 iPhone 直向相同，維持 393 × 852
    @Test
    func customersView_無客戶資料_顯示空狀態() {
        // Given
        let viewState = CustomersViewState(content: .loaded([]))

        // When
        let view = NavigationStack {
            CustomersView(viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }
}

// MARK: - Private Method

private extension SnapshotCustomersTests {

    /// 範例訂單彙總出的客戶列，依累計消費由高到低
    ///
    /// - Returns: 六位客戶的彙總列
    func makeSampleCustomers() -> [CustomerSummary] {
        [
            CustomerSummary(
                name: "林書宇",
                initials: "SY",
                tier: .vip,
                orderCount: 2,
                totalSpent: 17_480,
                lastOrderDate: Date(timeIntervalSince1970: 1_777_161_600)
            ),
            CustomerSummary(
                name: "Ariel 陳",
                initials: "AC",
                tier: .regular,
                orderCount: 1,
                totalSpent: 9_890,
                lastOrderDate: Date(timeIntervalSince1970: 1_776_816_000)
            ),
            CustomerSummary(
                name: "Mika 周",
                initials: "MZ",
                tier: .regular,
                orderCount: 2,
                totalSpent: 9_340,
                lastOrderDate: Date(timeIntervalSince1970: 1_776_988_800)
            ),
            CustomerSummary(
                name: "Vivi 王",
                initials: "VW",
                tier: .regular,
                orderCount: 1,
                totalSpent: 8_650,
                lastOrderDate: Date(timeIntervalSince1970: 1_776_643_200)
            ),
            CustomerSummary(
                name: "Iris 楊",
                initials: "IY",
                tier: .new,
                orderCount: 1,
                totalSpent: 8_420,
                lastOrderDate: Date(timeIntervalSince1970: 1_776_470_400)
            ),
            CustomerSummary(
                name: "Joyce 黃",
                initials: "JH",
                tier: .vip,
                orderCount: 0,
                totalSpent: 0,
                lastOrderDate: Date(timeIntervalSince1970: 1_776_729_600)
            ),
        ]
    }
}
