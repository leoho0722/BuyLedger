//
//  LookupService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/16.
//

import ComposableArchitecture
import Foundation

/// 四種主檔與引用訂單的操作入口；
/// 正式實作在 `liveValue`、Preview 在 `previewValue`、測試預設值在 `testValue`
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

    /// 刪除指定名稱的主檔，不存在時保留原資料
    ///
    /// - Parameters:
    ///   - kind: 要刪除的主檔種類
    ///   - name: 要刪除的名稱
    /// - Returns: 同一筆交易結尾讀出的完整目錄
    /// - Throws: 查詢、讀取完整目錄或儲存失敗時丟出 `PersistenceError`，整筆寫入都不套用
    var removeItem: RemoveItem

    /// 在同一次寫入內改名主檔與引用訂單，任一步失敗就全部不套用；付款方式撞名時合併旗標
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

    /// `renameItem` 的函式型別
    typealias RenameItem = @Sendable (
        _ kind: LookupKind,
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
}

// MARK: - DependencyKey

extension LookupService: DependencyKey {

    /// 正式 App 使用的主檔操作，資料庫由依賴系統取得
    static var liveValue: Self {
        // 以 computed property 每次重新解析依賴，測試才能用 `withDependencies` 替換資料庫
        @Dependency(\.buyLedgerDatabase) var database
        return Self(
            fetchCatalog: {
                await database.read {
                    LookupRecordDispatch.readCatalog(in: $0)
                }
            },
            addItem: { kind, addition throws(PersistenceError) in
                try await database.write { context throws(PersistenceError) in
                    try LookupRecordDispatch.addItem(kind, addition: addition, in: context)
                    return try LookupRecordDispatch.completeCatalog(in: context)
                }
            },
            removeItem: { kind, name throws(PersistenceError) in
                try await database.write { context throws(PersistenceError) in
                    try LookupRecordDispatch.removeItem(kind, name: name, in: context)
                    return try LookupRecordDispatch.completeCatalog(in: context)
                }
            },
            renameItem: { kind, rename throws(PersistenceError) in
                guard let newName = rename.normalizedNewName else {
                    return nil
                }
                return try await database.write { context throws(PersistenceError) in
                    try LookupRecordDispatch.renameItem(
                        kind,
                        from: rename.oldName,
                        to: newName,
                        in: context
                    )
                    return try LookupRecordDispatch.completeCatalog(in: context)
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
                    let catalog = try LookupRecordDispatch.completeCatalog(in: context)
                    return PaymentMethodEditResult(catalog: catalog, affectedOrders: affectedOrders)
                }
            }
        )
    }

    #if DEBUG

    /// Preview 使用各 Service 共用、只存在記憶體的資料庫執行主檔操作
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "LookupService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return liveValue
    }

    #endif

    /// 每個操作都必須由測試明確覆寫，未覆寫的呼叫會回報失敗
    static var testValue: Self {
        Self(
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
            )
        )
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
