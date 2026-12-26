//
//  BLSingleLineAmountModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 讓金額維持單行，放不下時才縮小，避免從數字中間換行
struct BLSingleLineAmountModifier {

    // MARK: - Properties

    /// 目前的動態字級，用來在輔助使用字級放寬縮小下限
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
}

// MARK: - ViewModifier

extension BLSingleLineAmountModifier: ViewModifier {

    /// 回傳維持單行的內容
    ///
    /// - Parameter content: 獨占一行的金額文字
    /// - Returns: 套用單行與縮小下限後的 view
    func body(content: Content) -> some View {
        content
            .lineLimit(1)
            .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.5 : 0.7)
            // 只依寬度縮小；不固定高度時，父層分到的高度比一行矮，寬度足夠也會被縮小
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - blSingleLineAmount

extension View {

    /// 讓金額維持單行，放不下時才縮小；只用在已經獨占一行或版面優先的金額
    ///
    /// - Returns: 套用後的 view
    func blSingleLineAmount() -> some View {
        modifier(BLSingleLineAmountModifier())
    }
}

// MARK: - Preview

#Preview("單行金額") {
    VStack(alignment: .leading, spacing: LKSpacing.spacing16) {
        Text(verbatim: "NT$1,234")
            .blSingleLineAmount()

        Text(verbatim: "NT$1,234,567,890")
            .blSingleLineAmount()
            .environment(\.dynamicTypeSize, .accessibility5)
    }
    .font(LKFont.display.weight(.bold))
    .padding()
}
