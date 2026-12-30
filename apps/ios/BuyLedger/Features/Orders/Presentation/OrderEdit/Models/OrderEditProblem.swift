//
//  OrderEditProblem.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 沒有存成功的原因，訂單的輸入都還在
enum OrderEditProblem: Equatable, Sendable {

    /// 新增或修改訂單失敗
    case saveFailed

    /// 合併訂單失敗
    case mergeFailed

    /// 有照片的檔案遺失或毀損，移除之後才能儲存或合併
    case photoUnavailable

    /// 離開新增選項頁之後才寫入失敗，選項沒有新增
    case optionNotAdded
}

// MARK: - Init

extension OrderEditProblem {

    /// 由共用模組的原因建立
    ///
    /// - Parameter problem: 共用模組的原因
    init(_ problem: SharedPresentation.orderedit.OrderEditProblem) {
        switch problem {
        case .SAVE_FAILED:
            self = .saveFailed

        case .MERGE_FAILED:
            self = .mergeFailed

        case .PHOTO_UNAVAILABLE:
            self = .photoUnavailable

        case .OPTION_NOT_ADDED:
            self = .optionNotAdded
        }
    }
}

// MARK: - Computed Properties

extension OrderEditProblem {

    /// 顯示給使用者的說明
    var message: LocalizedStringResource {
        switch self {
        case .saveFailed:
            "orders.general.message.orderSaveFailed"

        case .mergeFailed:
            "orders.general.message.mergedOrderSaveFailed"

        case .photoUnavailable:
            "orders.edit.message.photoUnavailable"

        case .optionNotAdded:
            "orders.edit.message.optionNotAdded"
        }
    }
}
