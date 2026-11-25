//
//  CurrencyNameFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 正體中文顯示本地化幣別名稱，英文顯示幣別代碼
struct CurrencyNameFormatStyle {

    // MARK: - Properties

    /// 用來判斷 App 顯示語言的地區設定
    private let locale: Locale

    // MARK: - Init

    /// 建立依指定地區設定選擇幣別顯示方式的樣式
    ///
    /// - Parameter locale: 用於判斷 App 顯示語言的地區設定
    init(locale: Locale) {
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension CurrencyNameFormatStyle: FormatStyle {

    /// 依 App 顯示語言取得幣別名稱或代碼
    ///
    /// - Parameter value: 要呈現的幣別代碼
    /// - Returns: 正體中文的本地化名稱，查無名稱或使用英文時回傳原始代碼
    func format(_ value: String) -> String {
        let language = AppLanguage(locale: locale)
        guard language == .traditionalChinese else {
            return value
        }

        let name = CurrencyDisplayName.localizedName(code: value, locale: language.locale)
        return name.isEmpty ? value : name
    }
}

// MARK: - Convenience

extension FormatStyle where Self == CurrencyNameFormatStyle {

    /// 建立依 App 顯示語言呈現幣別的樣式
    ///
    /// - Parameter locale: 用於判斷 App 顯示語言的地區設定
    /// - Returns: 使用指定地區設定的幣別名稱樣式
    static func currencyName(locale: Locale) -> Self {
        Self(locale: locale)
    }
}
