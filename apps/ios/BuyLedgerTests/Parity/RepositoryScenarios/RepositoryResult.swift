//
//  RepositoryResult.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 對照檔內一次讀寫的回傳內容；訂單、開團與主檔以資料集的一行表示，訂單不含照片
enum RepositoryResult: Codable, Sendable {

    /// 寫入完成，沒有回傳內容
    case completed

    /// 訂單，保留回傳的順序
    ///
    /// - Parameter lines: 每筆訂單一行
    case orders(lines: [String])

    /// 一筆訂單的照片，保留回傳的順序
    ///
    /// - Parameter sha256: 每張照片的雜湊
    case photos(sha256: [String])

    /// 編號已存在，沒有寫入
    ///
    /// - Parameter id: 已存在的編號
    case identifierCollision(id: String)

    /// 開團，保留回傳的順序
    ///
    /// - Parameter lines: 每個開團一行
    case campaigns(lines: [String])

    /// 已刪除開團
    ///
    /// - Parameter eventIdentifiers: 它的行事曆事件識別碼，沒有提醒時是空陣列
    case campaignRemoved(eventIdentifiers: [String])

    /// 行事曆提醒，依開團識別碼排序
    ///
    /// - Parameter lines: 每個提醒一行
    case reminderLinks(lines: [String])

    /// 筆數
    ///
    /// - Parameter value: 筆數
    case count(value: Int)

    /// 完整的主檔
    ///
    /// - Parameter content: 主檔內容
    case catalog(content: Catalog)

    /// 新名稱是空的或沒有改變，沒有寫入
    case unchanged

    /// 主檔已寫入，並改到訂單
    ///
    /// - Parameters:
    ///   - content: 主檔內容
    ///   - affectedOrders: 改到的訂單，依編號排序；回傳的順序沒有意義
    case catalogAndOrders(content: Catalog, affectedOrders: [String])

    /// 違反規則，沒有寫入
    ///
    /// - Parameters:
    ///   - reason: 原因
    ///   - names: 造成違反的名稱
    case rejected(reason: RejectionReason, names: [String])

    // MARK: - Init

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

    /// 由訂單來源違反的規則轉換
    ///
    /// - Parameter violation: 違反的規則
    private init(_ violation: OrderSourceConfigurationViolation) {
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
}

// MARK: - Nested Types

extension RepositoryResult {

    /// 全部主檔，保留回傳的順序
    struct Catalog: Codable, Sendable {

        /// 商品類別的名稱
        var categories: [String]

        /// 付款方式，每個一行
        var paymentMethods: [String]

        /// 訂單來源，每個一行
        var orderSources: [String]

        /// 對帳狀態的名稱
        var reconciliationStatuses: [String]

        /// 費用項目，每個一行
        var feeItems: [String]

        /// 由 App 的主檔轉換，保留每個清單的順序
        ///
        /// - Parameter catalog: 主檔
        init(_ catalog: LookupCatalog) {
            categories = catalog.categories
            paymentMethods = catalog.paymentMethods.map {
                DatasetLine(LegacyPaymentMethod(ParityPaymentMethod($0).record)).text
            }
            orderSources = catalog.orderSourceInfos.map {
                DatasetLine(LegacyOrderSource(ParityOrderSource($0).record)).text
            }
            reconciliationStatuses = catalog.reconciliationStatuses
            feeItems = catalog.feeItems.map {
                DatasetLine(LegacyFeeItem(ParityFeeItem($0).record)).text
            }
        }
    }

    /// 違反的規則
    enum RejectionReason: String, Codable, Sendable {

        /// 名稱是空的
        case emptyName

        /// 名稱已被使用
        case nameAlreadyUsed

        /// 訂單來源正在使用，不能改變計算方式
        case calculationLocked

        /// 比例不在 0 到 1 之間
        case rateOutOfRange

        /// 固定金額是負數
        case negativeFixedAmount

        /// 同一個費用項目在訂單來源與付款方式都有
        case feeItemOnSourceAndPaymentMethod

        /// 費用項目重複
        case duplicateFeeItem

        /// 付款方式重複
        case duplicateAcceptedPaymentMethod

        /// 沒有這個費用項目
        case unknownFeeItem

        /// 沒有這個付款方式
        case unknownPaymentMethod

        /// 費用的數值超出範圍
        case invalidValue
    }
}

// MARK: - Private Method

private extension RepositoryResult {

    /// 改到的訂單，依編號排序；資料庫沒有保證讀出的順序
    ///
    /// - Parameter orders: 改到的訂單
    /// - Returns: 每筆訂單一行
    static func affectedOrderLines(_ orders: [LedgerOrder]) -> [String] {
        orders
            .sorted { $0.id.utf8.lexicographicallyPrecedes($1.id.utf8) }
            .map { DatasetLine(LegacyOrder(includingPhotoHashes: OrderRecord(order: $0))).text }
    }
}
