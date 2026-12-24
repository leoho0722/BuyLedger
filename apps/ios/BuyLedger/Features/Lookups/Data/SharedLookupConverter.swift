//
//  SharedLookupConverter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

/// 在主檔的 App 型別與共用模組的型別之間轉換
struct SharedLookupConverter: Sendable {

}

// MARK: - Internal Method

extension SharedLookupConverter {

    /// 轉換完整目錄，不重新排序
    ///
    /// - Parameter catalog: 共用模組交出的目錄
    /// - Returns: 目錄
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
    func decode(_ catalog: SharedData.RawLookupCatalog) throws(SharedLedgerError) -> LookupCatalog {
        LookupCatalog(
            orderSourceInfos: try decodeOrderSources(of: catalog),
            categories: catalog.categories,
            paymentMethods: catalog.paymentMethods.map { SharedRecordDecoder().decode($0) },
            reconciliationStatuses: catalog.reconciliationStatuses,
            feeItems: try decodeFeeItems(of: catalog)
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

    /// 轉換讀取目錄的結果，不重新排序
    ///
    /// - Parameter read: 共用模組交出的讀取結果
    /// - Returns: 目錄與讀取失敗的種類；有讀不懂的值也算讀取失敗，失敗的種類在目錄內是空清單
    func decode(_ read: SharedData.RawCatalogRead) -> LookupCatalogReadResult {
        var failedKinds = Set(read.failures.map { convert($0.kind) })
        // 讀不懂的原因不往外傳，和 SwiftData 的讀取一樣只回報是哪一種主檔
        let orderSourceInfos = try? decodeOrderSources(of: read.catalog)
        if orderSourceInfos == nil {
            failedKinds.insert(.orderSource)
        }
        let feeItems = try? decodeFeeItems(of: read.catalog)
        if feeItems == nil {
            failedKinds.insert(.feeItem)
        }
        return LookupCatalogReadResult(
            catalog: LookupCatalog(
                orderSourceInfos: orderSourceInfos ?? [],
                categories: read.catalog.categories,
                paymentMethods: read.catalog.paymentMethods.map {
                    SharedRecordDecoder().decode($0)
                },
                reconciliationStatuses: read.catalog.reconciliationStatuses,
                feeItems: feeItems ?? []
            ),
            failedKinds: failedKinds
        )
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

    /// 轉換共用模組的主檔種類
    ///
    /// - Parameter kind: 共用模組的主檔種類
    /// - Returns: 主檔種類
    func decode(_ kind: SharedData.LedgerLookupKind) -> LookupKind {
        switch kind {
        case .ORDER_SOURCE:
            return .orderSource

        case .CATEGORY:
            return .category

        case .PAYMENT_METHOD:
            return .paymentMethod

        case .RECONCILIATION_STATUS:
            return .reconciliationStatus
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

    /// 轉換共用模組可以直接改名的主檔種類
    ///
    /// - Parameter kind: 共用模組的主檔種類
    /// - Returns: 主檔種類
    func decode(_ kind: SharedData.LedgerManagedLookupKind) -> LookupManagedKind {
        switch kind {
        case .CATEGORY:
            return .category

        case .RECONCILIATION_STATUS:
            return .reconciliationStatus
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

    /// 轉換共用模組對費用項目撞名的處理方式
    ///
    /// - Parameter policy: 共用模組的處理方式
    /// - Returns: 處理方式
    func decode(_ policy: SharedData.LedgerFeeItemCollision) -> FeeItemCollisionPolicy {
        switch policy {
        case .REFUSE:
            return .refuse

        case .MERGE_KEEPING_EXISTING:
            return .mergeKeepingExisting

        case .MERGE_USING_EDITED:
            return .mergeUsingEdited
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

    /// 轉換共用模組對訂單來源撞名的處理方式
    ///
    /// - Parameter policy: 共用模組的處理方式
    /// - Returns: 處理方式
    func decode(_ policy: SharedData.LedgerOrderSourceCollision) -> OrderSourceCollisionPolicy {
        switch policy {
        case .REFUSE:
            return .refuse

        case .MERGE:
            return .merge
        }
    }
}

// MARK: - Private Method

private extension SharedLookupConverter {

    /// 轉換目錄的訂單來源
    ///
    /// - Parameter catalog: 共用模組交出的目錄
    /// - Returns: 訂單來源，順序不變
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
    func decodeOrderSources(
        of catalog: SharedData.RawLookupCatalog
    ) throws(SharedLedgerError) -> [OrderSourceInfo] {
        try catalog.orderSources.map { source throws(SharedLedgerError) in
            try SharedRecordDecoder().decode(source)
        }
    }

    /// 轉換目錄的費用項目
    ///
    /// - Parameter catalog: 共用模組交出的目錄
    /// - Returns: 費用項目，順序不變
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
    func decodeFeeItems(
        of catalog: SharedData.RawLookupCatalog
    ) throws(SharedLedgerError) -> [FeeItemInfo] {
        try catalog.feeItems.map { item throws(SharedLedgerError) in
            try SharedRecordDecoder().decode(item)
        }
    }

    /// 轉換讀取失敗的種類
    ///
    /// - Parameter kind: 共用模組的主檔種類
    /// - Returns: 主檔種類
    func convert(_ kind: SharedData.LookupCatalogKind) -> LookupCatalogKind {
        switch kind {
        case .ORDER_SOURCE:
            return .orderSource

        case .CATEGORY:
            return .category

        case .PAYMENT_METHOD:
            return .paymentMethod

        case .RECONCILIATION_STATUS:
            return .reconciliationStatus

        case .FEE_ITEM:
            return .feeItem
        }
    }
}
