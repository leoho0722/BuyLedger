//
//  SnapshotPaymentMethodManagementTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import ComposableArchitecture
import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `PaymentMethodManagementView` 的快照測試，涵蓋付款方式管理畫面
///
/// - Note: `testName` 沿用既有基準圖的檔名，基準圖由 `SnapshotLookupsTests` 的目錄搬到本測試的目錄
@MainActor
struct SnapshotPaymentMethodManagementTests {

    /// 驗證付款方式主檔已載入信用卡、無卡分期、銀行匯款與貨到付款，管理頁依各自旗標顯示分類與說明，畫面符合基準圖
    @Test
    func lookupManagementView_付款方式已載入_顯示分類旗標與說明() async {
        await LookupCatalog.withIsolatedStorage {
            TestDependencies.withFixedNow {
                // Given
                var state = PaymentMethodManagementFeature.State()
                state.$catalog.withLock {
                    $0.paymentMethods = [
                        PaymentMethodInfo(
                            name: "信用卡",
                            isCardless: false,
                            isBankTransfer: false,
                            isCashOnDelivery: false
                        ),
                        PaymentMethodInfo(
                            name: "無卡分期",
                            isCardless: true,
                            isBankTransfer: false,
                            isCashOnDelivery: false
                        ),
                        PaymentMethodInfo(
                            name: "銀行匯款",
                            isCardless: false,
                            isBankTransfer: true,
                            isCashOnDelivery: false
                        ),
                        PaymentMethodInfo(
                            name: "貨到付款",
                            isCardless: false,
                            isBankTransfer: false,
                            isCashOnDelivery: true
                        ),
                    ]
                }
                state.hasLoaded = true

                // When
                let view = NavigationStack {
                    PaymentMethodManagementView(
                        store: Store(initialState: state) {
                            EmptyReducer()
                        }
                    )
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
        }
    }
}
