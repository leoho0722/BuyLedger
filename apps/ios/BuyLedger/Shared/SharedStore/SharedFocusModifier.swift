//
//  SharedFocusModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 讓畫面的焦點和宿主記下的輸入欄互相跟隨
private struct SharedFocusModifier<Field: Hashable>: ViewModifier {

    // MARK: - Properties

    /// 宿主記下的輸入欄
    @Binding var field: Field?

    /// 畫面目前聚焦的輸入欄
    let focus: FocusState<Field?>.Binding

    /// 是否已經把宿主記下的輸入欄套到這個畫面
    @State private var hasAppeared = false

    // MARK: - Body

    /// 任一邊改變時更新另一邊；畫面重新建立時恢復原本聚焦的輸入欄
    ///
    /// - Parameter content: 要套用的內容
    /// - Returns: 焦點和宿主保持相同的內容
    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !hasAppeared else {
                    return
                }
                hasAppeared = true
                focus.wrappedValue = field
            }
            .onChange(of: field) { _, newValue in
                guard focus.wrappedValue != newValue else {
                    return
                }
                focus.wrappedValue = newValue
            }
            .onChange(of: focus.wrappedValue) { _, newValue in
                guard field != newValue else {
                    return
                }
                field = newValue
            }
    }
}

// MARK: - View Extension

extension View {

    /// 讓畫面的焦點和宿主記下的輸入欄互相跟隨
    ///
    /// - Parameters:
    ///   - focus: 畫面的焦點
    ///   - host: 畫面使用的宿主
    /// - Returns: 焦點和宿主保持相同的內容
    func sharedFocus<ViewState, Intent, Output>(
        _ focus: FocusState<ViewState.FocusedField?>.Binding,
        host: SharedStoreHost<ViewState, Intent, Output>
    ) -> some View {
        modifier(SharedFocusModifier(field: Bindable(host).focusedField, focus: focus))
    }
}
