//
//  LateFailureNoticeModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 畫面關閉後才失敗的寫入，由使用中的視窗通知一次
///
/// 自成一個 modifier，共用 Store 的畫面值逐字改變時只重算這裡
struct LateFailureNoticeModifier: ViewModifier {

    // MARK: - Properties

    /// 決定何時顯示通知的 Coordinator
    @Environment(AppCoordinator.self) private var coordinator

    // MARK: - Body

    /// 掛上通知，並在顯示的條件改變時請 Coordinator 重新判斷
    ///
    /// - Parameter content: 主內容
    /// - Returns: 會呈現通知的主內容
    func body(content: Content) -> some View {
        content
            .onChange(of: coordinator.lateFailureCondition, initial: true) {
                coordinator.updateLateFailureNotice()
            }
            .alert("common.general.label.actionNotFinished", isPresented: isPresented) {
                Button("orders.merge.label.ok", role: .cancel) {}
            } message: {
                Text("common.general.message.leftScreenActionNotFinished")
            }
    }
}

// MARK: - Private Method

private extension LateFailureNoticeModifier {

    /// 通知的呈現綁定；關閉時記下已經告知的失敗次數
    var isPresented: Binding<Bool> {
        Binding {
            coordinator.shownLateFailureCount != nil
        } set: { isPresented in
            guard !isPresented else {
                return
            }
            coordinator.dismissLateFailureNotice()
        }
    }
}
