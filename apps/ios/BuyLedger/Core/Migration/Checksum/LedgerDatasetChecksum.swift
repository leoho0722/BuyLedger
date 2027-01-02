//
//  LedgerDatasetChecksum.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

/// 計算帳本快照的 checksum，和共用模組的 `DatasetChecksum` 對同一份資料算出相同的結果
struct LedgerDatasetChecksum {

    // MARK: - Properties

    /// 要計算的帳本內容
    let snapshot: LegacyLedgerSnapshot
}

// MARK: - Internal Method

extension LedgerDatasetChecksum {

    /// 計算整個帳本
    ///
    /// - Returns: checksum、逐筆雜湊與金額合計
    func report() -> LedgerDatasetReport {
        let lines = lines()
        return LedgerDatasetReport(
            checksum: checksum(of: lines),
            entities: DatasetEntity.allCases.map { entity in
                let entityLines = lines.filter {
                    $0.entity == entity
                }
                return LedgerDatasetReport.Entity(
                    entity: entity,
                    recordCount: entityLines.count,
                    checksum: checksum(of: entityLines)
                )
            },
            records: lines.map {
                LedgerDatasetReport.Record(
                    entity: $0.entity,
                    key: $0.key,
                    sha256: Data($0.text.utf8).sha256
                )
            },
            controlTotals: controlTotals()
        )
    }

    /// 資料集的每一行，順序只由內容決定
    ///
    /// - Returns: 每一筆紀錄一行
    func lines() -> [DatasetLine] {
        let snapshot = snapshot.sortedByKey()
        return [
            snapshot.categories.map { DatasetLine(category: $0) },
            snapshot.paymentMethods.map { DatasetLine($0) },
            snapshot.orderSources.map { DatasetLine($0) },
            snapshot.reconciliationStatuses.map { DatasetLine(reconciliationStatus: $0) },
            snapshot.feeItems.map { DatasetLine($0) },
            snapshot.campaigns.map { DatasetLine($0) },
            snapshot.reminderLinks.map { DatasetLine($0) },
            snapshot.orders.map { DatasetLine($0) },
        ].flatMap { $0 }
    }

    /// 依幣別合計訂單
    ///
    /// - Returns: 依幣別代碼排序的合計
    func controlTotals() -> [LedgerDatasetReport.CurrencyTotal] {
        Dictionary(grouping: snapshot.orders, by: \.currency)
            .sorted { lhs, rhs in
                lhs.key.precedesInUTF8(rhs.key)
            }
            .map { currency, orders in
                LedgerDatasetReport.CurrencyTotal(
                    currency: currency,
                    orderCount: orders.count,
                    chargedAmount: CanonicalDecimal(
                        orders.reduce(0) { total, order in
                            total + order.chargedAmount
                        }
                    ),
                    itemCost: CanonicalDecimal(
                        orders.reduce(0) { total, order in
                            total + order.itemCost
                        }
                    )
                )
            }
    }
}

// MARK: - Private Method

private extension LedgerDatasetChecksum {

    /// 計算多行的 checksum，每一行都以換行結尾；沒有任何一行時是空內容的雜湊
    ///
    /// - Parameter lines: 依序的每一行
    /// - Returns: SHA-256，小寫十六進位
    func checksum(of lines: [DatasetLine]) -> String {
        Data(lines.map { "\($0.text)\n" }.joined().utf8).sha256
    }
}
