//
//  SnapshotLedgerFailureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `LedgerFailureView` 的快照測試，涵蓋每一種原因的淺色與深色外觀，以及最大字級
@MainActor
struct SnapshotLedgerFailureTests {

    /// 驗證每一種原因在淺色與深色外觀下的標題、說明與按鈕，畫面符合基準圖
    ///
    /// - Parameters:
    ///   - reason: 不能使用的原因
    ///   - appearance: 淺色或深色外觀
    @Test(
        "每一種原因的說明與按鈕",
        arguments: LedgerFailureViewState.Reason.allCases,
        [SnapshotAppearance.light, .dark]
    )
    func ledgerFailureView_各種原因_顯示對應說明與動作(
        reason: LedgerFailureViewState.Reason,
        appearance: SnapshotAppearance
    ) {
        // Given
        let viewState = LedgerFailureViewState(reason: reason, actions: actions(for: reason))

        // When
        let view = makeView(viewState, language: .traditionalChinese)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: appearance.interfaceStyle)),
            named: "\(reason)-\(appearance.name)"
        )
    }

    /// 驗證移開沒有完成時，在英文與系統最大的字級下，說明與按鈕仍完整換行
    @Test("移開沒有完成的說明在最大字級下完整換行")
    func ledgerFailureView_移開沒有完成且最大字級_文字完整換行() {
        // Given
        let viewState = LedgerFailureViewState(
            reason: .damaged,
            actions: [.retry, .moveAside],
            hasUnfinishedMove: true,
            hasFailedResolution: true
        )

        // When
        let view = makeView(viewState, language: .english)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 393, height: 3_200)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }
}

// MARK: - Private Method

private extension SnapshotLedgerFailureTests {

    /// 取得這個原因可以選的處置
    ///
    /// - Parameter reason: 不能使用的原因
    /// - Returns: 依畫面順序的處置
    func actions(for reason: LedgerFailureViewState.Reason) -> [LedgerFailureViewState.Action] {
        switch reason {
        case .unreadable, .damaged, .openingInterrupted: [.retry, .moveAside]
        case .newerSchema: [.moveAside]
        case .notUpgraded, .notCreated: [.retry]
        case .missing: [.startEmpty]
        }
    }

    /// 建立不會執行動作的畫面
    ///
    /// - Parameters:
    ///   - viewState: 不能使用的原因與處置的狀況
    ///   - language: 顯示的語言
    /// - Returns: 帳本不能使用的畫面
    func makeView(_ viewState: LedgerFailureViewState, language: AppLanguage) -> some View {
        LedgerFailureView(viewState: viewState, send: { _ in })
            .environment(\.locale, language.locale)
    }
}
