//
//  ProgressCountFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把已完成筆數轉成「已完成/總筆數」的進度文字，例如「2/5」，數字不加千分位
struct ProgressCountFormatStyle {

    // MARK: - Properties

    /// 進度的總筆數
    private let total: Int

    // MARK: - Init

    /// 建立進度格式
    ///
    /// - Parameter total: 進度的總筆數
    init(total: Int) {
        self.total = total
    }
}

// MARK: - FormatStyle

extension ProgressCountFormatStyle: FormatStyle {

    /// 把已完成筆數轉成以斜線連接總筆數的進度文字
    ///
    /// - Parameter value: 已完成筆數
    /// - Returns: 已完成筆數、斜線與總筆數連接的字串，例如「2/5」
    func format(_ value: Int) -> String {
        "\(value)/\(total)"
    }
}

// MARK: - Convenience

extension FormatStyle where Self == ProgressCountFormatStyle {

    /// 建立進度格式
    ///
    /// - Parameter total: 進度的總筆數
    /// - Returns: 使用指定總筆數的進度格式
    static func progressCount(total: Int) -> Self {
        Self(total: total)
    }
}
