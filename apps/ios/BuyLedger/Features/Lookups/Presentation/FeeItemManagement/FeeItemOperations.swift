//
//  FeeItemOperations.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

/// 費用項目管理的主檔讀寫操作，結果由管理 Feature 包成自己的 action
struct FeeItemOperations: Sendable {

    // MARK: - Properties

    /// 主檔讀寫入口
    let lookupService: LookupService
}

// MARK: - Internal Method

extension FeeItemOperations {

    /// 寫入新增費用項目
    ///
    /// - Parameter feeItem: 要新增的費用項目
    /// - Returns: 寫入結果，或被業務規則拒絕的原因，或持久化錯誤
    func add(_ feeItem: FeeItemInfo) async -> Result<FeeItemWriteOutcome, PersistenceError> {
        do throws(PersistenceError) {
            return .success(try await lookupService.addFeeItem(feeItem))
        } catch {
            return .failure(error)
        }
    }

    /// 寫入刪除費用項目
    ///
    /// - Parameter name: 要刪除的費用項目名稱
    /// - Returns: 寫入後的完整目錄或持久化錯誤
    func delete(name: String) async -> Result<LookupCatalog, PersistenceError> {
        do throws(PersistenceError) {
            return .success(try await lookupService.removeFeeItem(name))
        } catch {
            return .failure(error)
        }
    }

    /// 寫入修改費用項目，名稱改變時連動訂單來源與訂單
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的費用項目名稱
    ///   - edited: 編輯後的費用項目
    ///   - onCollision: 新名稱與另一個費用項目撞名時的處理方式
    /// - Returns: 寫入結果，或被業務規則拒絕的原因，或持久化錯誤
    func update(
        originalName: String,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy
    ) async -> Result<FeeItemWriteOutcome, PersistenceError> {
        do throws(PersistenceError) {
            return .success(
                try await lookupService.updateFeeItem(originalName, edited, onCollision)
            )
        } catch {
            return .failure(error)
        }
    }
}
