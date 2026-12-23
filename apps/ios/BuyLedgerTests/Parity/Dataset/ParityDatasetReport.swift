//
//  ParityDatasetReport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 對照檔內的 checksum 結果，屬性名稱就是對照檔的欄位名稱
struct ParityDatasetReport: Codable {

    // MARK: - Properties

    /// 資料集的每一行，不含換行
    var serialization: [String]

    /// 整個帳本的 checksum
    var checksum: String

    /// 每一種紀錄的筆數與 checksum，沒有紀錄的種類也列出
    var entities: [Entity]

    /// 每一筆紀錄的雜湊
    var records: [Record]

    /// 依幣別的筆數與金額合計，不影響 checksum
    var controlTotals: [CurrencyTotal]
}

// MARK: - Init

extension ParityDatasetReport {

    /// 由 App 算出的結果與資料集的每一行組成，寫在 extension 才能保留合成的 memberwise init
    ///
    /// - Parameters:
    ///   - report: App 算出的結果
    ///   - lines: 同一份帳本的資料集
    init(_ report: LedgerDatasetReport, lines: [DatasetLine]) {
        self.init(
            serialization: lines.map(\.text),
            checksum: report.checksum,
            entities: report.entities.map {
                Entity(entity: $0.entity, recordCount: $0.recordCount, checksum: $0.checksum)
            },
            records: report.records.map {
                Record(entity: $0.entity, key: $0.key, sha256: $0.sha256)
            },
            controlTotals: report.controlTotals.map {
                CurrencyTotal(
                    currency: $0.currency,
                    orderCount: $0.orderCount,
                    chargedAmount: $0.chargedAmount,
                    itemCost: $0.itemCost
                )
            }
        )
    }
}

// MARK: - Nested Types

extension ParityDatasetReport {

    /// 一種紀錄的筆數與 checksum
    struct Entity: Codable {

        /// 紀錄種類
        var entity: DatasetEntity

        /// 筆數
        var recordCount: Int

        /// 這種紀錄的 checksum
        var checksum: String
    }

    /// 一筆紀錄的雜湊
    struct Record: Codable {

        /// 紀錄種類
        var entity: DatasetEntity

        /// 見 `DatasetLine.key`
        var key: String

        /// 這一行的 SHA-256，不含換行
        var sha256: String
    }

    /// 一種幣別的訂單筆數與金額合計
    struct CurrencyTotal: Codable {

        /// 幣別代碼
        var currency: String

        /// 訂單筆數
        var orderCount: Int

        /// 收款金額的合計
        var chargedAmount: CanonicalDecimal

        /// 商品成本的合計
        var itemCost: CanonicalDecimal
    }
}
