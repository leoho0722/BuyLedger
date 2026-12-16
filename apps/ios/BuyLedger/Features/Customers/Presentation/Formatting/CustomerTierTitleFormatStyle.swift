//
//  CustomerTierTitleFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 依指定地區設定呈現客戶分級名稱
struct CustomerTierTitleFormatStyle {

    // MARK: - Properties

    /// 分級名稱使用的地區設定
    private let locale: Locale

    // MARK: - Init

    /// 建立客戶分級名稱格式
    ///
    /// - Parameter locale: 用於解析分級名稱的地區設定
    init(locale: Locale) {
        self.locale = locale
    }
}

// MARK: - FormatStyle

extension CustomerTierTitleFormatStyle: FormatStyle {

    /// 依地區設定解析本地化分級名稱，原文分級維持不變
    ///
    /// - Parameter value: 要呈現名稱的客戶分級
    /// - Returns: 解析後的本地化名稱或原文
    func format(_ value: CustomerTier) -> String {
        switch value.title {
        case .localized(let resource):
            AppLanguage.resolve(resource, locale: locale)

        case .verbatim(let text):
            text
        }
    }
}

// MARK: - Convenience

extension FormatStyle where Self == CustomerTierTitleFormatStyle {

    /// 建立客戶分級名稱格式
    ///
    /// - Parameter locale: 用於解析分級名稱的地區設定
    /// - Returns: 使用指定地區設定的客戶分級名稱格式
    static func customerTierTitle(locale: Locale) -> Self {
        Self(locale: locale)
    }
}
