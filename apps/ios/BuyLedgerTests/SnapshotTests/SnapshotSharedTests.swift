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

/// `BLBarChart`、`BLPhotoViewer` 與 `PaymentMethodEditorSheet` 的快照測試，涵蓋共用元件
@MainActor
struct SnapshotSharedTests {

    /// 驗證長條圖放入 30 天資料並開啟捲動時，預設停在最新的一端，每根長條都標出日期，畫面符合基準圖
    @Test
    func blBarChart_近三十天資料_捲動停在最新日期() {
        // Given
        let environment = TestEnvironment()
        let calendar = environment.fixedCalendar()
        let base = environment.fixedNow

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
    @Test("照片檢視器說明讀不到的照片", arguments: [ColorScheme.light, .dark])
    func blPhotoViewer_照片讀不到_顯示說明(variant: ColorScheme) {
        // Given
        let photos = [Data(), Data()]

        // When
        let view = NavigationStack {
            BLPhotoViewer(photos: photos, initialIndex: 1)
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant == .dark ? .dark : .light)
            ),
            named: variant == .dark ? "dark" : "light"
        )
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
            message: "orders.lookup.message.enterNewPaymentMethod",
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
}
