//
//  SnapshotAISummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `AISummaryView` 的快照測試，涵蓋完成、失敗、深色外觀與最大字級
@MainActor
struct SnapshotAISummaryTests {

    // spectra-scenario: shared-presentation-store / Previewing a screen
    /// 驗證 AI 總結完成後顯示 Markdown 格式的摘要內容，底部附 AI 免責膠囊，畫面符合基準圖
    ///
    /// - Note: 基準只涵蓋 `.finished` 與 `.failed`
    /// - Note: `.streaming` 顯示進度轉圈，不是靜態畫面，因此不列入基準
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    @Test
    func aiSummaryView_總結完成_顯示摘要內容() {
        // Given
        let viewState = AISummaryViewState(
            summaryText: "# 商品摘要\n\n已取得的部分內容",
            phase: .finished(isTruncated: false)
        )

        // When
        let view = AISummaryView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證 AI 總結失敗時顯示失敗說明與重試鈕，不顯示摘要內容，畫面符合基準圖
    ///
    /// - Note: 重試鈕為 `.borderedProminent`，於 key window 渲染
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    @Test
    func aiSummaryView_總結失敗_顯示重試鈕() {
        // Given
        let viewState = AISummaryViewState(
            summaryText: "",
            phase: .failed(message: "ai.summary.message.summaryFailedTry", canRetry: true)
        )

        // When
        let view = AISummaryView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證後端不再提供 AI 總結時只顯示說明，沒有重試鈕，畫面符合基準圖
    ///
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    @Test
    func aiSummaryView_不再提供_沒有重試鈕() {
        // Given
        let viewState = AISummaryViewState(
            summaryText: "",
            phase: .failed(message: "ai.summary.message.summariesUnavailable", canRetry: false)
        )

        // When
        let view = AISummaryView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證自己的金鑰被拒絕時說明原因與更換的位置，也能重試，淺色與深色外觀都看得到，畫面符合基準圖
    ///
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    ///
    /// - Parameter isDark: 是否為深色外觀
    @Test("自己的金鑰被拒絕時的 AI 總結", arguments: [false, true])
    func aiSummaryView_自己的金鑰被拒絕_說明更換的位置(isDark: Bool) {
        // Given
        let viewState = AISummaryViewState(
            summaryText: "",
            phase: .failed(message: "ai.summary.message.ownKeyRejected", canRetry: true)
        )

        // When
        let view = AISummaryView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, isDark ? .dark : .light)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)
            ),
            named: isDark ? "dark" : "light"
        )
    }

    /// 驗證深色外觀與最大字級時，揭露、摘要、截斷說明與 AI 提醒都看得到，畫面符合基準圖
    ///
    /// - Note: 以逾時截斷的摘要涵蓋完成後的全部內容
    /// - Note: 最大字級整頁改為捲動，高度加到 2400 露出全部內容
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("AI 總結的深色外觀與最大字級", arguments: SnapshotAppearance.darkAndLargestText)
    func aiSummaryView_不同外觀與字級_文字都看得到(variant: SnapshotAppearance) {
        // Given
        let viewState = AISummaryViewState(
            summaryText: "# 商品摘要\n\n- **藍牙耳機** x3\n- **保溫瓶** x2",
            phase: .finished(isTruncated: true)
        )

        // When
        let view = AISummaryView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 1_800))

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.name
        )
    }
}
