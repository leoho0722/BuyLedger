//
//  FormatStyle+MigrationTimestamp.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

extension FormatStyle where Self == Date.VerbatimFormatStyle {

    /// 遷移目錄名稱裡的時間，例如 `20261224T093015123Z`；長度固定，字母順序就是時間先後
    static var migrationTimestamp: Self {
        // UTC、固定語系與西曆，不受裝置的語系與曆法設定影響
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
