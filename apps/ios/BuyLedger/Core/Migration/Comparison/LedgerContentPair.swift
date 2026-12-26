//
//  LedgerContentPair.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

/// 兩個資料庫在同一個時點的帳本，以及各自算好的逐筆雜湊與金額合計
struct LedgerContentPair: Sendable {

    // MARK: - Properties

    /// SwiftData 的帳本，訂單要帶著照片的雜湊
    let legacy: LegacyLedgerSnapshot

    /// SwiftData 的逐筆雜湊與金額合計
    let legacyReport: LedgerDatasetReport

    /// 共用資料庫的帳本
    let shared: KotlinReference<SharedData.LedgerSnapshot>

    /// 共用資料庫的逐筆雜湊與金額合計
    let sharedReport: KotlinReference<SharedData.RawDatasetReport>
}

// MARK: - Init

extension LedgerContentPair {

    /// 計算 SwiftData 的逐筆雜湊並建立；寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的帳本，訂單要帶著照片的雜湊
    ///   - shared: 共用資料庫的帳本
    ///   - sharedReport: 由 `shared` 算出的逐筆雜湊與金額合計
    init(
        legacy: LegacyLedgerSnapshot,
        shared: KotlinReference<SharedData.LedgerSnapshot>,
        sharedReport: KotlinReference<SharedData.RawDatasetReport>
    ) {
        self.init(
            legacy: legacy,
            legacyReport: LedgerDatasetChecksum(snapshot: legacy).report(),
            shared: shared,
            sharedReport: sharedReport
        )
    }
}

// MARK: - Internal Method

extension LedgerContentPair {

    /// 找出兩邊的差異；有照片找不到的訂單，只要其餘的照片都在就不算照片不同
    ///
    /// - Parameter missingPhotos: 每筆訂單在兩個資料庫都找不到的照片雜湊
    /// - Returns: 兩邊的差異，相同時是空的
    /// - Throws: 找不出不同的欄位時丟出 `SharedLedgerError`
    func findDifferences(
        missingPhotos: [LedgerDifference.Key: Set<String>] = [:]
    ) throws(SharedLedgerError) -> [LedgerDifference] {
        let differences = try LedgerDifference.find(
            legacy: LedgerDifference.Side(legacy: legacy, records: legacyReport.records),
            shared: LedgerDifference.Side(shared: shared, records: sharedReport.object.records)
        )
        guard !missingPhotos.isEmpty else {
            return differences
        }

        let legacyHashes = Dictionary(
            grouping: legacy.orders,
            by: { LedgerDifference.Key($0.id) }
        )
            .mapValues { $0.map(\.photoHashes) }
        return differences.compactMap { difference in
            guard difference.entity == .order,
                  let missingHashes = missingPhotos[difference.key] else {
                return difference
            }
            let availableHashes = availablePhotoHashes(
                ofOrder: difference.key,
                excluding: missingHashes
            )
            let isUpToDate = availableHashes.isEmpty
                || legacyHashes[difference.key]?.allSatisfy { $0 == availableHashes } == true
            return isUpToDate ? difference.excludingPhotos() : difference
        }
    }

    /// 找出兩邊依幣別不同的金額合計
    ///
    /// - Returns: 依幣別代碼排序的差異，兩邊相同時是空的
    func findTotalDifferences() -> [LedgerTotalDifference] {
        typealias Totals = LedgerTotalDifference.Totals
        let legacyTotals = legacyReport.controlTotals.map { total in
            (
                total.currency,
                Totals(
                    orderCount: total.orderCount,
                    chargedAmount: total.chargedAmount.text,
                    itemCost: total.itemCost.text
                )
            )
        }
        let sharedTotals = sharedReport.object.controlTotals.map { total in
            (
                total.currency,
                Totals(
                    orderCount: Int(total.orderCount),
                    chargedAmount: total.chargedAmount,
                    itemCost: total.itemCost
                )
            )
        }
        return LedgerTotalDifference.find(
            // Swift 把不同的 Unicode 寫法視為同一個鍵，幣別代碼不是標準寫法時可能重複
            legacy: Dictionary(legacyTotals) { first, _ in first },
            shared: Dictionary(sharedTotals) { first, _ in first }
        )
    }

    /// 共用資料庫中一筆訂單還找得到的照片
    ///
    /// - Parameters:
    ///   - orderID: 訂單編號
    ///   - missingHashes: 找不到的照片雜湊
    /// - Returns: 依照片順序的雜湊
    func availablePhotoHashes(
        ofOrder orderID: LedgerDifference.Key,
        excluding missingHashes: Set<String>
    ) -> [String] {
        shared.object.photoHashes(orderId: orderID.text).filter { !missingHashes.contains($0) }
    }
}
