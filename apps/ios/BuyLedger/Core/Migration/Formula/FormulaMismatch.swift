//
//  FormulaMismatch.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import BuyLedgerSharedMigration

/// 一筆訂單在兩邊的公式結果哪裡不同；只有編號與項目名稱，可以寫進問題紀錄
struct FormulaMismatch: Equatable, Sendable {

    // MARK: - Properties

    /// 結果不同的訂單編號
    let orderID: String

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
    ///   - orderID: 計算的訂單編號
    ///   - appItems: App 公式的結果
    ///   - sharedItems: 共用模組公式的結果
    /// - Note: 只有一邊有的項目也算不同，名稱後面加上 `.missingInShared` 或 `.missingInApp`
    init?(
        orderID: String,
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
        self.init(orderID: orderID, itemNames: itemNames)
    }

    /// 以快照的值無法轉換的原因建立
    ///
    /// - Parameters:
    ///   - orderID: 計算的訂單編號
    ///   - conversionError: 無法轉換的原因
    init(orderID: String, conversionError: SharedLedgerError) {
        self.init(
            orderID: orderID,
            itemNames: [Self.unconvertiblePrefix + conversionError.resultCode]
        )
    }

    /// 以共用模組無法計算的原因建立
    ///
    /// - Parameters:
    ///   - orderID: 計算的訂單編號
    ///   - sharedFailure: 共用模組回報的失敗
    init(orderID: String, sharedFailure: SharedData.LedgerFailure) {
        self.init(
            orderID: orderID,
            itemNames: [Self.sharedFailedPrefix + sharedFailure.diagnosticCode]
        )
    }
}

// MARK: - Computed Properties

extension FormulaMismatch {

    /// 交給共用模組記錄的問題
    var finding: SharedMigration.MigrationFinding {
        SharedMigration.MigrationFinding(
            code: MigrationFindingCode.formulaMismatch.rawValue,
            entity: DatasetEntity.order.rawValue,
            reference: orderID,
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
