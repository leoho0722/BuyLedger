//
//  CurrencyDisplayName.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/19.
//

import Foundation

/// 幣別本地化名稱的查表入口與選擇器的標籤設定
struct CurrencyDisplayName {

    // MARK: - Properties

    /// 顯示與搜尋使用的語系
    let locale: Locale
}

// MARK: - Internal Method

extension CurrencyDisplayName {

    /// 建立幣別選擇器共用的顯示名稱與搜尋方式
    ///
    /// - Returns: 依 App 語言顯示名稱，並依語系提供搜尋補充文字的設定
    func optionLabeling() -> OptionPickerSheet.Labeling {
        OptionPickerSheet.Labeling {
            $0.formatted(.currencyName(locale: locale))
        } searchKeywords: {
            localizedName(code: $0)
        }
    }

    /// 以 Foundation 查找幣別的本地化名稱
    ///
    /// - Parameter code: 幣別的 ISO 4217 代碼
    /// - Returns: Foundation 回傳的名稱，缺少名稱時為空字串
    func localizedName(code: String) -> String {
        locale.localizedString(forCurrencyCode: code) ?? ""
    }
}
