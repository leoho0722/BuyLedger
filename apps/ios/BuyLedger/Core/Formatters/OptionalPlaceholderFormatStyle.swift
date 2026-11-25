//
//  OptionalPlaceholderFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把可選值轉成文字：沒有值時顯示佔位符號「—」，有值時交給基底樣式格式化
struct OptionalPlaceholderFormatStyle<Base: FormatStyle> where Base.FormatOutput == String {

    // MARK: - Properties

    /// 有值時使用的基底樣式
    private let base: Base

    // MARK: - Init

    /// 建立可選值格式，有值時交給基底樣式
    ///
    /// - Parameter base: 有值時使用的基底樣式
    init(_ base: Base) {
        self.base = base
    }
}

// MARK: - FormatStyle

extension OptionalPlaceholderFormatStyle: FormatStyle {

    /// 把可選值轉成文字，沒有值時顯示佔位符號
    ///
    /// - Parameter value: 要格式化的可選值
    /// - Returns: 有值時為基底樣式的輸出，`nil` 時為「—」
    func format(_ value: Base.FormatInput?) -> String {
        guard let value else {
            return "—"
        }
        return base.format(value)
    }
}

// MARK: - Convenience

extension FormatStyle {

    /// 建立可選值格式，沒有值時顯示「—」，有值時交給基底樣式
    ///
    /// - Parameter base: 有值時使用的基底樣式
    /// - Returns: 包住基底樣式、沒有值時顯示佔位符號的格式
    static func optionalPlaceholder<Base: FormatStyle>(
        _ base: Base
    ) -> Self where Self == OptionalPlaceholderFormatStyle<Base>, Base.FormatOutput == String {
        OptionalPlaceholderFormatStyle(base)
    }
}
