//
//  SnapshotPaymentMethodManagementTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `PaymentMethodManagementView` 的快照測試，涵蓋付款方式管理畫面
///
/// - Note: 淺色一般字級的案例指定 `testName` 沿用既有基準圖的檔名，基準圖由 `SnapshotLookupsTests` 的目錄搬到本測試的目錄
@MainActor
struct SnapshotPaymentMethodManagementTests {

    /// 驗證付款方式主檔已載入信用卡、無卡分期、銀行匯款與貨到付款，管理頁依各自旗標顯示分類與說明，畫面符合基準圖
    @Test
    func lookupManagementView_付款方式已載入_顯示分類旗標與說明() {
        // Given
        let viewState = PaymentMethodManagementViewState.makeSample(
            paymentMethods: [
                PaymentMethodInfo(name: "信用卡", isCardless: false, isBankTransfer: false),
                PaymentMethodInfo(name: "無卡分期", isCardless: true, isBankTransfer: false),
                PaymentMethodInfo(name: "銀行匯款", isCardless: false, isBankTransfer: true),
                PaymentMethodInfo(name: "貨到付款", isCardless: false, isBankTransfer: false),
            ]
        )

        // When
        let view = NavigationStack {
            PaymentMethodManagementView(viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            testName: "lookupManagementPaymentMethodBaseline()"
        )
    }

    /// 驗證深色外觀與最大字級時，付款方式的名稱、分類標記與說明都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的分類標記排到名稱下方，高度加高露出完整列表與頁尾說明
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("深色外觀與最大字級", arguments: SnapshotLookupsTests.AppearanceVariant.allCases)
    func lookupManagementView_不同外觀與字級_分類標記看得到(
        variant: SnapshotLookupsTests.AppearanceVariant
    ) {
        // Given
        let viewState = PaymentMethodManagementViewState.makeSample(
            paymentMethods: [
                PaymentMethodInfo(name: "信用卡", isCardless: false, isBankTransfer: false),
                PaymentMethodInfo(name: "無卡分期", isCardless: true, isBankTransfer: false),
                PaymentMethodInfo(name: "銀行匯款", isCardless: false, isBankTransfer: true),
                PaymentMethodInfo(name: "綜合付款方式", isCardless: true, isBankTransfer: true),
            ]
        )

        // When
        let view = NavigationStack {
            PaymentMethodManagementView(viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 2_400))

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
