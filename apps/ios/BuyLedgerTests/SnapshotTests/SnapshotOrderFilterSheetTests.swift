//
//  SnapshotOrderFilterSheetTests.swift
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

/// `OrderFilterSheet` 的快照測試
@MainActor
struct SnapshotOrderFilterSheetTests {

    /// 驗證篩選畫面顯示已選取的本月、美妝與信用卡條件，以及取消與套用按鈕
    @Test
    func orderFilterSheet_已選日期類別付款方式_符合基準圖() {
        // Given
        let sheet = OrderFilterPreviewFixtures().makeSheet(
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
        let sheet = OrderFilterPreviewFixtures().makeSheet(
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
    @Test("篩選面板的深色外觀與最大字級", arguments: SnapshotAppearance.darkAndLargestText)
    func orderFilterSheet_不同外觀與字級_文字都看得到(variant: SnapshotAppearance) throws {
        // Given
        let sheet = OrderFilterPreviewFixtures().makeSheet(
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
        assertSnapshot(of: image, as: .image, named: variant.name)
    }
}

// MARK: - Private Method

private extension SnapshotOrderFilterSheetTests {

    /// 以固定內容建立窄版的篩選面板
    ///
    /// - Parameter sheet: 面板的暫存內容
    /// - Returns: 固定語系、行事曆、時區與尺寸分類的面板
    func makeFilterSheet(_ sheet: OrderFilterSheetContent) -> some View {
        let environment = TestEnvironment()
        let viewState = OrderFilterPreviewFixtures().makeViewState(filterSheet: sheet)
        return OrderFilterSheet(
            host: OrderListStoreFactory.Handle(fixed: viewState).host,
            presentedSheet: sheet,
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, environment.fixedCalendar())
            .environment(\.timeZone, environment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
    }
}
