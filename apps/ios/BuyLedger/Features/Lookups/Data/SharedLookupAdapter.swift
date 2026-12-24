//
//  SharedLookupAdapter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation

/// 以共用資料庫執行 `LookupService` 的操作
struct SharedLookupAdapter: Sendable {

    // MARK: - Properties

    /// 共用模組的主檔讀寫
    private let ledger: KotlinReference<SharedData.LookupLedger>

    /// 兩邊型別的轉換
    private let converter = SharedLookupConverter()

    /// 執行寫入的方式
    private let writeRunner: SharedWriteRunner

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameters:
    ///   - environment: 共用模組的物件
    ///   - onUnreadableResult: 已經寫入，卻讀不懂結果時執行
    init(
        environment: KotlinReference<SharedEnvironment>,
        onUnreadableResult: @escaping @Sendable () async -> Void
    ) {
        ledger = KotlinReference(environment.object.lookupLedger())
        writeRunner = SharedWriteRunner(onUnreadableResult: onUnreadableResult)
    }
}

// MARK: - Nested Types

private extension SharedLookupAdapter {

    /// 一次寫入在共用模組成功執行的結果
    enum WriteResult {

        /// 已寫入
        ///
        /// - Parameters:
        ///   - catalog: 寫入後的完整目錄
        ///   - affectedOrders: 跟著改寫的訂單，不含照片
        case written(catalog: LookupCatalog, affectedOrders: [LedgerOrder])

        /// 名稱是空白或沒有改變，沒有寫入
        case unchanged

        /// 被業務規則拒絕，沒有寫入
        ///
        /// - Parameter rejection: 被拒絕的原因
        case rejected(SharedLookupRejection)
    }
}

// MARK: - Computed Properties

extension SharedLookupAdapter {

    /// 讀寫共用資料庫的主檔 Service
    var service: LookupService {
        LookupService(
            fetchCatalog: fetchCatalog,
            addItem: { kind, addition throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await addItem(kind, addition)
                }
            },
            removeItem: { kind, name throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await removeItem(kind, name)
                }
            },
            renameItem: { kind, rename throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await renameItem(kind, rename)
                }
            },
            countOrders: countOrders,
            applyPaymentMethodEdit: { originalName, newName, flags throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await applyPaymentMethodEdit(
                        originalName: originalName,
                        newName: newName,
                        flags: flags
                    )
                }
            },
            addFeeItem: { feeItem throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await addFeeItem(feeItem)
                }
            },
            removeFeeItem: { name throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await removeFeeItem(name)
                }
            },
            updateFeeItem: { originalName, edited, onCollision throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await updateFeeItem(
                        originalName: originalName,
                        edited: edited,
                        onCollision: onCollision
                    )
                }
            },
            updateOrderSource: { originalName, edited, onCollision throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await updateOrderSource(
                        originalName: originalName,
                        edited: edited,
                        onCollision: onCollision
                    )
                }
            },
            addAcceptedPaymentMethod: { orderSourceName, addition throws(PersistenceError) in
                try await writeRunner.run { () async throws(PersistenceError) in
                    try await addAcceptedPaymentMethod(
                        orderSourceName: orderSourceName,
                        addition: addition
                    )
                }
            }
        )
    }
}

private extension SharedLookupAdapter {

    /// 共用模組回報了這個操作不應該有的結果
    var unexpectedResult: PersistenceError {
        .saveFailed(underlying: SharedLedgerError.failed(diagnosticCode: "unexpectedResult"))
    }
}

// MARK: - Private Method

private extension SharedLookupAdapter {

    /// 讀取完整目錄，順序和 SwiftData 相同
    ///
    /// - Returns: 目錄與讀取失敗的種類，失敗的種類在目錄內是空清單
    func fetchCatalog() async -> LookupCatalogReadResult {
        do throws(SharedLedgerError) {
            let read = try await SharedLedgerError.mapCall {
                try await ledger.object.fetchCatalog()
            }
            return converter.decode(read)
        } catch {
            return LookupCatalogReadResult(
                catalog: LookupCatalog(),
                failedKinds: Set(LookupCatalogKind.allCases)
            )
        }
    }

    /// 新增主檔，付款方式同名時覆寫旗標
    ///
    /// - Parameters:
    ///   - kind: 要新增的主檔種類
    ///   - addition: 名稱與付款方式旗標
    /// - Returns: 寫入後的完整目錄
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func addItem(
        _ kind: LookupKind,
        _ addition: LookupItemAddition
    ) async throws(PersistenceError) -> LookupCatalog {
        try await writeReturningCatalog {
            try await ledger.object.addItem(
                kind: converter.convert(kind),
                name: addition.name,
                isCardless: addition.flags.isCardless,
                isBankTransfer: addition.flags.isBankTransfer
            )
        }
    }

    /// 刪除指定名稱的主檔
    ///
    /// - Parameters:
    ///   - kind: 要刪除的主檔種類
    ///   - name: 要刪除的名稱
    /// - Returns: 寫入後的完整目錄
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func removeItem(
        _ kind: LookupKind,
        _ name: String
    ) async throws(PersistenceError) -> LookupCatalog {
        try await writeReturningCatalog {
            try await ledger.object.removeItem(kind: converter.convert(kind), name: name)
        }
    }

    /// 改名名稱主檔與引用它的訂單
    ///
    /// - Parameters:
    ///   - kind: 要改名的主檔種類
    ///   - rename: 原名稱與新名稱
    /// - Returns: 寫入後的完整目錄，沒有寫入時為 `nil`
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func renameItem(
        _ kind: LookupManagedKind,
        _ rename: LookupItemRename
    ) async throws(PersistenceError) -> LookupCatalog? {
        let result = try await write {
            try await ledger.object.renameItem(
                kind: converter.convert(kind),
                oldName: rename.oldName,
                newName: rename.newName
            )
        }
        switch result {
        case .written(let catalog, _):
            return catalog

        case .unchanged:
            return nil

        case .rejected:
            throw unexpectedResult
        }
    }

    /// 計算使用指定付款方式的訂單數
    ///
    /// - Parameter paymentMethod: 付款方式名稱
    /// - Returns: 訂單數
    /// - Throws: 讀取失敗時丟出 `.fetchFailed(underlying: SharedLedgerError)`
    func countOrders(paymentMethod: String) async throws(PersistenceError) -> Int {
        do throws(SharedLedgerError) {
            let result = try await SharedLedgerError.mapCall {
                try await ledger.object.countOrders(paymentMethod: paymentMethod)
            }
            switch result.sealedType() {
            case .counted(let result):
                return Int(result.value.count)

            case .failed(let result):
                throw SharedLedgerError(result.value.failure)
            }
        } catch {
            throw .fetchFailed(underlying: error)
        }
    }

    /// 編輯付款方式並重算引用它的訂單
    ///
    /// - Parameters:
    ///   - originalName: 原付款方式名稱
    ///   - newName: 新名稱
    ///   - flags: 要覆寫的付款方式旗標
    /// - Returns: 寫入後的完整目錄與改寫的訂單，沒有寫入時為 `nil`
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func applyPaymentMethodEdit(
        originalName: String,
        newName: String,
        flags: PaymentMethodFlags
    ) async throws(PersistenceError) -> PaymentMethodEditResult? {
        let result = try await write {
            try await ledger.object.applyPaymentMethodEdit(
                originalName: originalName,
                newName: newName,
                isCardless: flags.isCardless,
                isBankTransfer: flags.isBankTransfer
            )
        }
        switch result {
        case .written(let catalog, let affectedOrders):
            return PaymentMethodEditResult(catalog: catalog, affectedOrders: affectedOrders)

        case .unchanged:
            return nil

        case .rejected:
            throw unexpectedResult
        }
    }

    /// 新增費用項目
    ///
    /// - Parameter feeItem: 要新增的費用項目
    /// - Returns: 寫入的結果，或被拒絕的原因
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func addFeeItem(_ feeItem: FeeItemInfo) async throws(PersistenceError) -> FeeItemWriteOutcome {
        try await writeFeeItem {
            try await ledger.object.addFeeItem(feeItem: converter.convert(feeItem))
        }
    }

    /// 刪除費用項目並從訂單來源移除
    ///
    /// - Parameter name: 要刪除的費用項目名稱
    /// - Returns: 寫入後的完整目錄
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func removeFeeItem(_ name: String) async throws(PersistenceError) -> LookupCatalog {
        try await writeReturningCatalog {
            try await ledger.object.removeFeeItem(name: name)
        }
    }

    /// 更新費用項目的名稱與設定
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的名稱
    ///   - edited: 編輯後的費用項目
    ///   - onCollision: 新名稱與另一個費用項目撞名時的處理方式
    /// - Returns: 寫入的結果，或被拒絕的原因
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func updateFeeItem(
        originalName: String,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy
    ) async throws(PersistenceError) -> FeeItemWriteOutcome {
        try await writeFeeItem {
            try await ledger.object.updateFeeItem(
                originalName: originalName,
                edited: converter.convert(edited),
                onCollision: converter.convert(onCollision)
            )
        }
    }

    /// 更新訂單來源的名稱與整份設定
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的名稱
    ///   - edited: 編輯後的訂單來源
    ///   - onCollision: 新名稱與另一個訂單來源撞名時的處理方式
    /// - Returns: 寫入後的完整目錄，或被拒絕的原因
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func updateOrderSource(
        originalName: String,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy
    ) async throws(PersistenceError) -> OrderSourceWriteOutcome {
        let result = try await write {
            try await ledger.object.updateOrderSource(
                originalName: originalName,
                edited: converter.convert(edited),
                onCollision: converter.convert(onCollision)
            )
        }
        switch result {
        case .written(let catalog, _):
            return .written(catalog)

        case .unchanged:
            throw unexpectedResult

        case .rejected(let rejection):
            guard let rejection = rejection.orderSourceRejection else {
                throw unexpectedResult
            }
            return .rejected(rejection)
        }
    }

    /// 新增付款方式並加入訂單來源的接受清單
    ///
    /// - Parameters:
    ///   - orderSourceName: 訂單來源名稱
    ///   - addition: 付款方式名稱與旗標
    /// - Returns: 寫入後的完整目錄
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func addAcceptedPaymentMethod(
        orderSourceName: String,
        addition: LookupItemAddition
    ) async throws(PersistenceError) -> LookupCatalog {
        try await writeReturningCatalog {
            try await ledger.object.addAcceptedPaymentMethod(
                orderSourceName: orderSourceName,
                name: addition.name,
                isCardless: addition.flags.isCardless,
                isBankTransfer: addition.flags.isBankTransfer
            )
        }
    }

    /// 執行一次寫入
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Returns: 寫入的結果
    /// - Throws: 寫入失敗，或寫入後的內容讀不懂時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func write(
        _ operation: () async throws(any Error) -> any SharedData.CatalogWriteResult
    ) async throws(PersistenceError) -> WriteResult {
        do throws(SharedLedgerError) {
            switch try await SharedLedgerError.mapCall(operation).sealedType() {
            case .written(let result):
                let written = try converter.decode(result.value)
                return .written(
                    catalog: written.catalog,
                    affectedOrders: written.affectedOrders
                )

            case .unchanged:
                return .unchanged

            case .rejected(let result):
                return .rejected(
                    SharedLookupRejection(reason: result.value.reason, names: result.value.names)
                )

            case .failed(let result):
                throw SharedLedgerError(writing: result.value.failure)
            }
        } catch {
            throw .saveFailed(underlying: error)
        }
    }

    /// 執行一次不會被拒絕的寫入
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Returns: 寫入後的完整目錄
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func writeReturningCatalog(
        _ operation: () async throws(any Error) -> any SharedData.CatalogWriteResult
    ) async throws(PersistenceError) -> LookupCatalog {
        guard case .written(let catalog, _) = try await write(operation) else {
            throw unexpectedResult
        }
        return catalog
    }

    /// 執行一次費用項目的寫入
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Returns: 寫入的結果，或被拒絕的原因
    /// - Throws: 寫入失敗時丟出 `.saveFailed(underlying: SharedLedgerError)`
    func writeFeeItem(
        _ operation: () async throws(any Error) -> any SharedData.CatalogWriteResult
    ) async throws(PersistenceError) -> FeeItemWriteOutcome {
        switch try await write(operation) {
        case .written(let catalog, let affectedOrders):
            return .written(FeeItemWriteResult(catalog: catalog, affectedOrders: affectedOrders))

        case .unchanged:
            throw unexpectedResult

        case .rejected(let rejection):
            guard let rejection = rejection.feeItemRejection else {
                throw unexpectedResult
            }
            return .rejected(rejection)
        }
    }
}
