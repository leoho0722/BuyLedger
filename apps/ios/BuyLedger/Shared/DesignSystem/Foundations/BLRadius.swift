//
//  BLRadius.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import SwiftUI

/// LeoKit 沒有提供的圓角
enum BLRadius {

    // MARK: - Properties

    /// 彩色主卡的圓角
    static let large: CGFloat = 16
}

// MARK: - Preview

#Preview("主卡圓角") {
    RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
        .frame(width: 88, height: 88)
        .foregroundStyle(.blAccent)
        .padding()
}
