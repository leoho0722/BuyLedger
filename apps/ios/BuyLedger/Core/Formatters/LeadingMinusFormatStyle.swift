//
//  LeadingMinusFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 在另一個樣式的輸出前固定加上減號，例如「-$0」
struct LeadingMinusFormatStyle<Base: FormatStyle> where Base.FormatOutput == String {

    // MARK: - Properties

    /// 提供原始顯示文字的基底樣式
    private let base: Base

    // MARK: - Init

    /// 建立一律加上前置減號的樣式
    ///
    /// - Parameter base: 產生原始顯示文字的樣式
    init(_ base: Base) {
        self.base = base
    }
}

// MARK: - FormatStyle

extension LeadingMinusFormatStyle: FormatStyle {

    /// 先以基底樣式格式化，再在輸出最前面加上減號
    ///
    /// - Parameter value: 要交給基底樣式的值
    /// - Returns: 一律加上前置減號的文字，零也會加上減號
    func format(_ value: Base.FormatInput) -> String {
        "-" + base.format(value)
    }
}

// MARK: - Convenience

extension FormatStyle {

    /// 建立在基底樣式輸出前固定加上減號的樣式
    ///
    /// - Parameter base: 決定原始文字格式的樣式
    /// - Returns: 保留基底樣式輸入型別的前置減號樣式
    static func leadingMinus<Base: FormatStyle>(
        _ base: Base
    ) -> Self where Self == LeadingMinusFormatStyle<Base>, Base.FormatOutput == String {
        LeadingMinusFormatStyle(base)
    }
}
