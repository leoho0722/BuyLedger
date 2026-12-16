//
//  SnapshotOrdersBaselineTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/7.
//

import ComposableArchitecture
import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// Orders 正式 split 宿主與 `OrderFilterSheet` 的快照測試
@MainActor
@Suite(.dependencies(TestEnvironment.fixDateEnvironment))
struct SnapshotOrdersBaselineTests {

    /// 驗證 iPhone 推入含成本明細的訂單後，保留詳情導覽列與操作工具列
    @Test
    func ordersCompactView_推入含成本明細訂單_符合基準圖() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let cardFeeRate = Decimal(sign: .plus, exponent: -3, significand: 15)
            let platformFeeRate = Decimal(sign: .plus, exponent: -2, significand: 3)
            let paymentFeeRate = Decimal(sign: .plus, exponent: -3, significand: 5)
            let order = LedgerOrder(
                id: "BL-ORDERS-BASELINE-001",
                customer: LedgerCustomer(name: "林書宇", initials: "SY", tier: .vip),
                status: .shipping,
                currency: .jpy,
                date: TestEnvironment.fixedNow,
                items: [
                    LedgerOrderItem(
                        id: UUID(0),
                        name: "示範商品",
                        quantity: 1,
                        unitPrice: 30_000
                    ),
                ],
                itemCost: 6_000,
                domesticShipping: 80,
                internationalShipping: 320,
                foreignDomesticShipping: 120,
                cardFeeRate: cardFeeRate,
                platformFeeRate: platformFeeRate,
                paymentFeeRate: paymentFeeRate,
                chargedAmount: 10_000,
                cardlessDeductionAmount: 0,
                cardlessSupplementAmount: 0,
                orderSource: "蝦皮",
                categories: ["美妝"],
                paymentMethod: "信用卡",
                notes: "",
                reconciliationStatus: "",
                campaignNames: [],
                paymentReceiptStatus: .pending,
                isCashOnDelivery: false,
                photos: [],
                mergedSourceIDs: [],
                feeEntries: [
                    OrderFeeEntry(
                        name: "刷卡手續費",
                        calculation: .rate,
                        rateBase: .foreignCardPayment,
                        rounding: .unrounded,
                        value: cardFeeRate,
                        origin: .other
                    ),
                    OrderFeeEntry(
                        name: "平台手續費",
                        calculation: .rate,
                        rateBase: .chargedAmount,
                        rounding: .roundUp,
                        value: platformFeeRate,
                        origin: .orderSource
                    ),
                    OrderFeeEntry(
                        name: "金流手續費",
                        calculation: .rate,
                        rateBase: .chargedAmount,
                        rounding: .unrounded,
                        value: paymentFeeRate,
                        origin: .paymentMethod
                    ),
                ]
            )
            var state = OrdersFeature.State(orders: [order])
            state.refreshDateContext(
                now: TestEnvironment.fixedNow,
                calendar: TestEnvironment.fixedCalendar()
            )
            state.load.$hasLoaded.withLock {
                $0 = true
            }
            state.detail.showDetail(orderID: order.id)

            // When
            let view = OrdersView(
                store: Store(initialState: state) {
                    OrdersFeature()
                },
                language: .traditionalChinese
            )
                .environment(\.locale, AppLanguage.traditionalChinese.locale)
                .environment(\.calendar, TestEnvironment.fixedCalendar())
                .environment(\.timeZone, TestEnvironment.fixedCalendar().timeZone)
                .environment(\.horizontalSizeClass, .compact)
                .environment(\.verticalSizeClass, .regular)
                .frame(width: 393, height: 852)

            // Then
            assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
        }
    }

    /// 驗證篩選畫面顯示已選取的本月、美妝與信用卡條件，以及取消與套用按鈕
    @Test
    func orderFilterSheet_已選日期類別付款方式_符合基準圖() async {
        await LookupCatalog.withIsolatedStorage {
            // Given
            let filterState = OrderFilterPreviewFixtures.makeState(
                selection: OrderFilterSelection(
                    datePeriod: .thisMonth,
                    categories: ["美妝"],
                    paymentMethod: "信用卡"
                )
            )

            // When
            let view = OrderFilterSheet(
                store: Store(initialState: filterState) {
                    OrderFilterFeature()
                }
            )
                .environment(\.locale, AppLanguage.traditionalChinese.locale)
                .environment(\.calendar, TestEnvironment.fixedCalendar())
                .environment(\.timeZone, TestEnvironment.fixedCalendar().timeZone)
                .environment(\.horizontalSizeClass, .compact)
                .environment(\.verticalSizeClass, .regular)
                .frame(width: 393, height: 852)

            // Then
            assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
        }
    }

    /// 驗證兩組同時展開時，長類別名稱完整換行且保留多選標記
    ///
    /// - Note: 離屏渲染的導覽列下方比實機多一段空白，加高到長名稱列完整入鏡
    @Test
    func orderFilterSheet_已收單展開含長名稱_符合基準圖() {
        // Given
        let state = OrderFilterPreviewFixtures.makeState(
            selection: OrderFilterSelection(
                datePeriod: .thisMonth,
                categories: ["美妝", "書籍"],
                paymentMethod: "信用卡"
            )
        )

        // When
        let view = OrderFilterSheet(
            store: Store(initialState: state) {
                OrderFilterFeature()
            }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, TestEnvironment.fixedCalendar())
            .environment(\.timeZone, TestEnvironment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 1000)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }
}
