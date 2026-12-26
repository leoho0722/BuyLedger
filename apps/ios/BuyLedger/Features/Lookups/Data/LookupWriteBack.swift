//
//  LookupWriteBack.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData

/// 把共用資料庫提交的主檔寫入，在 SwiftData 重做一次
///
/// 只確認重做成功，寫入後的目錄不在這裡比較，由每日的比對與讀取探針檢查
struct LookupWriteBack: Sendable {

    // MARK: - Properties

    /// 只讀寫 SwiftData 的主檔 Service
    private let service: LookupService

    /// 兩邊型別的轉換
    private let converter = SharedLookupConverter()

    // MARK: - Init

    /// 以 SwiftData 的資料庫建立
    ///
    /// - Parameter database: 要寫入的資料庫
    init(database: any BuyLedgerDatabaseProtocol) {
        service = .swiftData(database: database)
    }
}

// MARK: - Nested Types

private extension LookupWriteBack {

    /// 在 SwiftData 執行一次寫入，回傳結果的代碼
    typealias Replay = () async throws(PersistenceError) -> String
}

// MARK: - Computed Properties

private extension LookupWriteBack {

    /// 已經寫入的結果代碼
    var succeeded: String { ReturnedContent().resultCode }

    /// SwiftData 沒有寫入的結果代碼；共用資料庫已經寫入，所以算不同
    var unchanged: String { "unchanged" }
}

// MARK: - Internal Method

extension LookupWriteBack {

    /// 重做一筆寫入
    ///
    /// - Parameter operation: 共用資料庫提交的寫入
    /// - Returns: 重做的結果；寫入的內容讀不懂時是 `.unknown`，這時 SwiftData 不變
    func replay(
        _ operation: any SharedData.LookupWriteBackOperation
    ) async -> MirroredWriteOutcome {
        let replay: Replay
        do throws(SharedLedgerError) {
            replay = try makeReplay(of: operation)
        } catch {
            return .unknown
        }
        return await MirroredWriteOutcome { () throws(PersistenceError) in
            ReturnedContent(resultCode: try await replay())
        }
    }
}

// MARK: - Private Method

private extension LookupWriteBack {

    /// 先把內容全部轉換好，才開始寫入 SwiftData
    ///
    /// - Parameter operation: 共用資料庫提交的寫入
    /// - Returns: 在 SwiftData 執行的寫入
    /// - Throws: 有讀不懂的值時丟出 `.failed(diagnosticCode:)`
    func makeReplay(
        of operation: any SharedData.LookupWriteBackOperation
    ) throws(SharedLedgerError) -> Replay {
        let sealedOperation: SharedData.LookupWriteBackOperation_SealedType = operation.sealedType()
        switch sealedOperation {
        case .addItem(let operation):
            let kind = converter.decode(operation.value.kind)
            let addition = LookupItemAddition(
                name: operation.value.itemName,
                flags: PaymentMethodFlags(
                    isCardless: operation.value.isCardless,
                    isBankTransfer: operation.value.isBankTransfer
                )
            )
            return { () throws(PersistenceError) in
                _ = try await service.addItem(kind, addition)
                return succeeded
            }

        case .removeItem(let operation):
            let kind = converter.decode(operation.value.kind)
            let name = operation.value.itemName
            return { () throws(PersistenceError) in
                _ = try await service.removeItem(kind, name)
                return succeeded
            }

        case .renameItem(let operation):
            let kind = converter.decode(operation.value.kind)
            let rename = LookupItemRename(
                oldName: operation.value.oldName,
                newName: operation.value.newName
            )
            return { () throws(PersistenceError) in
                try await service.renameItem(kind, rename) == nil ? unchanged : succeeded
            }

        case .applyPaymentMethodEdit(let operation):
            let originalName = operation.value.originalName
            let newName = operation.value.newName
            let flags = PaymentMethodFlags(
                isCardless: operation.value.isCardless,
                isBankTransfer: operation.value.isBankTransfer
            )
            return { () throws(PersistenceError) in
                let result = try await service.applyPaymentMethodEdit(originalName, newName, flags)
                return result == nil ? unchanged : succeeded
            }

        case .addFeeItem(let operation):
            let feeItem = try SharedRecordDecoder().decode(operation.value.feeItem)
            return { () throws(PersistenceError) in
                resultCode(of: try await service.addFeeItem(feeItem))
            }

        case .removeFeeItem(let operation):
            let name = operation.value.itemName
            return { () throws(PersistenceError) in
                _ = try await service.removeFeeItem(name)
                return succeeded
            }

        case .updateFeeItem(let operation):
            let originalName = operation.value.originalName
            let edited = try SharedRecordDecoder().decode(operation.value.edited)
            let onCollision = converter.decode(operation.value.onCollision)
            return { () throws(PersistenceError) in
                resultCode(of: try await service.updateFeeItem(originalName, edited, onCollision))
            }

        case .updateOrderSource(let operation):
            let originalName = operation.value.originalName
            let edited = try SharedRecordDecoder().decode(operation.value.edited)
            let onCollision = converter.decode(operation.value.onCollision)
            return { () throws(PersistenceError) in
                resultCode(
                    of: try await service.updateOrderSource(originalName, edited, onCollision)
                )
            }

        case .addAcceptedPaymentMethod(let operation):
            let orderSourceName = operation.value.orderSourceName
            let addition = LookupItemAddition(
                name: operation.value.paymentMethodName,
                flags: PaymentMethodFlags(
                    isCardless: operation.value.isCardless,
                    isBankTransfer: operation.value.isBankTransfer
                )
            )
            return { () throws(PersistenceError) in
                _ = try await service.addAcceptedPaymentMethod(orderSourceName, addition)
                return succeeded
            }
        }
    }

    /// 費用項目寫入的結果代碼
    ///
    /// - Parameter outcome: 寫入的結果，或被拒絕的原因
    /// - Returns: 結果的代碼，不含使用者取的名稱
    func resultCode(of outcome: FeeItemWriteOutcome) -> String {
        switch outcome {
        case .written:
            return succeeded

        case .rejected(let rejection):
            return "rejected.\(SharedLookupRejection(rejection).reason)"
        }
    }

    /// 訂單來源寫入的結果代碼
    ///
    /// - Parameter outcome: 寫入的結果，或被拒絕的原因
    /// - Returns: 結果的代碼，不含使用者取的名稱
    func resultCode(of outcome: OrderSourceWriteOutcome) -> String {
        switch outcome {
        case .written:
            return succeeded

        case .rejected(let rejection):
            return "rejected.\(SharedLookupRejection(rejection).reason)"
        }
    }
}
