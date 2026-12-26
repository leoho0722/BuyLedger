//
//  SnapshotOrderDetailTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `OrderDetailView` 的快照測試，涵蓋成本明細區段的內容、深色外觀與最大字級
@MainActor
struct SnapshotOrderDetailTests {

    /// 驗證訂單詳情的成本明細把刷卡、平台、金流三種手續費分別列出，畫面符合基準圖
    @Test
    func orderDetailView_成本明細內容_符合基準圖() {
        // Given
        let viewState = OrderDetailViewState.makeSample(content: .loaded(Self.threeFeesContent))

        // When
        let view = OrderDetailView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證 393 點寬最大輔助字級下，詳情標頭與卡片都留在內容區內
    ///
    /// - Note: 使用訂單 BL-2604-017 重現日圓標頭
    /// - Note: 以 1800 點高度納入下方卡片
    @Test
    func orderDetailView_393點寬最大輔助字級_標頭與卡片留在畫面內() {
        // Given
        let viewState = OrderDetailViewState.makeSample(content: .loaded(Self.yenContent))

        // When
        let view = OrderDetailView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 1800)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證深色外觀與最大字級時，摘要、無卡金額、成本、商品與備註都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的列改為上下排列，高度加到 5000 露出全部區段；金額換成原本大小放不下一行的數字
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("訂單詳情的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderDetailView_不同外觀與字級_各區段都看得到(variant: AppearanceVariant) {
        // Given
        let content = Self.makeCardlessContent(
            amountScale: variant == .largestText ? 1_000_000 : 1
        )
        let viewState = OrderDetailViewState.makeSample(content: .loaded(content))

        // When
        let view = OrderDetailView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 1_800, largest: 5_000))

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)),
            named: variant.rawValue
        )
    }

    /// 驗證成本卡圓餅圖與中心文字在卡片內，畫面符合基準圖
    ///
    /// - Note: 使用訂單 BL-2604-017 的完整成本明細
    /// - Note: 快照高度為 1800 點，納入圖下方的中心文字與完整圖例
    @Test
    func orderDetailCostView_393點寬最大輔助字級_成本卡圓餅圖與中心文字在卡片內() {
        // Given
        let breakdown = Self.yenBreakdown

        // When
        let view = OrderDetailCostView(breakdown: breakdown)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 393, height: 1800, alignment: .top)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證頁面內容寬 361 點 (393 點扣左右各 16 點邊距) 的最大輔助字級下，成本圖例與商品明細的金額保持單行不斷字
    ///
    /// - Note: 使用訂單 BL-2604-017，圖例與商品明細依頁面相同的順序與間距排列
    /// - Note: 快照高度為 1800 點，納入成本圖例與商品明細
    @Test
    func orderDetailSections_頁面內容寬361最大輔助字級_成本圖例與商品金額不斷字() {
        // Given
        let breakdown = Self.yenBreakdown
        let items = [Self.makeJacketItem(subtotal: 18_700)]

        // When
        let view = Self.makeSections(breakdown: breakdown, items: items, currencyCode: "JPY")

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證頁面內容寬 361 點的最大輔助字級下，大額外幣的成本圖例與商品小計完整顯示，金額不被卡片裁切
    ///
    /// - Note: 以訂單 BL-2604-017 為底，改為韓元並把商品成本與小計設為 12,345,678
    /// - Note: 快照高度為 1800 點，納入大額金額的完整列
    @Test
    func orderDetailSections_頁面內容寬361最大輔助字級_大額金額完整不裁切() {
        // Given
        let breakdown = Self.makeJacketBreakdown(
            totalCost: .literal("12531243.17"),
            itemCost: 12_345_678,
            cardFee: .literal("185185.17")
        )
        let items = [Self.makeJacketItem(subtotal: 12_345_678)]

        // When
        let view = Self.makeSections(breakdown: breakdown, items: items, currencyCode: "KRW")

        // Then
        assertSnapshot(of: view, as: .image)
    }
}

// MARK: - Nested Types

extension SnapshotOrderDetailTests {

    /// 訂單詳情要驗證的外觀與字級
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

// MARK: - Computed Properties

private extension SnapshotOrderDetailTests {

    /// 商品成本 6,000、刷卡 90、平台 300 與金流 50 的已交付訂單，收款 10,000
    static var threeFeesContent: OrderDetailContent {
        OrderDetailContent(
            id: "BL-FEE-SNAP-001",
            displayID: "BL-FEE-SNAP-001",
            customerName: "手續費拆解",
            status: .delivered,
            date: Date(timeIntervalSince1970: 1_777_145_600),
            currencyCode: "JPY",
            orderSource: "示範",
            categories: ["美妝"],
            campaignNames: [],
            financials: OrderDetailFinancials(
                revenue: 10_000,
                totalCost: 6_440,
                fees: 440,
                profit: 3_560,
                isProfitNegative: false,
                margin: .literal("0.356")
            ),
            cardless: nil,
            costBreakdown: OrderDetailCostBreakdown(
                totalCost: 6_440,
                components: [
                    OrderDetailCostComponent(id: "itemCost", kind: .itemCost, amount: 6_000),
                    Self.makeFeeComponent(name: "平台手續費", index: 0, amount: 300),
                    Self.makeFeeComponent(name: "刷卡手續費", index: 1, amount: 90),
                    Self.makeFeeComponent(name: "金流手續費", index: 2, amount: 50),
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

    /// 訂單 BL-2604-017：日圓、已下單，商品成本是 18,700 日圓乘以匯率 0.2105
    static var yenContent: OrderDetailContent {
        OrderDetailContent(
            id: "BL-2604-017",
            displayID: "BL-2604-017",
            customerName: "Mika 周",
            status: .purchased,
            date: Date(timeIntervalSince1970: 1_776_988_800),
            currencyCode: "JPY",
            orderSource: "官方網站",
            categories: ["服飾"],
            campaignNames: [],
            financials: OrderDetailFinancials(
                revenue: 4_980,
                totalCost: .literal("4375.39525"),
                fees: .literal("59.04525"),
                profit: .literal("604.60475"),
                isProfitNegative: false,
                margin: .literal("0.1214065763")
            ),
            cardless: nil,
            costBreakdown: yenBreakdown,
            items: [makeJacketItem(subtotal: 18_700)],
            notes: nil,
            statusOptions: OrderStatus.allCases.filter { $0 != .merged },
            canMerge: true
        )
    }

    /// 訂單 BL-2604-017 的成本拆解
    static var yenBreakdown: OrderDetailCostBreakdown {
        makeJacketBreakdown(
            totalCost: .literal("4375.39525"),
            itemCost: .literal("3936.35"),
            cardFee: .literal("59.04525")
        )
    }
}

// MARK: - Private Method

private extension SnapshotOrderDetailTests {

    /// 建立有無卡折抵與補款、兩件商品與備註的部分到貨訂單
    ///
    /// - Parameter amountScale: 金額放大的倍數
    /// - Returns: 訂單詳情的內容
    static func makeCardlessContent(amountScale: Decimal = 1) -> OrderDetailContent {
        OrderDetailContent(
            id: "BL-CARDLESS-SNAP-001",
            displayID: "BL-CARDLESS-SNAP-001",
            customerName: "林書宇",
            status: .partiallyArrived,
            date: Date(timeIntervalSince1970: 1_777_145_600),
            currencyCode: "JPY",
            orderSource: "官方網站",
            categories: ["美妝", "服飾"],
            campaignNames: ["5 月東京連線團"],
            financials: OrderDetailFinancials(
                revenue: 10_000 * amountScale,
                totalCost: 6_440 * amountScale,
                fees: 440 * amountScale,
                profit: 3_560 * amountScale,
                isProfitNegative: false,
                margin: .literal("0.356")
            ),
            cardless: OrderDetailCardless(
                deductionAmount: 500 * amountScale,
                supplementAmount: 120 * amountScale
            ),
            costBreakdown: makeJacketBreakdown(
                totalCost: .literal("4375.39525") * amountScale,
                itemCost: .literal("3936.35") * amountScale,
                cardFee: .literal("59.04525") * amountScale
            ),
            items: [
                makeJacketItem(subtotal: 18_700 * amountScale),
                OrderDetailItem(
                    id: "item-2",
                    name: "示範商品",
                    quantity: 3,
                    subtotal: 30_000 * amountScale
                ),
            ],
            notes: "客戶希望分兩次出貨，第二批到貨後再通知",
            statusOptions: OrderStatus.allCases.filter { $0 != .merged },
            canMerge: true
        )
    }

    /// 依頁面相同的順序與間距排列成本拆解與商品明細
    ///
    /// - Parameters:
    ///   - breakdown: 成本拆解
    ///   - items: 商品明細
    ///   - currencyCode: 商品小計的幣別代碼
    /// - Returns: 寬 361 點、最大輔助字級的兩個區段
    static func makeSections(
        breakdown: OrderDetailCostBreakdown,
        items: [OrderDetailItem],
        currencyCode: String
    ) -> some View {
        VStack(alignment: .leading, spacing: BLSpacing.large) {
            OrderDetailCostView(breakdown: breakdown)
                .frame(maxWidth: .infinity, alignment: .leading)

            OrderDetailItemsView(items: items, currencyCode: currencyCode)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 361, height: 1800, alignment: .top)
        .environment(\.locale, AppLanguage.traditionalChinese.locale)
        .environment(\.dynamicTypeSize, .accessibility5)
    }

    /// 建立商品成本、國際運費 380 與刷卡手續費的成本拆解
    ///
    /// - Parameters:
    ///   - totalCost: 總成本
    ///   - itemCost: 商品成本
    ///   - cardFee: 刷卡手續費
    /// - Returns: 成本拆解
    static func makeJacketBreakdown(
        totalCost: Decimal,
        itemCost: Decimal,
        cardFee: Decimal
    ) -> OrderDetailCostBreakdown {
        OrderDetailCostBreakdown(
            totalCost: totalCost,
            components: [
                OrderDetailCostComponent(id: "itemCost", kind: .itemCost, amount: itemCost),
                OrderDetailCostComponent(
                    id: "internationalShipping",
                    kind: .internationalShipping,
                    amount: 380
                ),
                makeFeeComponent(name: "刷卡手續費", index: 0, amount: cardFee),
            ]
        )
    }

    /// 建立一個費用項目
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - index: 在列出的費用中的位置
    ///   - amount: 金額
    /// - Returns: 費用的成本項目
    static func makeFeeComponent(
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

    /// 建立一件針織外套的商品明細
    ///
    /// - Parameter subtotal: 小計
    /// - Returns: 商品明細
    static func makeJacketItem(subtotal: Decimal) -> OrderDetailItem {
        OrderDetailItem(
            id: "item-1",
            name: "Snidel 春季針織外套 (M)",
            quantity: 1,
            subtotal: subtotal
        )
    }
}
