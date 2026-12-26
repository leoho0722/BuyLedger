//
//  SharedLookupConverter+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData

@testable import BuyLedger

// MARK: - Internal Method

extension SharedLookupConverter {

    /// 轉換完整目錄，不重新排序
    ///
    /// - Parameter catalog: 共用模組交出的目錄
    /// - Returns: 目錄
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
    func decode(_ catalog: SharedData.RawLookupCatalog) throws(SharedLedgerError) -> LookupCatalog {
        let decoder = SharedRecordDecoder()
        return LookupCatalog(
            orderSourceInfos: try catalog.orderSources.map { source throws(SharedLedgerError) in
                try decoder.decode(source)
            },
            categories: catalog.categories,
            paymentMethods: catalog.paymentMethods.map { decoder.decode($0) },
            reconciliationStatuses: catalog.reconciliationStatuses,
            feeItems: try catalog.feeItems.map { item throws(SharedLedgerError) in
                try decoder.decode(item)
            }
        )
    }

    /// 轉換寫入之後交回的內容
    ///
    /// - Parameter written: 共用模組交回的目錄與改寫的訂單
    /// - Returns: 完整目錄與改寫的訂單
    /// - Throws: 有讀不懂的值時丟出 `.committedWithUnreadableResult(diagnosticCode:)`，這時已經寫入
    func decode(
        _ written: SharedData.CatalogWriteResult.Written
    ) throws(SharedLedgerError) -> (catalog: LookupCatalog, affectedOrders: [LedgerOrder]) {
        do throws(SharedLedgerError) {
            let affectedOrders = try written.affectedOrders.map { order throws(SharedLedgerError) in
                try SharedRecordDecoder().decode(order)
            }
            return (try decode(written.catalog), affectedOrders)
        } catch {
            throw .committedWithUnreadableResult(diagnosticCode: error.resultCode)
        }
    }

    /// 組成交給共用模組的費用項目，經過的轉換和匯入相同
    ///
    /// - Parameter item: 費用項目
    /// - Returns: 交給共用模組的費用項目
    func convert(_ item: FeeItemInfo) -> SharedData.RawFeeItem {
        LegacyRecordConverter().convert(LegacyFeeItem(item))
    }

    /// 組成交給共用模組的訂單來源，經過的轉換和匯入相同
    ///
    /// - Parameter source: 訂單來源
    /// - Returns: 交給共用模組的訂單來源
    func convert(_ source: OrderSourceInfo) -> SharedData.RawOrderSource {
        LegacyRecordConverter().convert(LegacyOrderSource(source))
    }

    /// 轉換主檔種類
    ///
    /// - Parameter kind: 主檔種類
    /// - Returns: 共用模組的主檔種類
    func convert(_ kind: LookupKind) -> SharedData.LedgerLookupKind {
        switch kind {
        case .orderSource:
            return .ORDER_SOURCE

        case .category:
            return .CATEGORY

        case .paymentMethod:
            return .PAYMENT_METHOD

        case .reconciliationStatus:
            return .RECONCILIATION_STATUS
        }
    }

    /// 轉換可以直接改名的主檔種類
    ///
    /// - Parameter kind: 主檔種類
    /// - Returns: 共用模組的主檔種類
    func convert(_ kind: LookupManagedKind) -> SharedData.LedgerManagedLookupKind {
        switch kind {
        case .category:
            return .CATEGORY

        case .reconciliationStatus:
            return .RECONCILIATION_STATUS
        }
    }

    /// 轉換費用項目撞名時的處理方式
    ///
    /// - Parameter policy: 處理方式
    /// - Returns: 共用模組的處理方式
    func convert(_ policy: FeeItemCollisionPolicy) -> SharedData.LedgerFeeItemCollision {
        switch policy {
        case .refuse:
            return .REFUSE

        case .mergeKeepingExisting:
            return .MERGE_KEEPING_EXISTING

        case .mergeUsingEdited:
            return .MERGE_USING_EDITED
        }
    }

    /// 轉換訂單來源撞名時的處理方式
    ///
    /// - Parameter policy: 處理方式
    /// - Returns: 共用模組的處理方式
    func convert(_ policy: OrderSourceCollisionPolicy) -> SharedData.LedgerOrderSourceCollision {
        switch policy {
        case .refuse:
            return .REFUSE

        case .merge:
            return .MERGE
        }
    }
}
