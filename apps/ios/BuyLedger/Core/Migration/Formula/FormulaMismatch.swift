//
//  FormulaMismatch.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import BuyLedgerSharedMigration

/// 一筆訂單或一個月份在兩邊的公式結果哪裡不同；只有編號、月份與項目名稱，可以寫進問題紀錄
struct FormulaMismatch: Equatable, Sendable {

    // MARK: - Properties

    /// 結果不同的訂單或月份
    let subject: Subject

    /// 不同的項目名稱，或無法比較的原因
    let itemNames: [String]

    /// 項目名稱之間的分隔
    private static let nameSeparator = ", "

    /// 共用模組沒有算出這一項時，接在名稱後面
    private static let missingInSharedSuffix = ".missingInShared"

    /// App 沒有算出這一項時，接在名稱後面
    private static let missingInAppSuffix = ".missingInApp"

    /// 快照的值無法轉換時，接在原因前面
    private static let unconvertiblePrefix = "unconvertible."

    /// 無法轉換的原因是某個欄位的值時，接在欄位名稱前面
    private static let unreadableValuePrefix = "unreadableValue."

    /// 共用模組無法計算時，接在原因前面
    private static let sharedFailedPrefix = "sharedFailed."
}

// MARK: - Init

extension FormulaMismatch {

    /// 逐項比較兩邊的結果，全部相同時為 `nil`
    ///
    /// - Parameters:
    ///   - subject: 計算的訂單或月份
    ///   - appItems: App 公式的結果
    ///   - sharedItems: 共用模組公式的結果
    /// - Note: 只有一邊有的項目也算不同，名稱後面加上 `.missingInShared` 或 `.missingInApp`
    init?(
        subject: Subject,
        appItems: [FormulaComparison.ResultItem],
        sharedItems: [FormulaComparison.ResultItem]
    ) {
        let differentNames = appItems.compactMap { appItem -> String? in
            guard let sharedItem = sharedItems.first(where: { $0.name == appItem.name }) else {
                return appItem.name + Self.missingInSharedSuffix
            }
            return sharedItem == appItem ? nil : appItem.name
        }
        let appNames = Set(appItems.map(\.name))
        let missingNames = sharedItems
            .filter { !appNames.contains($0.name) }
            .map { $0.name + Self.missingInAppSuffix }

        let itemNames = differentNames + missingNames
        guard !itemNames.isEmpty else {
            return nil
        }
        self.init(subject: subject, itemNames: itemNames)
    }

    /// 以快照的值無法轉換的原因建立
    ///
    /// - Parameters:
    ///   - subject: 計算的訂單或月份
    ///   - conversionError: 無法轉換的原因
    init(subject: Subject, conversionError: SharedLedgerError) {
        self.init(
            subject: subject,
            itemNames: [Self.unconvertiblePrefix + conversionError.resultCode]
        )
    }

    /// 以共用模組無法計算的原因建立
    ///
    /// - Parameters:
    ///   - subject: 計算的訂單或月份
    ///   - sharedFailure: 共用模組回報的失敗
    init(subject: Subject, sharedFailure: SharedData.LedgerFailure) {
        self.init(
            subject: subject,
            itemNames: [Self.sharedFailedPrefix + sharedFailure.diagnosticCode]
        )
    }
}

// MARK: - Nested Types

extension FormulaMismatch {

    /// 計算結果的範圍
    enum Subject: Equatable, Sendable {

        /// 一筆訂單
        ///
        /// - Parameter id: 訂單編號
        case order(id: String)

        /// 一個月份的合計
        ///
        /// - Parameter text: 月份，例如 `2026-12`
        case month(text: String)

        /// 所有月份的合計，用在任何一個月份都算不出來時
        case allMonths

        /// 問題紀錄的紀錄種類，月份不屬於特定種類，是空字串
        var entity: String {
            switch self {
            case .order:
                return DatasetEntity.order.rawValue

            case .month, .allMonths:
                return ""
            }
        }

        /// 問題紀錄的訂單編號或月份
        var reference: String {
            switch self {
            case .order(let id):
                return id

            case .month(let text):
                return text

            case .allMonths:
                return ""
            }
        }
    }
}

// MARK: - Computed Properties

extension FormulaMismatch {

    /// 交給共用模組記錄的問題
    var finding: SharedMigration.MigrationFinding {
        SharedMigration.MigrationFinding(
            code: MigrationFindingCode.formulaMismatch.rawValue,
            entity: subject.entity,
            reference: subject.reference,
            detail: itemNames.joined(separator: Self.nameSeparator)
        )
    }
}

// MARK: - Internal Method

extension FormulaMismatch {

    /// 從問題紀錄的說明取出項目名稱，哪一邊沒有與無法計算的原因只留在紀錄裡
    ///
    /// - Parameter detail: `finding` 組出的說明
    /// - Returns: 項目名稱，或值讀不懂的欄位名稱；其他無法計算的原因為空字串
    static func names(in detail: String) -> String {
        detail
            .split(separator: nameSeparator)
            .compactMap { name(in: $0) }
            .joined(separator: nameSeparator)
    }
}

// MARK: - Private Method

private extension FormulaMismatch {

    /// 從說明的其中一項取出名稱
    ///
    /// - Parameter item: 說明以分隔拆開之後的一項
    /// - Returns: 項目或欄位的名稱，這一項只有原因時為 `nil`
    static func name(in item: Substring) -> String? {
        let fieldPrefix = unconvertiblePrefix + unreadableValuePrefix
        if item.hasPrefix(fieldPrefix) {
            return String(item.dropFirst(fieldPrefix.count))
        }
        guard !item.hasPrefix(unconvertiblePrefix), !item.hasPrefix(sharedFailedPrefix) else {
            return nil
        }

        for suffix in [missingInSharedSuffix, missingInAppSuffix] where item.hasSuffix(suffix) {
            return String(item.dropLast(suffix.count))
        }
        return String(item)
    }
}
