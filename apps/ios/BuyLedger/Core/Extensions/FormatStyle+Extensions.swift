//
//  FormatStyle+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

// MARK: - TWD

extension FormatStyle where Self == Decimal.FormatStyle.Currency {

    /// 建立以整數呈現新台幣金額的樣式
    ///
    /// - Parameter locale: 用於呈現幣別符號及數字的地區設定
    /// - Returns: 使用指定地區設定的整數新台幣樣式
    static func twd(locale: Locale) -> Self {
        .currency(code: "TWD").precision(.fractionLength(0)).locale(locale)
    }
}

// MARK: - Percent Up to One Fraction Digit

extension FormatStyle where Self == FloatingPointFormatStyle<Double>.Percent {

    /// 建立最多顯示一位小數的百分比樣式
    ///
    /// - Parameter locale: 用於呈現百分比的地區設定
    /// - Returns: 使用指定地區設定且整數省略小數位的百分比樣式
    static func percentUpToOneFractionDigit(locale: Locale) -> Self {
        .percent.precision(.fractionLength(0...1)).locale(locale)
    }
}

// MARK: - Compact UTC Timestamp

extension FormatStyle where Self == Date.VerbatimFormatStyle {

    /// 用在檔案與目錄名稱的 UTC 時間，例如 `20261224T093015123Z`；長度固定，字母順序就是時間先後
    static var compactUTCTimestamp: Self {
        // 固定語系與西曆，不受裝置的語系與曆法設定影響
        Self(
            format: """
                \(year: .padded(4))\(month: .twoDigits)\(day: .twoDigits)T\
                \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\
                \(minute: .twoDigits)\(second: .twoDigits)\(secondFraction: .fractional(3))Z
                """,
            locale: Locale(identifier: "en_US_POSIX"),
            timeZone: .gmt,
            calendar: Calendar(identifier: .gregorian)
        )
    }
}
