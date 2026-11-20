//
//  LookupItemOperations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/24.
//

import Foundation

/// 提供各管理 Feature 共用的主檔載入、新增、刪除與改名操作，結果由呼叫的 Feature 包成自己的 action
struct LookupItemOperations: Sendable {

    // MARK: - Properties

    /// 主檔讀寫與改名清理操作入口
    let lookupService: LookupService
}

// MARK: - Internal Method

extension LookupItemOperations {

    /// 單次讀取完整主檔目錄
    ///
    /// - Returns: 讀出的目錄與讀取失敗的種類
    func load() async -> LookupCatalogReadResult {
        await lookupService.fetchCatalog()
    }

    /// 寫入新增項目
    ///
    /// - Parameters:
    ///   - addition: 要新增的名稱與旗標
    ///   - kind: 要新增的主檔種類
    /// - Returns: 寫入後的完整目錄或持久化錯誤
    func add(
        _ addition: LookupItemAddition,
        kind: LookupKind
    ) async -> Result<LookupCatalog, PersistenceError> {
        do throws(PersistenceError) {
            return .success(try await lookupService.addItem(kind, addition))
        } catch {
            return .failure(error)
        }
    }

    /// 寫入刪除項目
    ///
    /// - Parameters:
    ///   - name: 要刪除的主檔名稱
    ///   - kind: 要刪除的主檔種類
    /// - Returns: 寫入後的完整目錄或持久化錯誤
    func delete(name: String, kind: LookupKind) async -> Result<LookupCatalog, PersistenceError> {
        do throws(PersistenceError) {
            return .success(try await lookupService.removeItem(kind, name))
        } catch {
            return .failure(error)
        }
    }

    /// 寫入主檔與訂單改名
    ///
    /// - Parameters:
    ///   - rename: 要寫入的新舊名稱
    ///   - kind: 要改名的名稱主檔種類
    /// - Returns: 送出寫入的新舊名稱與完整目錄 (沒有實際寫入時目錄為 `nil`)，或持久化錯誤
    func rename(
        _ rename: LookupItemRename,
        kind: LookupManagedKind
    ) async -> Result<LookupRenameOutcome, PersistenceError> {
        do throws(PersistenceError) {
            let catalog = try await lookupService.renameItem(kind, rename)
            return .success(LookupRenameOutcome(rename: rename, catalog: catalog))
        } catch {
            return .failure(error)
        }
    }

    /// 寫入整份訂單來源設定，名稱改變時同一交易改名並改寫引用它的訂單
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的訂單來源名稱
    ///   - edited: 編輯後的訂單來源與整份設定
    ///   - onCollision: 新名稱與另一個訂單來源撞名時的處理方式
    /// - Returns: 寫入結果 (完整目錄或被拒絕的原因)，或持久化錯誤
    func updateOrderSource(
        originalName: String,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy
    ) async -> Result<OrderSourceWriteOutcome, PersistenceError> {
        do throws(PersistenceError) {
            let outcome = try await lookupService.updateOrderSource(
                originalName,
                edited,
                onCollision
            )
            return .success(outcome)
        } catch {
            return .failure(error)
        }
    }
}
