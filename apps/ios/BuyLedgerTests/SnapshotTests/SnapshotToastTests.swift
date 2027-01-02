//
//  SnapshotToastTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import LeoKit
import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// 短暫成功提示的快照測試，涵蓋深色外觀與最大字級
@MainActor
struct SnapshotToastTests {

    /// 驗證提示在底部，文字在支援範圍內最大的字級 (AX3) 也完整換行，畫面符合基準圖
    ///
    /// - Parameter appearance: 外觀與字級
    @Test("成功提示的外觀與最大字級", arguments: [SnapshotAppearance.light, .dark, .largestText])
    func blToast_外觀與最大字級_文字完整(appearance: SnapshotAppearance) {
        // Given
        let toast = CampaignReminderFeedback(sequence: 1, change: .updated).toast

        // When
        let view = LKColor.bgCanvas
            .blToast(toast) { _ in }
            .environment(\.locale, AppLanguage.english.locale)
            .dynamicTypeSize(appearance.dynamicTypeSize)
            .environment(\.colorScheme, appearance.colorScheme)
            .frame(width: 393, height: 300)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: appearance.interfaceStyle)
            ),
            named: appearance.name
        )
    }
}
