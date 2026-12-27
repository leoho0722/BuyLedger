//
//  OrderEditFlags.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單由共用模組判斷好的條件
struct OrderEditFlags: Equatable, Sendable {

    // MARK: - Properties

    /// 是否有尚未儲存的變更
    var isDirty: Bool

    /// 現在是否可以儲存
    var canSave: Bool

    /// 必填欄位是否都已填寫
    var hasRequiredFields: Bool

    /// 付款方式是否為無卡
    var isCardless: Bool

    /// 無卡折抵是否超過客戶實付
    var isCardlessDeductionExceeded: Bool

    /// 是否顯示對帳狀態
    var showsReconciliationStatus: Bool

    /// 付款方式是否可以選擇；要先選訂單來源
    var isPaymentMethodSelectable: Bool

    /// 是否為合併訂單，類別與開團可以多選
    var isMergeContext: Bool

    /// 手續費區是否有以比例計算的費用
    var hasSourceFeeRate: Bool

    /// 其他成本區是否有以比例計算的費用
    var hasOtherFeeRate: Bool

    /// 是否擋下以手勢關閉表單
    var isDismissalBlocked: Bool

    /// 離開新增選項頁之後選項是否還在寫入，期間不能再新增，也不能儲存或關閉
    var isAddingInBackground: Bool
}

// MARK: - Init

extension OrderEditFlags {

    /// 由共用模組的條件建立
    ///
    /// - Parameter flags: 共用模組的條件
    init(_ flags: SharedPresentation.orderedit.OrderEditFlags) {
        self.init(
            isDirty: flags.isDirty,
            canSave: flags.canSave,
            hasRequiredFields: flags.hasRequiredFields,
            isCardless: flags.isCardless,
            isCardlessDeductionExceeded: flags.isCardlessDeductionExceeded,
            showsReconciliationStatus: flags.showsReconciliationStatus,
            isPaymentMethodSelectable: flags.isPaymentMethodSelectable,
            isMergeContext: flags.isMergeContext,
            hasSourceFeeRate: flags.hasSourceFeeRate,
            hasOtherFeeRate: flags.hasOtherFeeRate,
            isDismissalBlocked: flags.isDismissalBlocked,
            isAddingInBackground: flags.isAddingInBackground
        )
    }
}

// MARK: - Computed Properties

#if DEBUG

extension OrderEditFlags {

    /// Preview 與測試使用的空白新訂單的條件
    static var sample: Self {
        Self(
            isDirty: false,
            canSave: false,
            hasRequiredFields: false,
            isCardless: false,
            isCardlessDeductionExceeded: false,
            showsReconciliationStatus: false,
            isPaymentMethodSelectable: false,
            isMergeContext: false,
            hasSourceFeeRate: false,
            hasOtherFeeRate: false,
            isDismissalBlocked: false,
            isAddingInBackground: false
        )
    }
}

#endif
