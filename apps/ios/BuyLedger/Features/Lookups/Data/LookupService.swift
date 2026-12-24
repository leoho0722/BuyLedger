//
//  LookupService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import ComposableArchitecture
import Foundation

/// 五種主檔與訂單來源設定，以及引用訂單的操作入口；正式實作在 `liveValue`、Preview 在 `previewValue`、測試預設值在 `testValue`
struct LookupService: Sendable {

    // MARK: - Properties

    /// 單次讀出完整主檔目錄，某個種類讀取失敗時記在回傳值內，不丟錯
    ///
    /// - Returns: 目錄與讀取失敗的種類，失敗種類在目錄內為空清單
    var fetchCatalog: FetchCatalog

    /// 新增主檔，付款方式同名時覆寫旗標
    ///
    /// - Parameters:
    ///   - kind: 要新增的主檔種類
    ///   - addition: 名稱與付款方式旗標
    /// - Returns: 同一筆交易結尾讀出的完整目錄
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    var addItem: AddItem

    /// 刪除指定名稱的主檔，不存在時保留原資料；刪除付款方式時一併從所有訂單來源的接受清單移除，刪除訂單來源時設定隨記錄刪除，既有訂單保留原本的值
    ///
    /// - Parameters:
    ///   - kind: 要刪除的主檔種類
    ///   - name: 要刪除的名稱
    /// - Returns: 同一筆交易結尾讀出的完整目錄
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    var removeItem: RemoveItem

    /// 在同一次寫入內改名名稱主檔與引用訂單，任一步失敗就全部不套用；訂單來源與付款方式不經此入口
    ///
    /// - Parameters:
    ///   - kind: 要改名的主檔種類
    ///   - rename: 原名稱與尚未去除前後空白的新名稱
    /// - Returns: 同一筆交易結尾讀出的完整目錄；新名稱空白或與原名稱相同而沒有寫入時為 `nil`
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    var renameItem: RenameItem

    /// 計算目前使用指定付款方式的訂單筆數
    ///
    /// - Parameter paymentMethod: 要查詢的付款方式名稱
    /// - Returns: 資料庫內符合名稱的訂單筆數
    /// - Throws: 讀取失敗時丟出 `PersistenceError.fetchFailed(underlying:)`
    var countOrders: CountOrders

    /// 在同一次寫入內編輯付款方式，並重算當下引用原名稱的訂單，任一步失敗就全部不套用
    ///
    /// - Parameters:
    ///   - originalName: 原付款方式名稱
    ///   - newName: 尚未去除前後空白的新名稱
    ///   - flags: 要覆寫的付款方式旗標
    /// - Returns: 寫回的訂單 (不包含照片) 與同一筆交易結尾讀出的完整目錄；新名稱空白而沒有寫入時為 `nil`
    /// - Throws: 查詢、訂單轉換、讀取完整目錄或儲存失敗時丟出 `PersistenceError`
    var applyPaymentMethodEdit: ApplyPaymentMethodEdit

    /// 新增費用項目，值不合法或名稱已存在時被拒絕且不寫入
    ///
    /// - Parameter feeItem: 要新增的費用項目
    /// - Returns: 寫入成功時帶同一筆交易結尾讀出的完整目錄，被業務規則拒絕時帶原因
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    var addFeeItem: AddFeeItem

    /// 刪除指定名稱的費用項目並從所有訂單來源設定移除引用，既有訂單保留該筆費用，不存在時保留原資料
    ///
    /// - Parameter name: 要刪除的費用項目名稱
    /// - Returns: 同一筆交易結尾讀出的完整目錄
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    var removeFeeItem: RemoveFeeItem

    /// 以一筆寫入更新費用項目的名稱與設定
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的費用項目名稱
    ///   - edited: 編輯後的費用項目
    ///   - onCollision: 新名稱與另一個費用項目撞名時的處理方式
    /// - Returns: 寫入成功時帶同一筆交易結尾讀出的完整目錄與費用清單被改寫的訂單 (不含照片)，
    ///   被業務規則拒絕時帶原因
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    /// - Note: 名稱不變時，被訂單來源設定引用的費用項目不能改計算方式
    /// - Note: 名稱改變時就地改名，並連動改寫訂單來源設定的引用與訂單的費用清單 (同一張訂單出現同名費用時合成)
    /// - Note: 新名稱與另一個費用項目撞名時依 `onCollision` 拒絕或合併
    var updateFeeItem: UpdateFeeItem

    /// 以一筆寫入更新訂單來源的名稱與整份設定
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的訂單來源名稱
    ///   - edited: 編輯後的訂單來源與整份設定
    ///   - onCollision: 新名稱與另一個訂單來源撞名時的處理方式
    /// - Returns: 寫入成功時帶同一筆交易結尾讀出的完整目錄，被業務規則拒絕時帶原因
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    /// - Note: 空白名稱或設定不合法時拒絕
    /// - Note: 名稱改變時就地改名並保留設定，訂單的訂單來源改引用新名稱
    /// - Note: 新名稱與另一個訂單來源撞名時依 `onCollision` 拒絕或合併，合併時被改名那筆的設定取送出的值
    var updateOrderSource: UpdateOrderSource

    /// 選擇器新增付款方式的單一寫入：新增付款方式主檔 (名稱已存在時不改旗標)、加入訂單來源的接受清單，訂單來源記錄已刪除時一併重建
    ///
    /// - Parameters:
    ///   - orderSourceName: 要加入接受清單的訂單來源名稱
    ///   - addition: 付款方式名稱與新付款方式的旗標
    /// - Returns: 同一筆交易結尾讀出的完整目錄
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    var addAcceptedPaymentMethod: AddAcceptedPaymentMethod
}

// MARK: - Nested Types

extension LookupService {

    /// `fetchCatalog` 的函式型別
    typealias FetchCatalog = @Sendable () async -> LookupCatalogReadResult

    /// `addItem` 的函式型別
    typealias AddItem = @Sendable (
        _ kind: LookupKind,
        _ addition: LookupItemAddition
    ) async throws(PersistenceError) -> LookupCatalog

    /// `removeItem` 的函式型別
    typealias RemoveItem = @Sendable (
        _ kind: LookupKind,
        _ name: String
    ) async throws(PersistenceError) -> LookupCatalog

    /// `renameItem` 的函式型別，只接受名稱主檔
    typealias RenameItem = @Sendable (
        _ kind: LookupManagedKind,
        _ rename: LookupItemRename
    ) async throws(PersistenceError) -> LookupCatalog?

    /// `countOrders` 的函式型別
    typealias CountOrders = @Sendable (
        _ paymentMethod: String
    ) async throws(PersistenceError) -> Int

    /// `applyPaymentMethodEdit` 的函式型別
    typealias ApplyPaymentMethodEdit = @Sendable (
        _ originalName: String,
        _ newName: String,
        _ flags: PaymentMethodFlags
    ) async throws(PersistenceError) -> PaymentMethodEditResult?

    /// `addFeeItem` 的函式型別
    typealias AddFeeItem = @Sendable (
        _ feeItem: FeeItemInfo
    ) async throws(PersistenceError) -> FeeItemWriteOutcome

    /// `removeFeeItem` 的函式型別
    typealias RemoveFeeItem = @Sendable (
        _ name: String
    ) async throws(PersistenceError) -> LookupCatalog

    /// `updateFeeItem` 的函式型別
    typealias UpdateFeeItem = @Sendable (
        _ originalName: String,
        _ edited: FeeItemInfo,
        _ onCollision: FeeItemCollisionPolicy
    ) async throws(PersistenceError) -> FeeItemWriteOutcome

    /// `updateOrderSource` 的函式型別
    typealias UpdateOrderSource = @Sendable (
        _ originalName: String,
        _ edited: OrderSourceInfo,
        _ onCollision: OrderSourceCollisionPolicy
    ) async throws(PersistenceError) -> OrderSourceWriteOutcome

    /// `addAcceptedPaymentMethod` 的函式型別
    typealias AddAcceptedPaymentMethod = @Sendable (
        _ orderSourceName: String,
        _ addition: LookupItemAddition
    ) async throws(PersistenceError) -> LookupCatalog
}

// MARK: - DependencyKey

extension LookupService: DependencyKey {

    /// 正式 App 讀寫主要來源的資料庫；寫入共用資料庫時，由寫入器的掛勾在 SwiftData 重做
    ///
    /// - Note: 必須是 computed property，測試才能用 `withDependencies` 換掉資料庫相依
    static var liveValue: Self {
        @Dependency(\.buyLedgerDatabase) var database
        @Dependency(\.sharedEnvironment) var environment
        @Dependency(\.ledgerMirroring) var mirroring
        guard let environment, let mirroring else {
            // 只讀寫 SwiftData 時，寫入會在下次對齊時被共用資料庫的內容取代
            fatalError(
                "sharedEnvironment and ledgerMirroring must be injected "
                    + "before LookupService.liveValue is used."
            )
        }
        return LookupMirror(
            database: database,
            environment: environment,
            mirroring: mirroring
        ).service
    }

    #if DEBUG

    /// Preview 使用各 Service 共用、只存在記憶體的資料庫執行主檔操作
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "LookupService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        @Dependency(\.buyLedgerDatabase) var database
        return .swiftData(database: database)
    }

    #endif

    /// 每個操作都必須由測試明確覆寫，未覆寫的呼叫會回報失敗
    static var testValue: Self {
        let emptyFeeItemWrite = FeeItemWriteOutcome.written(
            FeeItemWriteResult(catalog: LookupCatalog(), affectedOrders: [])
        )
        return Self(
            fetchCatalog: unimplemented(
                "LookupService.fetchCatalog",
                placeholder: LookupCatalogReadResult(catalog: LookupCatalog(), failedKinds: [])
            ),
            addItem: unimplemented("LookupService.addItem", placeholder: LookupCatalog()),
            removeItem: unimplemented("LookupService.removeItem", placeholder: LookupCatalog()),
            renameItem: unimplemented("LookupService.renameItem", placeholder: nil),
            countOrders: unimplemented("LookupService.countOrders", placeholder: 0),
            applyPaymentMethodEdit: unimplemented(
                "LookupService.applyPaymentMethodEdit",
                placeholder: nil
            ),
            addFeeItem: unimplemented("LookupService.addFeeItem", placeholder: emptyFeeItemWrite),
            removeFeeItem: unimplemented(
                "LookupService.removeFeeItem",
                placeholder: LookupCatalog()
            ),
            updateFeeItem: unimplemented(
                "LookupService.updateFeeItem",
                placeholder: emptyFeeItemWrite
            ),
            updateOrderSource: unimplemented(
                "LookupService.updateOrderSource",
                placeholder: .written(LookupCatalog())
            ),
            addAcceptedPaymentMethod: unimplemented(
                "LookupService.addAcceptedPaymentMethod",
                placeholder: LookupCatalog()
            )
        )
    }
}

// MARK: - Internal Method

extension LookupService {

    /// 只讀寫 SwiftData 的主檔操作
    ///
    /// - Parameter database: 要讀寫的資料庫
    /// - Returns: 主檔 Service
    static func swiftData(database: any BuyLedgerDatabaseProtocol) -> Self {
        Self(
            fetchCatalog: {
                await database.read {
                    LookupCatalogRecords.readCatalog(in: $0)
                }
            },
            addItem: { kind, addition throws(PersistenceError) in
                try await database.write { context throws(PersistenceError) in
                    try LookupCatalogRecords.addItem(kind, addition: addition, in: context)
                    return try LookupCatalogRecords.completeCatalog(in: context)
                }
            },
            removeItem: { kind, name throws(PersistenceError) in
                try await database.write { context throws(PersistenceError) in
                    try LookupCatalogRecords.removeItem(kind, name: name, in: context)
                    return try LookupCatalogRecords.completeCatalog(in: context)
                }
            },
            renameItem: { kind, rename throws(PersistenceError) in
                guard let newName = rename.normalizedNewName else {
                    return nil
                }
                return try await database.write { context throws(PersistenceError) in
                    try LookupCatalogRecords.renameItem(
                        kind,
                        from: rename.oldName,
                        to: newName,
                        in: context
                    )
                    return try LookupCatalogRecords.completeCatalog(in: context)
                }
            },
            countOrders: { paymentMethod throws(PersistenceError) in
                try await database.read { context throws(PersistenceError) in
                    try PaymentMethodRecords.countOrders(paymentMethod: paymentMethod, in: context)
                }
            },
            applyPaymentMethodEdit: { originalName, newName, flags throws(PersistenceError) in
                let trimmedName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedName.isEmpty else {
                    return nil
                }
                return try await database.write { context throws(PersistenceError) in
                    let affectedOrders = try PaymentMethodRecords.applyPaymentMethodEdit(
                        from: originalName,
                        to: trimmedName,
                        flags: flags,
                        in: context
                    )
                    let catalog = try LookupCatalogRecords.completeCatalog(in: context)
                    return PaymentMethodEditResult(catalog: catalog, affectedOrders: affectedOrders)
                }
            },
            addFeeItem: { feeItem throws(PersistenceError) in
                try await Self.writeValidFeeItem(feeItem) { normalized throws(PersistenceError) in
                    try await database.write { context throws(PersistenceError) in
                        try FeeItemRecords.addFeeItem(normalized, in: context)
                    }
                }
            },
            removeFeeItem: { name throws(PersistenceError) in
                try await database.write { context throws(PersistenceError) in
                    try FeeItemRecords.removeFeeItem(named: name, in: context)
                    return try LookupCatalogRecords.completeCatalog(in: context)
                }
            },
            updateFeeItem: { originalName, edited, onCollision throws(PersistenceError) in
                try await Self.writeValidFeeItem(edited) { normalized throws(PersistenceError) in
                    try await database.write { context throws(PersistenceError) in
                        try FeeItemRecords.updateFeeItem(
                            originalName: originalName,
                            edited: normalized,
                            onCollision: onCollision,
                            in: context
                        )
                    }
                }
            },
            updateOrderSource: { originalName, edited, onCollision throws(PersistenceError) in
                let name = edited.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else {
                    return .rejected(.emptyName)
                }
                let normalized = OrderSourceInfo(
                    name: name,
                    fees: edited.fees,
                    acceptedPaymentMethods: edited.acceptedPaymentMethods
                )
                return try await database.write { context throws(PersistenceError) in
                    try OrderSourceRecords.updateOrderSource(
                        originalName: originalName,
                        edited: normalized,
                        onCollision: onCollision,
                        in: context
                    )
                }
            },
            addAcceptedPaymentMethod: { orderSourceName, addition throws(PersistenceError) in
                try await database.write { context throws(PersistenceError) in
                    try PaymentMethodRecords.addPaymentMethodKeepingExisting(
                        rawName: addition.name,
                        flags: addition.flags,
                        in: context
                    )
                    try OrderSourceRecords.addAcceptedPaymentMethod(
                        addition.name,
                        toOrderSource: orderSourceName,
                        in: context
                    )
                    return try LookupCatalogRecords.completeCatalog(in: context)
                }
            }
        )
    }
}

// MARK: - Private Method

private extension LookupService {

    /// 正規化費用項目並檢查值是否合法，合法才交給 `write` 寫入
    ///
    /// - Parameters:
    ///   - feeItem: 要寫入的費用項目
    ///   - write: 以正規化後的費用項目執行寫入的操作
    /// - Returns: 值不合法時為被拒絕的原因，不呼叫 `write`；合法時為 `write` 的結果
    /// - Throws: `write` 丟出的 `PersistenceError`
    static func writeValidFeeItem(
        _ feeItem: FeeItemInfo,
        using write: (FeeItemInfo) async throws(PersistenceError) -> FeeItemWriteOutcome
    ) async throws(PersistenceError) -> FeeItemWriteOutcome {
        let normalized = FeeItemInfo(
            name: feeItem.name.trimmingCharacters(in: .whitespacesAndNewlines),
            calculation: feeItem.calculation,
            rateBase: feeItem.rateBase,
            rounding: feeItem.rounding,
            defaultValue: feeItem.defaultValue,
            appliesToNewOrders: feeItem.appliesToNewOrders
        )
        if let violation = FeeItemRules.violation(of: normalized) {
            return .rejected(.invalidValue(violation))
        }
        return try await write(normalized)
    }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供 Feature 以 `@Dependency(\.lookupService)` 取得的主檔 Service
    var lookupService: LookupService {
        get { self[LookupService.self] }
        set { self[LookupService.self] = newValue }
    }
}
