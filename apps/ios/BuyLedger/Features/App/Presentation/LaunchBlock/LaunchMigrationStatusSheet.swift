//
//  LaunchMigrationStatusSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 從阻擋畫面打開的資料遷移狀態頁
struct LaunchMigrationStatusSheet: View {

    // MARK: - Properties

    /// 狀態頁的模型，和這次呈現一樣長壽
    @State private var model: MigrationStatusModel

    /// 使用者要求關閉
    let onClose: @MainActor () -> Void

    // MARK: - Init

    /// 建立狀態頁
    ///
    /// - Parameters:
    ///   - model: 狀態頁的模型，只使用第一次傳入的
    ///   - onClose: 使用者要求關閉時呼叫
    init(model: MigrationStatusModel, onClose: @escaping @MainActor () -> Void) {
        _model = State(initialValue: model)
        self.onClose = onClose
    }

    // MARK: - Body

    /// 狀態頁加上關閉按鈕
    var body: some View {
        NavigationStack {
            MigrationStatusView(model: model)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        closeButton
                    }
                }
        }
    }
}

// MARK: - Private Views

private extension LaunchMigrationStatusSheet {

    /// 關閉狀態頁的按鈕
    var closeButton: some View {
        Button {
            onClose()
        } label: {
            Image(systemName: "xmark")
        }
        .accessibilityLabel(Text("common.action.label.close"))
        .accessibilityIdentifier(BLAccessibilityID.LaunchBlock.migrationStatusCloseButton)
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    LaunchMigrationStatusSheet(
        model: MigrationStatusModel(
            fixed: MigrationStatusViewState(openedFrom: .switchNotCompleted(.insufficientSpace))
        ),
        onClose: {}
    )
}

#endif
