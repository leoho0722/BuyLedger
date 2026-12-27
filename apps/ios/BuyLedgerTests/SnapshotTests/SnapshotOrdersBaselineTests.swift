//
//  SnapshotOrdersBaselineTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/7.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// Orders 正式 split 宿主與 `OrderFilterSheet` 的快照測試
@MainActor
struct SnapshotOrdersBaselineTests {

    /// 驗證 iPhone 推入含成本明細的訂單後，保留詳情導覽列與操作工具列
    @Test
    func ordersCompactView_推入含成本明細訂單_符合基準圖() {
        // Given
        let orderID = "BL-ORDERS-BASELINE-001"
        let coordinator = makeCoordinator(
            orderID: orderID,
            detail: makeDetailContent(orderID: orderID)
        )
        coordinator.open()
        coordinator.showDetail(of: orderID)

        // When
        let view = OrdersView(language: .traditionalChinese)
            .environment(coordinator)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, TestEnvironment.fixedCalendar())
            .environment(\.timeZone, TestEnvironment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證篩選畫面顯示已選取的本月、美妝與信用卡條件，以及取消與套用按鈕
    @Test
    func orderFilterSheet_已選日期類別付款方式_符合基準圖() {
        // Given
        let sheet = OrderFilterPreviewFixtures.makeSheet(
            datePeriod: .thisMonth,
            categories: ["美妝"],
            paymentMethod: "信用卡"
        )

        // When
        let view = makeFilterSheet(sheet)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證兩組同時展開時，長類別名稱完整換行且保留多選標記
    ///
    /// - Note: 離屏渲染的導覽列下方比實機多一段空白，加高到長名稱列完整入鏡
    @Test
    func orderFilterSheet_已收單展開含長名稱_符合基準圖() {
        // Given
        let sheet = OrderFilterPreviewFixtures.makeSheet(
            datePeriod: .thisMonth,
            categories: ["美妝", "書籍"],
            paymentMethod: "信用卡"
        )

        // When
        let view = makeFilterSheet(sheet)
            .frame(width: 393, height: 1000)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證深色外觀與最大字級時，日期、付款方式、已選條件與類別都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的列改為上下排列，高度加到 3000 露出全部內容
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到主視窗時丟出，測試以失敗結束
    @Test("篩選面板的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderFilterSheet_不同外觀與字級_文字都看得到(variant: AppearanceVariant) throws {
        // Given
        let sheet = OrderFilterPreviewFixtures.makeSheet(
            datePeriod: .thisMonth,
            categories: ["美妝", "書籍"],
            paymentMethod: "信用卡"
        )

        // When
        let view = makeFilterSheet(sheet)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 1_000, largest: 3_000))
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }
}

// MARK: - Nested Types

extension SnapshotOrdersBaselineTests {

    /// 篩選面板要驗證的外觀與字級
    enum AppearanceVariant: String, CaseIterable, Sendable {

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

        /// 取得看得到整個畫面內容的高度
        ///
        /// - Parameters:
        ///   - regular: 一般字級的高度
        ///   - largest: 最大字級的高度
        /// - Returns: 這個字級使用的高度
        func height(regular: CGFloat, largest: CGFloat) -> CGFloat {
            self == .largestText ? largest : regular
        }
    }
}

// MARK: - Private Method

private extension SnapshotOrdersBaselineTests {

    /// 建立清單只有一筆訂單、開啟詳情時顯示固定內容的 Coordinator
    ///
    /// - Parameters:
    ///   - orderID: 清單列出的訂單編號
    ///   - detail: 詳情顯示的內容
    /// - Returns: 還沒開始讀取清單的 Coordinator
    func makeCoordinator(
        orderID: LedgerOrder.ID,
        detail: OrderDetailContent
    ) -> OrdersCoordinator {
        let order = LedgerOrder.fixture(id: orderID, date: TestEnvironment.fixedNow)
        let listViewState = OrderListViewState.makeSample(orders: [order])
        let detailViewState = OrderDetailViewState.makeSample(content: .loaded(detail))
        var factories = OrdersStoreFactories.previewValue
        factories.orderList = OrderListStoreFactory(make: {
            OrderListStoreFactory.Handle(fixed: listViewState)
        })
        factories.orderDetail = OrderDetailStoreFactory(make: { _ in
            OrderDetailStoreFactory.Handle(fixed: detailViewState)
        })
        return OrdersCoordinator(
            factories: factories,
            photoService: .previewValue,
            photoLoader: .fixed(photosByHash: [:]),
            navigate: { _ in }
        )
    }

    /// 建立含三種運費與三筆費用的詳情：收款 10,000，總成本 6,961.8，獲利 3,038.2
    ///
    /// - Parameter orderID: 訂單編號
    /// - Returns: 詳情顯示的內容
    func makeDetailContent(orderID: LedgerOrder.ID) -> OrderDetailContent {
        OrderDetailContent(
            id: orderID,
            displayID: "BL-ORDERS-BASEL",
            customerName: "林書宇",
            status: .shipping,
            date: TestEnvironment.fixedNow,
            currencyCode: "JPY",
            orderSource: "蝦皮",
            categories: ["美妝"],
            campaignNames: [],
            financials: OrderDetailFinancials(
                revenue: 10_000,
                totalCost: .literal("6961.8"),
                fees: .literal("441.8"),
                profit: .literal("3038.2"),
                isProfitNegative: false,
                margin: .literal("0.30382")
            ),
            cardless: nil,
            costBreakdown: OrderDetailCostBreakdown(
                totalCost: .literal("6961.8"),
                components: [
                    OrderDetailCostComponent(id: "itemCost", kind: .itemCost, amount: 6_000),
                    OrderDetailCostComponent(
                        id: "domesticShipping",
                        kind: .domesticShipping,
                        amount: 80
                    ),
                    OrderDetailCostComponent(
                        id: "internationalShipping",
                        kind: .internationalShipping,
                        amount: 320
                    ),
                    OrderDetailCostComponent(
                        id: "foreignDomesticShipping",
                        kind: .foreignDomesticShipping,
                        amount: 120
                    ),
                    makeFeeComponent(name: "平台手續費", index: 0, amount: 300),
                    makeFeeComponent(name: "刷卡手續費", index: 1, amount: .literal("91.8")),
                    makeFeeComponent(name: "金流手續費", index: 2, amount: 50),
                ]
            ),
            items: [
                OrderDetailItem(id: "item-1", name: "示範商品", quantity: 1, subtotal: 30_000),
            ],
            notes: nil,
            statusOptions: OrderStatus.allCases.filter { $0 != .merged },
            canMerge: true
        )
    }

    /// 建立一個費用項目
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - index: 在列出的費用中的位置
    ///   - amount: 金額
    /// - Returns: 費用的成本項目
    func makeFeeComponent(
        name: String,
        index: Int,
        amount: Decimal
    ) -> OrderDetailCostComponent {
        OrderDetailCostComponent(
            id: "fee-\(name)",
            kind: .fee(name: name, index: index),
            amount: amount
        )
    }

    /// 以固定內容建立窄版的篩選面板
    ///
    /// - Parameter sheet: 面板的暫存內容
    /// - Returns: 固定語系、行事曆、時區與尺寸分類的面板
    func makeFilterSheet(_ sheet: OrderFilterSheetContent) -> some View {
        let viewState = OrderFilterPreviewFixtures.makeViewState(filterSheet: sheet)
        return OrderFilterSheet(
            host: OrderListStoreFactory.Handle(fixed: viewState).host,
            presentedSheet: sheet,
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, TestEnvironment.fixedCalendar())
            .environment(\.timeZone, TestEnvironment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
    }
}
