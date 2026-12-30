//
//  SnapshotTelemetryConsentTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `TelemetryConsentView` 的快照測試，涵蓋兩種語言、深色外觀與最大字級
@MainActor
struct SnapshotTelemetryConsentTests {

    /// 驗證同意頁的說明與兩個選擇都看得到，兩個按鈕的大小與樣式相同，畫面符合基準圖
    ///
    /// - Parameters:
    ///   - language: 顯示的語言
    ///   - style: 淺色或深色外觀
    @Test("同意頁的兩種語言與外觀", arguments: AppLanguage.allCases, [ColorScheme.light, .dark])
    func telemetryConsentView_兩種語言與外觀_說明與選擇都看得到(
        language: AppLanguage,
        style: ColorScheme
    ) {
        // Given

        // When
        let view = makeView(language: language)
            .environment(\.colorScheme, style)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: style == .dark ? .dark : .light)
            ),
            named: "\(language.rawValue)-\(style == .dark ? "dark" : "light")"
        )
    }

    /// 驗證支援範圍內最大的字級 (AX3) 時文字完整換行，兩個選擇都在說明的後面，畫面符合基準圖
    ///
    /// - Note: 高度加到露出全部內容
    ///
    /// - Parameter language: 顯示的語言
    @Test("同意頁的最大字級", arguments: AppLanguage.allCases)
    func telemetryConsentView_最大字級_文字完整換行(language: AppLanguage) {
        // Given

        // When
        let view = makeView(language: language)
            .dynamicTypeSize(.accessibility3)
            .frame(width: 393, height: 2_100)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            named: language.rawValue
        )
    }
}

// MARK: - Private Method

private extension SnapshotTelemetryConsentTests {

    /// 建立送出選擇沒有作用的同意頁
    ///
    /// - Parameter language: 顯示的語言
    /// - Returns: 使用指定語言的同意頁
    func makeView(language: AppLanguage) -> some View {
        TelemetryConsentView(send: { _ in })
            .environment(\.locale, language.locale)
    }
}
