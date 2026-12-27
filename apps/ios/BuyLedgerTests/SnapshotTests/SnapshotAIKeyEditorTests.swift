//
//  SnapshotAIKeyEditorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// 自填 AI 摘要金鑰 sheet 的快照測試，涵蓋有沒有存過金鑰、失敗的說明、深色外觀與最大字級
@MainActor
struct SnapshotAIKeyEditorTests {

    /// 驗證每種狀態的說明、輸入欄與清除鍵都看得到，畫面符合基準圖
    ///
    /// - Parameter scenario: sheet 的狀態與外觀
    @Test("自填金鑰 sheet 的各種狀態", arguments: Scenario.allCases)
    func aiKeyEditorSheet_各種狀態_說明與按鈕看得到(scenario: Scenario) {
        // Given
        let editor = SettingsViewState.AIKeyEditor(
            providerName: "Anthropic",
            hasOwnKey: scenario.hasOwnKey,
            isConfirmingClear: false,
            isWriting: false,
            problem: scenario.problem
        )

        // When
        let view = AIKeyEditorSheet(
            editor: editor,
            isClearConfirmationPresented: .constant(false),
            onCancel: {},
            onSave: { _ in },
            onClear: {}
        )
        .environment(\.locale, AppLanguage.traditionalChinese.locale)
        .environment(\.colorScheme, scenario.colorScheme)
        .environment(\.dynamicTypeSize, scenario.dynamicTypeSize)
        .frame(width: 393, height: scenario.height)

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: scenario.interfaceStyle)
            ),
            named: scenario.rawValue
        )
    }
}

// MARK: - Nested Types

extension SnapshotAIKeyEditorTests {

    /// sheet 的狀態與外觀
    enum Scenario: String, CaseIterable, Sendable {

        /// 還沒有存過金鑰
        case withoutKey

        /// 還沒有存過金鑰，深色外觀
        case withoutKeyDark

        /// 已經存過金鑰
        case ownKey

        /// 已經存過金鑰，深色外觀
        case ownKeyDark

        /// 沒有存成功
        case saveFailed

        /// 沒有存成功，深色外觀
        case saveFailedDark

        /// 裝置不能使用鑰匙圈而沒有清除，支援範圍內最大的字級 (AX3)
        case clearUnavailableLargestText

        /// 是否已經存過金鑰
        var hasOwnKey: Bool {
            switch self {
            case .ownKey, .ownKeyDark, .clearUnavailableLargestText:
                true

            case .withoutKey, .withoutKeyDark, .saveFailed, .saveFailedDark:
                false
            }
        }

        /// 沒有完成的動作與原因
        var problem: SettingsViewState.AIKeyProblem? {
            switch self {
            case .withoutKey, .withoutKeyDark, .ownKey, .ownKeyDark:
                nil

            case .saveFailed, .saveFailedDark:
                .saveFailed

            case .clearUnavailableLargestText:
                .clearUnavailable
            }
        }

        /// 是否為深色外觀
        var isDark: Bool {
            switch self {
            case .withoutKeyDark, .ownKeyDark, .saveFailedDark:
                true

            case .withoutKey, .ownKey, .saveFailed, .clearUnavailableLargestText:
                false
            }
        }

        /// 顏色的外觀
        var colorScheme: ColorScheme {
            isDark ? .dark : .light
        }

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            isDark ? .dark : .light
        }

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize {
            self == .clearUnavailableLargestText ? .accessibility3 : .large
        }

        /// 看得到全部內容的高度
        var height: CGFloat {
            self == .clearUnavailableLargestText ? 1_600 : 852
        }
    }
}
