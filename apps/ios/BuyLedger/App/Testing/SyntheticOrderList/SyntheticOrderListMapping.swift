//
//  SyntheticOrderListMapping.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

#if DEBUG

/// 把共用模組的狀態對映成畫面的值，沿用對映過的列
@MainActor
struct SyntheticOrderListMapping {

    // MARK: - Properties

    /// 讀取金額，讀不懂的金額與狀態都由它記錄
    private let reader: SharedFieldReader

    /// 對映過的列
    private let rows = SharedRowCache<SyntheticOrderRow, SyntheticOrderRowValue>()

    // MARK: - Init

    /// 建立沒有任何列的對映
    ///
    /// - Parameter reader: 讀取金額並記錄讀不懂的欄位
    init(reader: SharedFieldReader) {
        self.reader = reader
    }
}

// MARK: - Internal Method

extension SyntheticOrderListMapping {

    /// 對映一個狀態，由宿主在狀態改變時呼叫一次
    ///
    /// - Parameter state: 共用模組目前的狀態
    /// - Returns: 畫面要顯示的值
    func makeViewState(from state: SyntheticOrderListState) -> SyntheticOrderListViewState {
        rows.prepare(for: state.generation)
        let sections = state.sections.map { section in
            SyntheticOrderSectionValue(
                section: section,
                rows: section.rows.map { rows.value(for: $0, makeValue: makeRow) }
            )
        }
        return SyntheticOrderListViewState(
            state: state,
            amount: reader.decimal(state.amount, field: "amount"),
            sections: sections
        )
    }
}

// MARK: - Private Method

private extension SyntheticOrderListMapping {

    /// 對映一列
    ///
    /// - Parameter row: 共用模組的列
    /// - Returns: 畫面的列
    func makeRow(_ row: SyntheticOrderRow) -> SyntheticOrderRowValue {
        SyntheticOrderRowValue(
            row: row,
            status: status(of: row),
            total: reader.decimal(row.total, field: "total"),
            profit: reader.decimal(row.profit, field: "profit")
        )
    }

    /// 讀取一列的訂單狀態，讀不懂時記錄
    ///
    /// - Parameter row: 共用模組的列
    /// - Returns: 訂單狀態；讀不懂時為 `nil`
    func status(of row: SyntheticOrderRow) -> OrderStatus? {
        guard let status = OrderStatus(rawValue: row.status) else {
            reader.reportUnreadable("status")
            return nil
        }
        return status
    }
}

#endif
