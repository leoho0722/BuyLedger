//
//  Optional+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

// MARK: - Internal Method

extension Optional {

    /// 以接受可選值的樣式轉成文字，例如沒有值時顯示「—」的 `optionalPlaceholder(_:)`
    ///
    /// - Parameter style: 接受這個可選值的樣式
    /// - Returns: 樣式的輸出
    func formatted<Style: FormatStyle>(
        _ style: Style
    ) -> Style.FormatOutput where Style.FormatInput == Self {
        style.format(self)
    }
}
