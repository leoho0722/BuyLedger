//
//  BLTypography.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/4/30.
//

import SwiftUI

/// BuyLedger 支援的文字層級
enum BLTypographyStyle: String, CaseIterable {

    /// 頁面最主要標題
    case largeTitle = "Large Title"

    /// 列表或卡片中的強調標題
    case headline = "Headline"

    /// 主要內文
    case body = "Body"

    /// 補充說明文字
    case footnote = "Footnote"

    /// 標籤或圖說文字
    case caption = "Caption"

    /// 最小文字層級
    case caption2 = "Caption 2"
}

// MARK: - Computed Properties

extension BLTypographyStyle {

    /// 對應到 SwiftUI 動態字級的字型
    var font: Font {
        switch self {
        case .largeTitle:
                .largeTitle.bold()
        case .headline:
                .headline
        case .body:
                .body
        case .footnote:
                .footnote
        case .caption:
                .caption
        case .caption2:
                .caption2
        }
    }
}

// MARK: - Identifiable

extension BLTypographyStyle: Identifiable {

    /// 文字層級的穩定識別值
    var id: String { rawValue }
}
