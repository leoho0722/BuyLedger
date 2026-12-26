//
//  RepositoryOperation.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

/// 對照檔內對帳本的一次讀寫，名稱與參數和 `OrderService`、`CampaignService`、`LookupService` 的操作相同
enum RepositoryOperation: Codable, Sendable {

    /// 讀取全部訂單
    case fetchOrders

    /// 新增一筆訂單，編號已存在時失敗
    ///
    /// - Parameter order: 要新增的訂單
    case createOrder(order: ParityOrder)

    /// 以目前保存的內容為基底更新一筆訂單，照片維持原樣
    ///
    /// - Parameter order: 要儲存的訂單
    case saveOrder(order: ParityOrder)

    /// 在一次寫入內更新多筆訂單的狀態，看到的狀態是目前保存的狀態
    ///
    /// - Parameters:
    ///   - ids: 要更新的訂單編號，都要是既有的訂單
    ///   - status: 新的狀態
    case updateStatus(ids: [String], status: OrderStatus)

    /// 更新一筆訂單的收款狀態，看到的狀態是目前保存的狀態
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - status: 新的收款狀態
    case updateReceiptStatus(id: String, status: PaymentReceiptStatus)

    /// 讀取一筆訂單的照片
    ///
    /// - Parameter id: 訂單編號
    case fetchOrderPhotos(id: String)

    /// 以目前保存的內容為基底更新一筆訂單，並以傳入的照片取代原本的照片
    ///
    /// - Parameter order: 要儲存的訂單
    case saveOrderPersistingPhotos(order: ParityOrder)

    /// 刪除一筆訂單
    ///
    /// - Parameter id: 訂單編號
    case removeOrder(id: String)

    /// 以目前保存的來源訂單合併，新增合併後的訂單並把來源改為已合併
    ///
    /// - Parameters:
    ///   - newOrder: 合併後的訂單
    ///   - consumedIDs: 來源訂單的編號，都要是既有的訂單
    case mergeOrders(newOrder: ParityOrder, consumedIDs: [String])

    /// 讀取全部開團
    case fetchCampaigns

    /// 新增或更新開團
    ///
    /// - Parameter campaign: 要儲存的開團
    case saveCampaign(campaign: ParityCampaign)

    /// 刪除開團與它的提醒，並從訂單移除名稱
    ///
    /// - Parameters:
    ///   - id: 開團識別碼
    ///   - name: 開團名稱
    case removeCampaign(id: String, name: String)

    /// 儲存開團，並把訂單內的舊名稱換成新名稱
    ///
    /// - Parameters:
    ///   - campaign: 已改名的開團
    ///   - previousName: 改名前的名稱
    case renameCampaign(campaign: ParityCampaign, previousName: String)

    /// 讀取全部行事曆提醒
    case fetchReminderLinks

    /// 新增或更新開團的提醒
    ///
    /// - Parameter link: 要儲存的提醒
    case saveReminderLink(link: ParityReminderLink)

    /// 刪除開團的提醒
    ///
    /// - Parameter campaignID: 開團識別碼
    case removeReminderLink(campaignID: String)

    /// 讀取全部主檔
    case fetchCatalog

    /// 新增主檔項目
    ///
    /// - Parameters:
    ///   - kind: 主檔種類
    ///   - name: 名稱
    ///   - flags: 付款方式的分類，其他種類不使用
    case addItem(kind: ItemKind, name: String, flags: PaymentMethodFlags)

    /// 刪除主檔項目，不改變既有訂單
    ///
    /// - Parameters:
    ///   - kind: 主檔種類
    ///   - name: 名稱
    case removeItem(kind: ItemKind, name: String)

    /// 主檔項目改名，訂單一起更新
    ///
    /// - Parameters:
    ///   - kind: 主檔種類
    ///   - oldName: 改名前的名稱
    ///   - newName: 改名後的名稱
    case renameItem(kind: ManagedItemKind, oldName: String, newName: String)

    /// 計算使用付款方式的訂單筆數
    ///
    /// - Parameter paymentMethod: 付款方式名稱
    case countOrders(paymentMethod: String)

    /// 修改付款方式的名稱與分類，訂單一起更新
    ///
    /// - Parameters:
    ///   - originalName: 修改前的名稱
    ///   - newName: 修改後的名稱
    ///   - flags: 修改後的分類
    case applyPaymentMethodEdit(originalName: String, newName: String, flags: PaymentMethodFlags)

    /// 新增費用項目
    ///
    /// - Parameter feeItem: 要新增的費用項目
    case addFeeItem(feeItem: ParityFeeItem)

    /// 刪除費用項目，訂單來源一起移除，不改變既有訂單
    ///
    /// - Parameter name: 名稱
    case removeFeeItem(name: String)

    /// 修改費用項目，改名時訂單來源與訂單一起更新
    ///
    /// - Parameters:
    ///   - originalName: 修改前的名稱
    ///   - edited: 修改後的費用項目
    ///   - onCollision: 新名稱已被使用時的處理方式
    case updateFeeItem(originalName: String, edited: ParityFeeItem, onCollision: FeeItemCollision)

    /// 修改訂單來源，改名時訂單一起更新
    ///
    /// - Parameters:
    ///   - originalName: 修改前的名稱
    ///   - edited: 修改後的訂單來源
    ///   - onCollision: 新名稱已被使用時的處理方式
    case updateOrderSource(originalName: String, edited: ParityOrderSource, onCollision: OrderSourceCollision)

    /// 讓訂單來源接受付款方式，兩者不存在時先新增
    ///
    /// - Parameters:
    ///   - orderSourceName: 訂單來源名稱
    ///   - name: 付款方式名稱
    ///   - flags: 新增付款方式時的分類
    case addAcceptedPaymentMethod(orderSourceName: String, name: String, flags: PaymentMethodFlags)
}

// MARK: - Nested Types

extension RepositoryOperation {

    /// 可以新增與刪除的主檔種類
    enum ItemKind: String, Codable, Sendable {

        /// 訂單來源
        case orderSource

        /// 商品類別
        case category

        /// 付款方式
        case paymentMethod

        /// 對帳狀態
        case reconciliationStatus

        /// App 使用的主檔種類
        var lookupKind: LookupKind {
            switch self {
            case .orderSource:
                .orderSource

            case .category:
                .category

            case .paymentMethod:
                .paymentMethod

            case .reconciliationStatus:
                .reconciliationStatus
            }
        }
    }

    /// 只有名稱、可以直接改名的主檔種類
    enum ManagedItemKind: String, Codable, Sendable {

        /// 商品類別
        case category

        /// 對帳狀態
        case reconciliationStatus

        /// App 使用的主檔種類
        var lookupKind: LookupManagedKind {
            switch self {
            case .category:
                .category

            case .reconciliationStatus:
                .reconciliationStatus
            }
        }
    }

    /// 費用項目的新名稱已被使用時的處理方式
    enum FeeItemCollision: String, Codable, Sendable {

        /// 拒絕寫入
        case refuse

        /// 併入既有的項目，保留它的設定
        case mergeKeepingExisting

        /// 併入既有的項目，改用編輯後的設定
        case mergeUsingEdited

        /// App 使用的處理方式
        var policy: FeeItemCollisionPolicy {
            switch self {
            case .refuse:
                .refuse

            case .mergeKeepingExisting:
                .mergeKeepingExisting

            case .mergeUsingEdited:
                .mergeUsingEdited
            }
        }
    }

    /// 訂單來源的新名稱已被使用時的處理方式
    enum OrderSourceCollision: String, Codable, Sendable {

        /// 拒絕寫入
        case refuse

        /// 併入既有的訂單來源
        case merge

        /// App 使用的處理方式
        var policy: OrderSourceCollisionPolicy {
            switch self {
            case .refuse:
                .refuse

            case .merge:
                .merge
            }
        }
    }
}
