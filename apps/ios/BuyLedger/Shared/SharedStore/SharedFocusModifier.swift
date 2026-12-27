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

    /// 由蓋在上面的另一個畫面負責的輸入欄，這個畫面不套用也不清掉；沒有時為 `nil`
    let excludedField: Field?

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
                focus.wrappedValue = ownField
            }
            .onChange(of: field) {
                guard focus.wrappedValue != ownField else {
                    return
                }
                focus.wrappedValue = ownField
            }
            .onChange(of: focus.wrappedValue) { _, newValue in
                guard ownField != newValue else {
                    return
                }
                field = newValue
            }
    }
}

// MARK: - Private Method

private extension SharedFocusModifier {

    /// 宿主記下的輸入欄中，屬於這個畫面的那一個
    var ownField: Field? {
        field == excludedField ? nil : field
    }
}

// MARK: - View Extension

extension View {

    /// 讓畫面的焦點和宿主記下的輸入欄互相跟隨
    ///
    /// - Parameters:
    ///   - focus: 畫面的焦點
    ///   - host: 畫面使用的宿主
    ///   - excludedField: 由蓋在上面的另一個畫面負責的輸入欄
    /// - Returns: 焦點和宿主保持相同的內容
    func sharedFocus<ViewState, Intent, Output>(
        _ focus: FocusState<ViewState.FocusedField?>.Binding,
        host: SharedStoreHost<ViewState, Intent, Output>,
        excluding excludedField: ViewState.FocusedField? = nil
    ) -> some View {
        modifier(
            SharedFocusModifier(
                field: Bindable(host).focusedField,
                focus: focus,
                excludedField: excludedField
            )
        )
    }
}
