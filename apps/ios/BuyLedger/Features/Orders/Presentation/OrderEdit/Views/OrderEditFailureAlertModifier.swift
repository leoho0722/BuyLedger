//
//  OrderEditFailureAlertModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 說明訂單或主檔選項沒有存成功的 alert，按下「知道了」之後才移除
private struct OrderEditFailureAlertModifier: ViewModifier {

    // MARK: - Properties

    /// 要顯示的說明；`nil` 時不呈現
    let message: LocalizedStringResource?

    /// 使用者確認說明後的處理
    let onDismiss: () -> Void

    // MARK: - Body

    /// 有說明時呈現 alert
    ///
    /// - Parameter content: 要套用的內容
    /// - Returns: 可以呈現說明的內容
    func body(content: Content) -> some View {
        content
            .alert(
                "orders.list.label.operationFailed",
                isPresented: isPresented,
                presenting: message
            ) { _ in
                Button("orders.merge.label.ok", role: .cancel) {}
            } message: { message in
                Text(message)
            }
    }
}

// MARK: - Private Method

private extension OrderEditFailureAlertModifier {

    /// alert 的呈現綁定；說明由另一層畫面接手時不當成使用者已確認
    var isPresented: Binding<Bool> {
        Binding {
            message != nil
        } set: { isPresented in
            guard !isPresented, message != nil else {
                return
            }
            onDismiss()
        }
    }
}

// MARK: - View Extension

extension View {

    /// 呈現訂單表單沒有存成功的說明
    ///
    /// - Parameters:
    ///   - message: 要顯示的說明；`nil` 時不呈現
    ///   - onDismiss: 使用者確認說明後的處理
    /// - Returns: 可以呈現說明的 view
    func orderEditFailureAlert(
        _ message: LocalizedStringResource?,
        onDismiss: @escaping () -> Void
    ) -> some View {
        modifier(OrderEditFailureAlertModifier(message: message, onDismiss: onDismiss))
    }
}
