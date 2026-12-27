//
//  SnapshotSharedTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `BLBarChart`、`BLPhotoViewer`、`PersistenceFailureView`、`PaymentMethodEditorSheet` 與
/// `AISummaryView` 的快照測試，涵蓋共用元件
@MainActor
struct SnapshotSharedTests {

    /// 驗證長條圖放入 30 天資料並開啟捲動時，預設停在最新的一端，每根長條都標出日期，畫面符合基準圖
    @Test
    func blBarChart_近三十天資料_捲動停在最新日期() {
        // Given
        let calendar = TestEnvironment.fixedCalendar()
        let base = TestEnvironment.fixedNow

        let bars: [BLBarChartValue] = (0..<30).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: base) else {
                return nil
            }
            let amount = (offset * 53) % 180 + 20
            return BLBarChartValue(
                label: day.formatted(
                    .verbatim(
                        "\(month: .twoDigits)/\(day: .twoDigits)",
                        timeZone: calendar.timeZone,
                        calendar: calendar
                    )
                ),
                value: Double(amount),
                valueDescription: "NT$\(amount)"
            )
        }

        // When
        let view = BLBarChart(height: 200, data: bars, isScrollEnabled: true)
            .frame(width: 393)
            .padding()

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: order-photo-attachments / Viewing a missing photo
    /// 驗證開啟讀不到的第二張照片時，標題是 2/2，畫面顯示圖示與檔案不在或毀損的說明，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀
    @Test("照片檢視器說明讀不到的照片", arguments: PhotoViewerAppearanceVariant.allCases)
    func blPhotoViewer_照片讀不到_顯示說明(variant: PhotoViewerAppearanceVariant) {
        // Given
        let photos = [Data(), Data()]

        // When
        let view = NavigationStack {
            BLPhotoViewer(photos: photos, initialIndex: 1)
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }

    /// 驗證資料無法開啟時，阻斷畫面顯示說明文字與「改用空白資料庫繼續」按鈕，畫面符合基準圖
    ///
    /// - Note: 復原按鈕的 prominent 玻璃樣式在離屏渲染會整張變黑，改於 key window 渲染
    @Test
    func persistenceFailureView_持久化錯誤_符合基準圖() {
        // Given

        // When
        let view = PersistenceFailureView(
            viewState: PersistenceFailureViewState(),
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    // spectra-scenario: lookup-management / The editor has no cash-on-delivery flag
    /// 驗證新增付款方式的表單以空白名稱開啟，名稱為空時新增鈕停用，且沒有貨到付款開關，畫面符合基準圖
    ///
    /// - Note: 表單以獨立 sheet 呈現並自帶 `NavigationStack`
    /// - Note: 新增鈕為 `.borderedProminent`，於 key window 渲染
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    @Test
    func paymentMethodEditorSheet_新增付款方式_顯示空白表單() {
        // Given

        // When
        let view = PaymentMethodEditorSheet(
            title: "orders.edit.label.addPaymentMethod",
            message: "orders.lookup.message.enterNewPayment",
            namePlaceholder: "orders.detail.label.paymentMethodName",
            submitTitle: "orders.list.button.add",
            isEmbedded: false
        ) { _, _, _ in
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    // spectra-scenario: lookup-management / The editor has no cash-on-delivery flag
    /// 驗證編輯既有付款方式時帶入名稱與兩個旗標，兩個開關皆為開啟且儲存鈕可用，沒有貨到付款開關，畫面符合基準圖
    ///
    /// - Note: 名稱非空，儲存鈕為可用狀態
    /// - Note: 表單以獨立 sheet 呈現，於 key window 渲染
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    @Test
    func paymentMethodEditorSheet_編輯既有付款方式_顯示兩個旗標() {
        // Given

        // When
        let view = PaymentMethodEditorSheet(
            title: "orders.lookup.label.editPaymentMethod",
            message: "orders.lookup.message.editNameTags",
            namePlaceholder: "orders.detail.label.paymentMethodName",
            submitTitle: "orders.edit.button.save",
            initialName: "信用卡",
            isInitialCardless: true,
            isInitialBankTransfer: true,
            isEmbedded: false
        ) { _, _, _ in
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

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
    @Test("AI 總結的深色外觀與最大字級", arguments: AISummaryAppearanceVariant.allCases)
    func aiSummaryView_不同外觀與字級_文字都看得到(variant: AISummaryAppearanceVariant) {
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
            .frame(width: 393, height: variant.height)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }
}

// MARK: - Nested Types

extension SnapshotSharedTests {

    /// 照片檢視器要驗證的外觀
    enum PhotoViewerAppearanceVariant: String, CaseIterable, Sendable {

        /// 淺色外觀
        case light

        /// 深色外觀
        case dark

        /// 顏色的外觀
        var colorScheme: ColorScheme {
            self == .dark ? .dark : .light
        }

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            self == .dark ? .dark : .light
        }
    }

    /// AI 總結要驗證的外觀與字級
    enum AISummaryAppearanceVariant: String, CaseIterable, Sendable {

        /// 深色外觀，字級不變
        case dark

        /// 支援範圍內最大的字級 (AX3)，淺色外觀
        case largestText

        /// 顏色的外觀
        var colorScheme: ColorScheme {
            self == .dark ? .dark : .light
        }

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            self == .dark ? .dark : .light
        }

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize {
            self == .largestText ? .accessibility3 : .large
        }

        /// 看得到全部內容的高度
        var height: CGFloat {
            self == .largestText ? 1_800 : 852
        }
    }
}
