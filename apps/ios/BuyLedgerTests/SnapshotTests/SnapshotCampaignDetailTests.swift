//
//  SnapshotCampaignDetailTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/2.
//

import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `CampaignDetailView` 與 `CampaignEditNotesSection` 的快照測試，涵蓋詳情畫面與編輯備註區段
@MainActor
struct SnapshotCampaignDetailTests {

    // MARK: - Properties

    /// 詳情與編輯表單共用的備註
    private let notes = "美妝與服飾為主，集運倉收滿即出。"

    /// 驗證一般開團詳情顯示結單日與訂購提醒時間，並列出已全數收款與仍有未收款的客戶分貨，畫面符合基準圖
    @Test
    func campaignDetailView_一般開團含提醒_符合基準圖() {
        // Given
        let viewState = makeDetailViewState(isShowingUnpaidOnly: false)

        // When
        let view = NavigationStack {
            CampaignDetailView(
                host: CampaignDetailStoreFactory.Handle(fixed: viewState).host,
                send: { _ in }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1_800)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證開啟只看未收款後，分貨區只留下仍有未收款的客戶，已全數收款的客戶不顯示，畫面符合基準圖
    @Test
    func campaignDetailView_只看未收款_符合基準圖() {
        // Given
        let viewState = makeDetailViewState(isShowingUnpaidOnly: true)

        // When
        let view = NavigationStack {
            CampaignDetailView(
                host: CampaignDetailStoreFactory.Handle(fixed: viewState).host,
                send: { _ in }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1_800)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    // spectra-scenario: campaign-management / Orders fail after they were read
    /// 驗證讀到過訂單之後讀取失敗時，結算之前有說明與重試鍵，結算與分貨照常顯示，畫面符合基準圖
    @Test
    func campaignDetailView_讀到過之後訂單讀取失敗_保留結算並可重試() {
        // Given
        let viewState = CampaignDetailViewState.makeSample(
            content: .loaded(.makeSampleOrderReadFailed(figures: .sample))
        )

        // When
        let view = NavigationStack {
            CampaignDetailView(
                host: CampaignDetailStoreFactory.Handle(fixed: viewState).host,
                send: { _ in }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 1_400)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證從來沒有讀到訂單時仍顯示開團資訊，結算與分貨改為說明與重試鍵，畫面符合基準圖
    @Test
    func campaignDetailView_讀不到訂單_顯示開團資訊並可重試() {
        // Given
        let viewState = CampaignDetailViewState.makeSample(
            content: .loaded(.makeSampleOrderReadFailed(figures: nil))
        )

        // When
        let view = NavigationStack {
            CampaignDetailView(
                host: CampaignDetailStoreFactory.Handle(fixed: viewState).host,
                send: { _ in }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證深色外觀與最大字級時，資訊、結算與客戶分貨的文字和金額都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的列改為上下排列，高度加到 4800 露出完整詳情；金額換成原本大小放不下一行的數字
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到主視窗時丟出，測試以失敗結束
    @Test("開團詳情的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func campaignDetailView_不同外觀與字級_文字與金額看得到(variant: AppearanceVariant) throws {
        // Given
        let viewState = makeDetailViewState(
            isShowingUnpaidOnly: false,
            amountScale: variant == .largestText ? 100_000_000 : 1
        )

        // When
        let view = NavigationStack {
            CampaignDetailView(
                host: CampaignDetailStoreFactory.Handle(fixed: viewState).host,
                send: { _ in }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 1_800, largest: 4_800))
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }

    /// 驗證編輯既有開團時，備註區段帶入開團備註，畫面符合基準圖
    ///
    /// - Note: 資訊區段含系統日期選擇器，不做像素比對，改由 `CampaignEditDateRowUITests` 守住日期列
    /// - Note: 於 key window 渲染，與訂單編輯區段一致
    @Test
    func campaignEditNotesSection_編輯既有開團_符合基準圖() {
        // Given
        let campaignNotes = notes

        // When
        let view = SnapshotSectionView {
            CampaignEditNotesSection(notes: .constant(campaignNotes), focusedField: $0)
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 200)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }
}

// MARK: - Nested Types

extension SnapshotCampaignDetailTests {

    /// 開團詳情要驗證的外觀與字級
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

private extension SnapshotCampaignDetailTests {

    /// 建立已載入的詳情內容：有結單日與提醒時間的開團，附三位客戶的五筆訂單
    ///
    /// - Parameters:
    ///   - isShowingUnpaidOnly: 是否只顯示尚未全部收款的客戶
    ///   - amountScale: 金額放大的倍數
    /// - Returns: 小美兩筆都已收款，阿凱一筆已收一筆未收，小安一筆未收的詳情內容
    func makeDetailViewState(
        isShowingUnpaidOnly: Bool,
        amountScale: Decimal = 1
    ) -> CampaignDetailViewState {
        let distribution = [
            CampaignDistributionItem(
                customerName: "小安",
                totalQuantity: 2,
                totalAmount: 3_200 * amountScale,
                isFullyReceived: false,
                orders: [makeOrder(index: 5, amount: 3_200 * amountScale, isReceived: false)]
            ),
            CampaignDistributionItem(
                customerName: "小美",
                totalQuantity: 4,
                totalAmount: 3_000 * amountScale,
                isFullyReceived: true,
                orders: [
                    makeOrder(index: 1, amount: 1_200 * amountScale, isReceived: true),
                    makeOrder(index: 2, amount: 1_800 * amountScale, isReceived: true),
                ]
            ),
            CampaignDistributionItem(
                customerName: "阿凱",
                totalQuantity: 4,
                totalAmount: 3_400 * amountScale,
                isFullyReceived: false,
                orders: [
                    makeOrder(index: 3, amount: 2_400 * amountScale, isReceived: true),
                    makeOrder(index: 4, amount: 1_000 * amountScale, isReceived: false),
                ]
            ),
        ]
        let content = CampaignDetailContent(
            name: "四月韓國團",
            status: .ongoing,
            isSettled: false,
            openDate: SnapshotTestData.campaignDate(daysAgo: 20),
            closeDate: SnapshotTestData.campaignDate(daysAgo: -5),
            settledDate: nil,
            notes: notes,
            // 提醒時間早於結單日，位於固定現在時間後 2 天又 9 小時
            reminderTimestamp: TestEnvironment.fixedNow.addingTimeInterval((2 * 24 + 9) * 3_600),
            isOrderReadFailed: false,
            figures: CampaignDetailFigures(
                settlement: CampaignSettlement(
                    receivables: 9_600 * amountScale,
                    receivedAmount: 5_400 * amountScale,
                    outstandingAmount: 4_200 * amountScale,
                    receivedRatio: 0.5625,
                    totalCost: 5_760 * amountScale,
                    profit: 3_840 * amountScale,
                    margin: Decimal.literal("0.4"),
                    arrivedCount: 3,
                    activeCount: 5,
                    deliveryRatio: 0.6
                ),
                distribution: distribution.filter { !isShowingUnpaidOnly || !$0.isFullyReceived }
            )
        )
        return .makeSample(
            campaignID: "campaign-detail",
            content: .loaded(content),
            isShowingUnpaidOnly: isShowingUnpaidOnly
        )
    }

    /// 建立分貨區的一筆訂單，商品固定為兩件示範商品
    ///
    /// - Parameters:
    ///   - index: 訂單的順序，用於識別值
    ///   - amount: 收款金額
    ///   - isReceived: 是否已收款
    /// - Returns: 分貨區的訂單
    func makeOrder(index: Int, amount: Decimal, isReceived: Bool) -> CampaignOrderItem {
        CampaignOrderItem(
            id: "campaign-detail-order-\(index)",
            displayID: "campaign-detail-order-\(index)",
            itemSummary: "示範商品 x2",
            chargedAmount: amount,
            receiptStatus: isReceived ? .received : .pending
        )
    }
}
