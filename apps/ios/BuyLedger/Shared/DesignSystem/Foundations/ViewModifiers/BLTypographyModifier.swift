//
//  BLTypographyModifier.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/31.
//

import LeoKit
import SwiftUI

/// 套用 BuyLedger 文字層級的 view modifier
struct BLTypographyModifier {

    // MARK: - Properties

    /// 要套用的文字層級
    let style: BLTypographyStyle
}

// MARK: - ViewModifier

extension BLTypographyModifier: ViewModifier {

    /// 回傳套用字型後的內容
    /// - Parameter content: 要套用文字樣式的內容
    /// - Returns: 套用字型後的 view
    func body(content: Content) -> some View {
        content
            .font(style.font)
    }
}

// MARK: - blTextStyle

extension View {

    /// 套用 BuyLedger 設計系統的文字樣式
    /// - Parameter style: 要套用的文字層級
    /// - Returns: 套用文字樣式後的 view
    func blTextStyle(_ style: BLTypographyStyle) -> some View {
        modifier(BLTypographyModifier(style: style))
    }
}

// MARK: - Preview

#Preview("文字層級") {
    VStack(alignment: .leading, spacing: LKSpacing.spacing12) {
        ForEach(BLTypographyStyle.allCases) { style in
            Text(style.rawValue)
                .blTextStyle(style)
        }
    }
    .padding()
}
