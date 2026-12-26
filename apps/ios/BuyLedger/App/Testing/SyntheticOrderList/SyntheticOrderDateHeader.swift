//
//  SyntheticOrderDateHeader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

#if DEBUG

/// 合成訂單清單的日期標題
struct SyntheticOrderDateHeader: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 這一天在 UTC 的 0 點
    let date: Date

    // MARK: - Body

    /// 日期標題的內容
    var body: some View {
        Text(date, format: Date.FormatStyle(locale: locale, timeZone: .gmt).year().month().day())
            .font(BLTypographyStyle.footnote.font.weight(.semibold))
            .foregroundStyle(.blSecondaryLabel)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Preview

#Preview {
    SyntheticOrderDateHeader(date: Date(timeIntervalSince1970: 1_704_067_200))
}

#endif
