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
    @Test("自填金鑰 sheet 的各種狀態", arguments: Scenario.all)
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
            named: scenario.name
        )
    }
}

// MARK: - Nested Types

extension SnapshotAIKeyEditorTests {

    /// sheet 的狀態與外觀
    struct Scenario: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的狀態
        static let all = [
            Self(name: "withoutKey", hasOwnKey: false),
            Self(name: "withoutKeyDark", hasOwnKey: false, colorScheme: .dark),
            Self(name: "ownKey", hasOwnKey: true),
            Self(name: "ownKeyDark", hasOwnKey: true, colorScheme: .dark),
            Self(
                name: "saveFailed",
                hasOwnKey: false,
                problem: .init(operation: .save, reason: .failed)
            ),
            Self(
                name: "saveFailedDark",
                hasOwnKey: false,
                problem: .init(operation: .save, reason: .failed),
                colorScheme: .dark
            ),
            // 裝置不能使用鑰匙圈而沒有清除，支援範圍內最大的字級 (AX3)
            Self(
                name: "clearUnavailableLargestText",
                hasOwnKey: true,
                problem: .init(operation: .clear, reason: .unavailable),
                dynamicTypeSize: .accessibility3,
                height: 1_600
            ),
        ]

        /// 快照檔名使用的名稱
        let name: String

        /// 是否已經存過金鑰
        let hasOwnKey: Bool

        /// 沒有完成的動作與原因
        var problem: SettingsViewState.AIKeyProblem?

        /// 顏色的外觀
        var colorScheme: ColorScheme = .light

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize = .large

        /// 看得到全部內容的高度
        var height: CGFloat = 852

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            colorScheme == .dark ? .dark : .light
        }

        /// 顯示在測試結果裡的狀態名稱
        var testDescription: String {
            name
        }
    }
}
