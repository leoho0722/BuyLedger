//
//  RepositoryResult+Domain.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

// MARK: - Init

extension RepositoryResult {

    /// 由費用項目的寫入結果轉換
    ///
    /// - Parameter outcome: 寫入結果
    init(_ outcome: FeeItemWriteOutcome) {
        switch outcome {
        case .written(let result):
            self = .catalogAndOrders(
                content: Catalog(result.catalog),
                affectedOrders: Self.affectedOrderLines(result.affectedOrders)
            )

        case .rejected(.nameAlreadyUsed):
            self = .rejected(reason: .nameAlreadyUsed, names: [])

        case .rejected(.calculationLocked(let orderSources)):
            self = .rejected(reason: .calculationLocked, names: orderSources)

        case .rejected(.invalidValue(.emptyName)):
            self = .rejected(reason: .emptyName, names: [])

        case .rejected(.invalidValue(.rateOutOfRange)):
            self = .rejected(reason: .rateOutOfRange, names: [])

        case .rejected(.invalidValue(.negativeFixedAmount)):
            self = .rejected(reason: .negativeFixedAmount, names: [])
        }
    }

    /// 由訂單來源的寫入結果轉換
    ///
    /// - Parameter outcome: 寫入結果
    init(_ outcome: OrderSourceWriteOutcome) {
        switch outcome {
        case .written(let catalog):
            self = .catalog(content: Catalog(catalog))

        case .rejected(.emptyName):
            self = .rejected(reason: .emptyName, names: [])

        case .rejected(.nameAlreadyUsed):
            self = .rejected(reason: .nameAlreadyUsed, names: [])

        case .rejected(.invalidConfiguration(let violation)):
            self.init(violation)
        }
    }

    /// 由付款方式的修改結果轉換
    ///
    /// - Parameter result: 修改結果；名稱是空的而沒有寫入時為 `nil`
    init(_ result: PaymentMethodEditResult?) {
        guard let result else {
            self = .unchanged
            return
        }
        self = .catalogAndOrders(
            content: Catalog(result.catalog),
            affectedOrders: Self.affectedOrderLines(result.affectedOrders)
        )
    }
}

extension RepositoryResult.Catalog {

    /// 由 App 的主檔轉換，保留每個清單的順序
    ///
    /// - Parameter catalog: 主檔
    init(_ catalog: LookupCatalog) {
        self.init(
            categories: catalog.categories,
            paymentMethods: catalog.paymentMethods.map {
                DatasetLine(ParityDataset.PaymentMethod($0).record).text
            },
            orderSources: catalog.orderSourceInfos.map {
                DatasetLine(ParityDataset.OrderSource($0).record).text
            },
            reconciliationStatuses: catalog.reconciliationStatuses,
            feeItems: catalog.feeItems.map {
                DatasetLine(ParityDataset.FeeItem($0).record).text
            }
        )
    }
}

// MARK: - Private Method

private extension RepositoryResult {

    /// 由訂單來源違反的規則轉換
    ///
    /// - Parameter violation: 違反的規則
    init(_ violation: OrderSourceConfigurationViolation) {
        switch violation {
        case .feeItemOnSourceAndPaymentMethod(let name):
            self = .rejected(reason: .feeItemOnSourceAndPaymentMethod, names: [name])

        case .duplicateFeeItem(let name):
            self = .rejected(reason: .duplicateFeeItem, names: [name])

        case .duplicateAcceptedPaymentMethod(let name):
            self = .rejected(reason: .duplicateAcceptedPaymentMethod, names: [name])

        case .unknownFeeItem(let name):
            self = .rejected(reason: .unknownFeeItem, names: [name])

        case .unknownPaymentMethod(let name):
            self = .rejected(reason: .unknownPaymentMethod, names: [name])

        case .invalidValue(let name):
            self = .rejected(reason: .invalidValue, names: [name])
        }
    }

    /// 改到的訂單，依編號排序；資料庫沒有保證讀出的順序
    ///
    /// - Parameter orders: 改到的訂單
    /// - Returns: 每筆訂單一行
    static func affectedOrderLines(_ orders: [LedgerOrder]) -> [String] {
        orders
            .sorted { $0.id.utf8.lexicographicallyPrecedes($1.id.utf8) }
            .map { DatasetLine(OrderRecord(order: $0)).text }
    }
}
