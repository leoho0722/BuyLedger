//
//  BLFocusSyncModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 讓呼叫端持有的焦點狀態與鍵盤焦點保持相同
private struct BLFocusSyncModifier: ViewModifier {

    // MARK: - Properties

    /// 呼叫端持有的焦點狀態
    @Binding var isFocused: Bool

    /// 欄位實際的鍵盤焦點
    let keyboardFocus: FocusState<Bool>.Binding

    // MARK: - Body

    /// 出現時依呼叫端的狀態還原焦點，之後雙向同步
    ///
    /// - Parameter content: 含有輸入欄位的內容
    /// - Returns: 焦點與呼叫端同步的內容
    func body(content: Content) -> some View {
        content
            .onAppear {
                keyboardFocus.wrappedValue = isFocused
            }
            .onChange(of: keyboardFocus.wrappedValue) { _, newValue in
                guard newValue != isFocused else {
                    return
                }
                isFocused = newValue
            }
            .onChange(of: isFocused) { _, newValue in
                guard newValue != keyboardFocus.wrappedValue else {
                    return
                }
                keyboardFocus.wrappedValue = newValue
            }
    }
}

// MARK: - View Extension

extension View {

    /// 讓呼叫端持有的焦點狀態與鍵盤焦點保持相同；表單重新呈現時依呼叫端的狀態還原焦點
    ///
    /// - Parameters:
    ///   - isFocused: 呼叫端持有的焦點狀態
    ///   - keyboardFocus: 欄位實際的鍵盤焦點
    /// - Returns: 焦點與呼叫端同步的內容
    func blFocusSync(
        _ isFocused: Binding<Bool>,
        with keyboardFocus: FocusState<Bool>.Binding
    ) -> some View {
        modifier(BLFocusSyncModifier(isFocused: isFocused, keyboardFocus: keyboardFocus))
    }
}
