//
//  IdeographicCommaListFormatStyle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation

/// 把文字清單以頓號「、」串接成一段文字，可選擇略過空白項目
struct IdeographicCommaListFormatStyle {

    // MARK: - Properties

    /// 是否先修剪項目前後的空白並略過空項目
    private let omitsBlank: Bool

    // MARK: - Init

    /// 建立頓號串接格式
    ///
    /// - Parameter omitsBlank: 是否先修剪項目前後的空白並略過空項目；`false` 時項目原樣串接
    init(omitsBlank: Bool) {
        self.omitsBlank = omitsBlank
    }
}

// MARK: - FormatStyle

extension IdeographicCommaListFormatStyle: FormatStyle {

    /// 把清單依原順序以頓號串接
    ///
    /// - Parameter value: 要串接的項目
    /// - Returns: 以頓號串接的文字；略過空白後沒有有效項目或清單為空時為空字串
    func format(_ value: [String]) -> String {
        guard omitsBlank else {
            return value.joined(separator: "、")
        }
        return value
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "、")
    }
}

// MARK: - Convenience

extension FormatStyle where Self == IdeographicCommaListFormatStyle {

    /// 建立頓號串接格式
    ///
    /// - Parameter omitsBlank: 是否先修剪項目前後的空白並略過空項目
    /// - Returns: 依指定方式處理空白項目的頓號串接格式
    static func ideographicCommaList(omitsBlank: Bool) -> Self {
        Self(omitsBlank: omitsBlank)
    }
}
