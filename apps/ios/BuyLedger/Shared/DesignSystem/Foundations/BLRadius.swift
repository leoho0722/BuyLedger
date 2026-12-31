//
//  BLRadius.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import SwiftUI

/// 設計系統共用圓角
enum BLRadius {

    // MARK: - Properties

    /// 小圓角，適合列、chip 與輸入欄
    static let small: CGFloat = 10

    /// 大圓角，適合 iPadOS 卡片
    static let large: CGFloat = 16
}

// MARK: - Preview

#Preview("尺寸與圓角") {
    VStack(alignment: .leading, spacing: BLSpacing.large) {
        HStack(spacing: BLSpacing.medium) {
            RoundedRectangle(cornerRadius: BLRadius.small)
                .frame(width: 44, height: 44)
                .foregroundStyle(.blAccent)

            RoundedRectangle(cornerRadius: BLRadius.large)
                .frame(width: 44, height: 44)
                .foregroundStyle(.blOrange)
        }
    }
    .padding()
}
