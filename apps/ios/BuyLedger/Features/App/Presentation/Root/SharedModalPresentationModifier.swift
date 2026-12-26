//
//  SharedModalPresentationModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 觀察目前分頁的共用 Store 有沒有 sheet 或 alert 呈現中，改變時通知根功能
///
/// 共用 Store 改變狀態時不經過 TCA 的事件，所以由 view 觀察；自成一個 modifier，畫面值逐字改變時只重算這裡
struct SharedModalPresentationModifier: ViewModifier {

    // MARK: - Properties

    /// 讀取目前分頁有沒有 sheet 或 alert 呈現中；在這裡的 `body` 讀取，改變時才會只重算這個 modifier
    let isPresentingModal: @MainActor () -> Bool

    /// 改變時的通知，第一次顯示時也會通知目前的值
    let onPresentationChanged: @MainActor (Bool) -> Void

    // MARK: - Body

    /// 內容不變，只加上觀察
    ///
    /// - Parameter content: 被觀察的主內容
    /// - Returns: 加上觀察的內容
    func body(content: Content) -> some View {
        content
            .onChange(of: isPresentingModal(), initial: true) { _, isPresenting in
                onPresentationChanged(isPresenting)
            }
    }
}
