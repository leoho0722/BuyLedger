//
//  SnapshotLaunchPhaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// 主內容出現之前的 `LaunchPhaseView` 與 `LaunchPreparingView` 的快照測試
@MainActor
struct SnapshotLaunchPhaseTests {

    /// 驗證主內容出現之前，根畫面只顯示關卡對應的空白或準備中畫面
    ///
    /// - Parameter example: 要拍攝的關卡
    @Test(arguments: GateExample.all)
    func launchPhaseView_主內容出現之前_只顯示關卡的畫面(example: GateExample) {
        // Given
        let phase = example.phase

        // When
        let view = makePhaseView(phase)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light)),
            named: example.name
        )
    }

    /// 驗證準備畫面在淺色與深色外觀下的內容，畫面符合基準圖
    ///
    /// - Parameter style: 淺色或深色外觀
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func launchPreparingView_正在更新資料_顯示進度與說明(style: UIUserInterfaceStyle) {
        // Given

        // When
        let view = LaunchPreparingView()
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: style)),
            named: name(of: style)
        )
    }

    /// 驗證準備畫面在最大輔助字級下顯示全部文字，不截斷；高度放得下全部內容，不驗證捲動
    @Test
    func launchPreparingView_最大字級_文字不截斷() {
        // Given

        // When
        let view = LaunchPreparingView()
            .environment(\.locale, AppLanguage.english.locale)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 874, height: 900)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }
}

// MARK: - Nested Types

extension SnapshotLaunchPhaseTests {

    /// 主內容出現之前的關卡
    struct GateExample: CustomTestStringConvertible, Sendable {

        /// 所有要拍攝的關卡
        static let all = [
            Self(name: "checking", phase: .checking),
            Self(name: "preparing", phase: .preparing),
        ]

        /// 基準圖檔名使用的名稱
        let name: String

        /// 根畫面收到的啟動階段
        let phase: AppSessionViewState.Phase

        /// 顯示在測試結果裡的關卡名稱
        var testDescription: String {
            name
        }
    }
}

// MARK: - Private Method

private extension SnapshotLaunchPhaseTests {

    /// 建立根畫面依啟動階段切換的部分，主內容以紅色代替，出現時會和基準圖不同
    ///
    /// - Parameter phase: 啟動的階段
    /// - Returns: 使用預設語言的畫面
    func makePhaseView(_ phase: AppSessionViewState.Phase) -> some View {
        LaunchPhaseView(
            phase: phase,
            send: { _ in },
            mainContent: { Color.red }
        )
        .environment(\.locale, AppLanguage.traditionalChinese.locale)
    }

    /// 取得基準圖檔名使用的外觀名稱
    ///
    /// - Parameter style: 淺色或深色外觀
    /// - Returns: 外觀名稱
    func name(of style: UIUserInterfaceStyle) -> String {
        style == .dark ? "dark" : "light"
    }
}
