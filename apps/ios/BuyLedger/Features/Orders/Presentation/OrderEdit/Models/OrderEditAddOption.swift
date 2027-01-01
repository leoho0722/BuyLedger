//
//  OrderEditAddOption.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 在訂單表單新增中的主檔選項；輸入內容由共用 Store 保存，失敗時還在
struct OrderEditAddOption: Equatable, Sendable {

    // MARK: - Properties

    /// 主檔種類
    let kind: OrderEditOptionKind

    /// 輸入中的名稱
    var name = ""

    /// 是否標記為無卡，只有付款方式使用
    var isCardless = false

    /// 是否標記為銀行匯款，只有付款方式使用
    var isBankTransfer = false

    /// 目前的內容是否可以送出
    var canSubmit = false

    /// 是否正在寫入
    var isSaving = false

    /// 是否沒有新增成功
    let hasFailed: Bool
}

// MARK: - Init

extension OrderEditAddOption {

    /// 由共用模組的新增表單建立
    ///
    /// - Parameter addOption: 共用模組的新增表單
    init(_ addOption: SharedPresentation.orderedit.OrderEditAddOption) {
        let form = addOption.form
        self.init(
            kind: OrderEditOptionKind(addOption.kind),
            name: form.name,
            isCardless: form.isCardless,
            isBankTransfer: form.isBankTransfer,
            canSubmit: form.canSubmit,
            isSaving: form.isSaving,
            hasFailed: form.problem != nil
        )
    }
}

// MARK: - Computed Properties

extension OrderEditAddOption {

    /// 沒有新增成功時顯示給使用者的說明；沒有失敗時為 `nil`
    var failureMessage: LocalizedStringResource? {
        hasFailed ? kind.additionFailureMessage : nil
    }
}

// MARK: - Internal Method

extension OrderEditAddOption {

    /// 新增選項頁捲動與朗讀用的說明
    ///
    /// - Parameter locale: App 語言的 `locale`
    /// - Returns: 沒有新增成功的原因；沒有失敗時為 `nil`
    func problemNotice(locale: Locale) -> BLFormProblemNotice? {
        guard let failureMessage else {
            return nil
        }
        return BLFormProblemNotice(
            reason: .saveFailed,
            message: AppLanguage(locale: locale).resolve(failureMessage)
        )
    }
}
