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
