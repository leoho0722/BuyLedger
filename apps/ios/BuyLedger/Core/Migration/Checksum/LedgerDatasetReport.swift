//
//  LedgerDatasetReport.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

/// 整個帳本的 checksum，以及找出哪幾筆不同所需要的內容
struct LedgerDatasetReport: Equatable, Sendable {

    // MARK: - Properties

    /// 整個帳本的 checksum
    var checksum: String

    /// 每一種紀錄的筆數與 checksum，沒有紀錄的種類也列出
    var entities: [Entity]

    /// 每一筆紀錄的雜湊
    var records: [Record]

    /// 依幣別的筆數與金額合計，不影響 checksum
    var controlTotals: [CurrencyTotal]
}

// MARK: - Nested Types

extension LedgerDatasetReport {

    /// 一種紀錄的筆數與 checksum
    struct Entity: Equatable, Sendable {

        /// 紀錄種類
        var entity: DatasetEntity

        /// 筆數
        var recordCount: Int

        /// 這種紀錄的 checksum
        var checksum: String
    }

    /// 一筆紀錄的雜湊
    struct Record: Equatable, Sendable {

        /// 紀錄種類
        var entity: DatasetEntity

        /// 見 `DatasetLine.key`
        var key: String

        /// 這一行的 SHA-256，不含換行
        var sha256: String
    }

    /// 一種幣別的訂單筆數與金額合計
    struct CurrencyTotal: Equatable, Sendable {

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
