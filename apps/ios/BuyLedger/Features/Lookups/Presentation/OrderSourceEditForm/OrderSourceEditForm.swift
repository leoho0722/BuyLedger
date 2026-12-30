//
//  OrderSourceEditForm.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 編輯訂單來源的表單顯示的值
struct OrderSourceEditForm: Equatable, Sendable {

    // MARK: - Properties

    /// 編輯前的名稱
    let originalName: String

    /// 輸入中的名稱
    let name: String

    /// 訂單來源自身的費用，依加入的順序
    let fees: [OrderSourceFeeRow]

    /// 是否還有可以加入自身費用的費用項目
    let canAddFee: Bool

    /// 接受的付款方式與各自的費用，依加入的順序
    let acceptedPaymentMethods: [AcceptedPaymentMethodRow]

    /// 是否還有可以接受的付款方式
    let canAddAcceptedPaymentMethod: Bool

    /// 是否可以送出
    let canSubmit: Bool

    /// 是否正在存檔，存檔中不能關閉表單
    let isSaving: Bool

    /// 是否有還沒儲存的變更
    let hasUnsavedChanges: Bool

    /// 是否正在確認捨棄變更
    let isDiscardConfirmationPresented: Bool

    /// 是否正在詢問要不要併入同名的訂單來源
    let isMergeConfirmationPresented: Bool

    /// 送出被業務規則擋下的原因；沒有時為 `nil`
    let rejection: OrderSourceRejection?

    /// 沒有存成功、而且和業務規則無關的原因；沒有時為 `nil`
    let problem: LookupFormProblem?
}

// MARK: - Init

extension OrderSourceEditForm {

    /// 由共用模組的表單建立
    ///
    /// - Parameters:
    ///   - form: 共用模組的表單
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ form: SharedPresentation.lookups.ordersources.OrderSourceEditForm,
        reader: SharedFieldReader
    ) {
        var acceptedPaymentMethods: [AcceptedPaymentMethodRow] = []
        var firstFeeIndex = 0
        for (index, method) in form.acceptedPaymentMethods.enumerated() {
            let row = AcceptedPaymentMethodRow(
                method,
                index: index,
                firstFeeIndex: firstFeeIndex,
                reader: reader
            )
            acceptedPaymentMethods.append(row)
            firstFeeIndex += row.fees.count
        }

        self.init(
            originalName: form.originalName,
            name: form.name,
            fees: form.fees.enumerated().map { index, fee in
                OrderSourceFeeRow(fee, index: index, reader: reader)
            },
            canAddFee: form.canAddFee,
            acceptedPaymentMethods: acceptedPaymentMethods,
            canAddAcceptedPaymentMethod: form.canAddAcceptedPaymentMethod,
            canSubmit: form.canSubmit,
            isSaving: form.isSaving,
            hasUnsavedChanges: form.hasUnsavedChanges,
            isDiscardConfirmationPresented: form.isDiscardConfirmationPresented,
            isMergeConfirmationPresented: form.isMergeConfirmationPresented,
            rejection: form.rejection.map { OrderSourceRejection($0) },
            problem: form.problem.map { LookupFormProblem($0) }
        )
    }
}

// MARK: - Computed Properties

extension OrderSourceEditForm {

    /// 寫入失敗時顯示的文字
    var saveFailedMessage: LocalizedStringResource {
        "orders.lookup.message.orderSourceUpdateFailed"
    }

    /// 是否阻擋下滑關閉：有未儲存的變更要先確認，存檔中不能關閉
    var isDismissDisabled: Bool {
        hasUnsavedChanges || isSaving
    }

    #if DEBUG

    /// Preview 使用的固定內容，自身一筆費用、接受一個付款方式
    static var sample: OrderSourceEditForm {
        makeSample(
            fees: [
                OrderSourceFeeRow(
                    index: 0,
                    feeItemName: "平台手續費",
                    value: 5,
                    options: ["平台手續費"]
                ),
            ],
            acceptedPaymentMethods: [
                AcceptedPaymentMethodRow(
                    index: 0,
                    paymentMethodName: "信用卡",
                    options: ["信用卡", "銀行轉帳"],
                    fees: [
                        OrderSourceFeeRow(
                            index: 0,
                            feeItemName: "金流手續費",
                            value: 2,
                            options: ["金流手續費"]
                        ),
                    ],
                    canAddFee: false
                ),
            ]
        )
    }

    #endif
}

// MARK: - Internal Method

extension OrderSourceEditForm {

    /// 讀取訂單來源自身一筆費用的數值
    ///
    /// - Parameter feeItemName: 費用項目名稱
    /// - Returns: 數值；沒有這一列或讀不懂時為 `nil`
    func feeValue(of feeItemName: String) -> Decimal? {
        fees.first { $0.feeItemName == feeItemName }?.value
    }

    /// 讀取某個付款方式底下一筆費用的數值
    ///
    /// - Parameters:
    ///   - feeItemName: 費用項目名稱
    ///   - paymentMethodName: 付款方式名稱
    /// - Returns: 數值；沒有這一列或讀不懂時為 `nil`
    func paymentFeeValue(of feeItemName: String, under paymentMethodName: String) -> Decimal? {
        acceptedPaymentMethods
            .first { $0.paymentMethodName == paymentMethodName }?
            .fees
            .first { $0.feeItemName == feeItemName }?
            .value
    }

    /// 表單捲動與朗讀用的說明；沒有存成功的原因優先於業務規則的原因
    ///
    /// - Parameter locale: App 語言的 `locale`
    /// - Returns: 正在說明的原因；沒有時為 `nil`
    func problemNotice(locale: Locale) -> BLFormProblemNotice? {
        if let problem {
            return problem.notice(saveFailedMessage: saveFailedMessage, locale: locale)
        }
        return rejection.map {
            BLFormProblemNotice(
                reason: .inputRejected,
                message: AppLanguage.resolve($0.message, locale: locale)
            )
        }
    }

    #if DEBUG

    /// 建立 Preview、畫面快照與測試使用的固定內容，沒有指定的欄位和剛開啟、沒有設定費用的表單相同
    ///
    /// - Parameters:
    ///   - originalName: 編輯前的名稱
    ///   - name: 輸入中的名稱；`nil` 時和編輯前相同
    ///   - fees: 訂單來源自身的費用
    ///   - acceptedPaymentMethods: 接受的付款方式與各自的費用
    ///   - isSaving: 是否正在存檔
    ///   - hasUnsavedChanges: 是否有還沒儲存的變更
    ///   - isDiscardConfirmationPresented: 是否正在確認捨棄變更
    ///   - isMergeConfirmationPresented: 是否正在詢問合併
    ///   - rejection: 送出被業務規則擋下的原因
    ///   - problem: 沒有存成功的其他原因
    /// - Returns: 固定內容
    static func makeSample(
        originalName: String = "蝦皮",
        name: String? = nil,
        fees: [OrderSourceFeeRow] = [],
        acceptedPaymentMethods: [AcceptedPaymentMethodRow] = [],
        isSaving: Bool = false,
        hasUnsavedChanges: Bool = false,
        isDiscardConfirmationPresented: Bool = false,
        isMergeConfirmationPresented: Bool = false,
        rejection: OrderSourceRejection? = nil,
        problem: LookupFormProblem? = nil
    ) -> OrderSourceEditForm {
        OrderSourceEditForm(
            originalName: originalName,
            name: name ?? originalName,
            fees: fees,
            canAddFee: true,
            acceptedPaymentMethods: acceptedPaymentMethods,
            canAddAcceptedPaymentMethod: true,
            canSubmit: !isSaving && (problem == nil || problem == .saveFailed),
            isSaving: isSaving,
            hasUnsavedChanges: hasUnsavedChanges,
            isDiscardConfirmationPresented: isDiscardConfirmationPresented,
            isMergeConfirmationPresented: isMergeConfirmationPresented,
            rejection: rejection,
            problem: problem
        )
    }

    #endif
}
