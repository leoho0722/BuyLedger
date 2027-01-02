//
//  OrderSourceManagementViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderSourceManagementViewState` 的單元測試，涵蓋共用狀態的對映、呈現規則與焦點規則
///
/// - Note: 編輯表單沒有公開的建構式，從共用狀態對映的測試在 `OrderSourceManagementStoreBridgeTests`
struct OrderSourceManagementViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    @MainActor
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "訂單來源管理頁", record: { faults.append($0) })
    }

    /// 驗證清單、新增表單、載入失敗與刪除確認逐欄對映，名稱的順序不變
    @Test("清單、新增表單與其他欄位逐一對映成畫面值")
    @MainActor
    func init_有新增表單與刪除確認_欄位逐一對映() {
        // Given
        let state = makeState(
            content: SharedContent.Loaded(items: ["蝦皮", "Instagram"], isRefreshFailed: true),
            form: SharedForm.Add(
                form: SharedPresentation.lookups.LookupAddForm(
                    hasClassification: false,
                    name: "賣貨便",
                    isCardless: false,
                    isBankTransfer: false,
                    isSaving: false,
                    isDiscardConfirmationPresented: true,
                    problem: .SAVE_FAILED
                )
            ),
            deletionCandidate: "蝦皮"
        )

        // When
        let viewState = OrderSourceManagementViewState(state, reader: reader)

        // Then
        #expect(
            viewState == OrderSourceManagementViewState(
                form: .addition(
                    .makeSample(
                        name: "賣貨便",
                        canSubmit: true,
                        hasUnsavedChanges: true,
                        isDiscardConfirmationPresented: true,
                        problem: .saveFailed
                    )
                ),
                names: ["蝦皮", "Instagram"],
                hasLoaded: true,
                hasLoadFailed: true,
                deletionCandidate: "蝦皮",
                notice: nil
            )
        )
        #expect(viewState.form?.addition?.name == "賣貨便")
        #expect(viewState.form?.editing == nil)
        #expect(faults.events == [])
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    // spectra-scenario: lookup-management / Items have not been read yet
    /// 驗證載入中與第一次讀取失敗時還沒讀到主檔，和讀到空的主檔不同；之後的失敗保留讀過的項目
    @Test("還沒讀到、讀取失敗與讀到空的主檔各自分開")
    @MainActor
    func init_各種清單內容_決定項目與讀取結果() {
        // Given
        let contents: [any SharedContent] = [
            SharedContent.Loading.shared,
            SharedContent.Failed.shared,
            SharedContent.Loaded(items: ["蝦皮"], isRefreshFailed: true),
            SharedContent.Loaded(items: [], isRefreshFailed: false),
        ]

        // When
        let viewStates = contents.map {
            OrderSourceManagementViewState(makeState(content: $0), reader: reader)
        }

        // Then
        #expect(viewStates.map(\.names) == [[], [], ["蝦皮"], []])
        #expect(viewStates.map(\.hasLoaded) == [false, false, true, true])
        #expect(viewStates.map(\.hasLoadFailed) == [false, true, true, false])
    }

    /// 驗證付款方式底下的費用列從前面所有付款方式的列數接著編號，識別碼不會重複
    @Test("付款方式底下的費用列接著前面的列數編號")
    @MainActor
    func init_付款方式底下多筆費用_接著前面的列數編號() {
        // Given
        let payment = SharedPresentation.lookups.ordersources.OrderSourcePaymentRow(
            paymentMethodName: "信用卡",
            options: ["信用卡", "銀行轉帳"],
            fees: [
                makeFeeRow(feeItemName: "金流手續費", value: "2"),
                makeFeeRow(feeItemName: "分期手續費", value: "2.75"),
            ],
            canAddFee: true
        )

        // When
        let row = AcceptedPaymentMethodRow(payment, index: 1, firstFeeIndex: 3, reader: reader)

        // Then
        #expect(
            row == AcceptedPaymentMethodRow(
                index: 1,
                paymentMethodName: "信用卡",
                options: ["信用卡", "銀行轉帳"],
                fees: [
                    OrderSourceFeeRow(
                        index: 3,
                        feeItemName: "金流手續費",
                        value: 2,
                        options: ["金流手續費"]
                    ),
                    OrderSourceFeeRow(
                        index: 4,
                        feeItemName: "分期手續費",
                        value: Decimal(literal: "2.75"),
                        options: ["分期手續費"]
                    ),
                ],
                canAddFee: true
            )
        )
        #expect(faults.events == [])
    }

    /// 驗證費用數值的字串格式錯誤時沒有數值而不是 0，並記一筆只有欄位名稱的紀錄
    @Test("費用數值格式錯誤時沒有數值，紀錄只寫欄位名稱")
    @MainActor
    func init_費用數值格式錯誤_沒有數值並只記欄位名稱() {
        // Given
        let fee = makeFeeRow(feeItemName: "平台手續費", value: "五")

        // When
        let row = OrderSourceFeeRow(fee, index: 0, reader: reader)

        // Then
        #expect(row.value == nil)
        #expect(faults.events == ["訂單來源管理頁的欄位讀不懂：form.fees.value"])
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /// 驗證共用模組的三種通知各對映成自己的文字
    @Test("三種通知各自顯示對應的文字")
    @MainActor
    func init_三種通知_顯示對應文字() {
        // Given
        let states = [
            makeState(notice: .DELETE_FAILED),
            makeState(notice: .OPEN_FAILED),
            makeState(notice: .REMOVED_ELSEWHERE),
            makeState(notice: nil),
        ]

        // When
        let notices = states.map { OrderSourceManagementViewState($0, reader: reader).notice }

        // Then
        #expect(notices == [.deleteFailed, .openFailed, .removedElsewhere, nil])
        #expect(
            notices.map { $0.map { AppLanguage.traditionalChinese.resolve($0.message) } } == [
                "刪除失敗，請稍後再試。",
                "無法讀取這項內容，請再試一次。",
                "這個項目已經刪除。",
                nil,
            ]
        )
    }

    /// 驗證共用模組擋下表單的每個原因都對映成 App 既有的原因，並帶著費用項目或付款方式名稱
    @Test("擋下表單的原因逐一對映")
    func init_擋下表單的每個原因_對映成既有原因() {
        // Given
        typealias SharedRejection
            = SharedPresentation.lookups.ordersources.OrderSourceFormRejection
        let rejections: [any SharedRejection] = [
            SharedRejection.EmptyName.shared,
            SharedRejection.NameAlreadyUsed.shared,
            SharedRejection.FeeItemOnSourceAndPaymentMethod(feeItemName: "平台手續費"),
            SharedRejection.DuplicateFeeItem(feeItemName: "包材費"),
            SharedRejection.DuplicateAcceptedPaymentMethod(paymentMethodName: "信用卡"),
            SharedRejection.UnknownFeeItem(feeItemName: "代購費"),
            SharedRejection.UnknownPaymentMethod(paymentMethodName: "銀行轉帳"),
            SharedRejection.InvalidFeeValue(feeItemName: "金流手續費"),
        ]

        // When
        let mapped = rejections.map { OrderSourceRejection($0) }

        // Then
        #expect(
            mapped == [
                .emptyName,
                .nameAlreadyUsed,
                .invalidConfiguration(
                    .init(kind: .feeItemOnSourceAndPaymentMethod, itemName: "平台手續費")
                ),
                .invalidConfiguration(.init(kind: .duplicateFeeItem, itemName: "包材費")),
                .invalidConfiguration(
                    .init(kind: .duplicateAcceptedPaymentMethod, itemName: "信用卡")
                ),
                .invalidConfiguration(.init(kind: .unknownFeeItem, itemName: "代購費")),
                .invalidConfiguration(.init(kind: .unknownPaymentMethod, itemName: "銀行轉帳")),
                .invalidConfiguration(.init(kind: .invalidValue, itemName: "金流手續費")),
            ]
        )
    }

    /// 驗證表單、刪除確認與通知任一個呈現時都算正在呈現，讓其他提示等它們關閉
    @Test("表單、刪除確認或通知任一個都算正在呈現")
    func isPresentingModal_各種呈現_只有都沒有時為否() {
        // Given
        let viewStates: [OrderSourceManagementViewState] = [
            .makeSample(form: .addition(.makeSample())),
            .makeSample(form: .editing(.makeSample())),
            .makeSample(deletionCandidate: "蝦皮"),
            .makeSample(notice: .deleteFailed),
            .sample,
        ]

        // When
        let results = viewStates.map(\.isPresentingModal)

        // Then
        #expect(results == [true, true, true, true, false])
    }

    /// 驗證詢問合併時每個輸入欄的焦點都不變，讓確認框關閉後能繼續輸入
    ///
    /// - Parameter field: 正在輸入的欄位
    @Test("輸入欄還在時焦點不變", arguments: [
        OrderSourceManagementViewState.FocusedField.name,
        .orderSourceFee(feeItemName: "平台手續費"),
        .paymentFee(paymentMethodName: "信用卡", feeItemName: "金流手續費"),
    ])
    func resolvedFocus_輸入欄還在_焦點不變(field: OrderSourceManagementViewState.FocusedField) {
        // Given
        let previous = OrderSourceManagementViewState.makeSample(form: .editing(.sample))
        let current = OrderSourceManagementViewState.makeSample(
            form: .editing(
                .makeSample(
                    name: "賣貨便",
                    fees: OrderSourceEditForm.sample.fees,
                    acceptedPaymentMethods: OrderSourceEditForm.sample.acceptedPaymentMethods,
                    isMergeConfirmationPresented: true
                )
            )
        )

        // When
        let focus = current.resolvedFocus(from: previous, current: field)

        // Then
        #expect(focus == field)
    }

    /// 驗證表單關閉或正在輸入的費用列移除時收起鍵盤，名稱欄不受費用列影響
    @Test("表單關閉或費用列移除時收起鍵盤")
    func resolvedFocus_表單關閉或費用列移除_收起鍵盤() {
        // Given
        let opened = OrderSourceManagementViewState.makeSample(form: .editing(.sample))
        let withoutFees = OrderSourceManagementViewState.makeSample(form: .editing(.makeSample()))
        let closed = OrderSourceManagementViewState.makeSample()
        let sourceFee = OrderSourceManagementViewState.FocusedField.orderSourceFee(
            feeItemName: "平台手續費"
        )
        let paymentFee = OrderSourceManagementViewState.FocusedField.paymentFee(
            paymentMethodName: "信用卡",
            feeItemName: "金流手續費"
        )

        // When
        let focuses = [
            withoutFees.resolvedFocus(from: opened, current: sourceFee),
            withoutFees.resolvedFocus(from: opened, current: paymentFee),
            withoutFees.resolvedFocus(from: opened, current: .name),
            closed.resolvedFocus(from: opened, current: sourceFee),
            closed.resolvedFocus(from: opened, current: .name),
            opened.resolvedFocus(from: closed, current: nil),
        ]

        // Then
        #expect(focuses == [nil, nil, .name, nil, nil, nil])
    }

    /// 驗證有未儲存的變更或正在存檔時不能下滑關閉
    @Test("有未儲存的變更或正在存檔時不能下滑關閉")
    func isDismissDisabled_未儲存或存檔中_阻擋下滑關閉() {
        // Given
        let forms = [
            OrderSourceEditForm.makeSample(),
            OrderSourceEditForm.makeSample(hasUnsavedChanges: true),
            OrderSourceEditForm.makeSample(isSaving: true),
        ]

        // When
        let results = forms.map(\.isDismissDisabled)

        // Then
        #expect(results == [false, true, true])
    }
}

// MARK: - Nested Types

private extension OrderSourceManagementViewStateTests {

    /// 共用模組的清單內容
    typealias SharedContent = SharedPresentation.lookups.ordersources.OrderSourceManagementContent

    /// 共用模組的表單
    typealias SharedForm = SharedPresentation.lookups.ordersources.OrderSourceManagementForm
}

// MARK: - Private Method

private extension OrderSourceManagementViewStateTests {

    /// 建立共用模組的狀態，沒有指定的欄位和讀到空的主檔時相同
    ///
    /// - Parameters:
    ///   - content: 清單內容，沒有指定時是讀到空的主檔
    ///   - form: 開啟中的表單
    ///   - deletionCandidate: 正在確認刪除的名稱
    ///   - notice: 要告知的失敗
    /// - Returns: 共用模組的狀態
    func makeState(
        content: (any SharedContent)? = nil,
        form: (any SharedForm)? = nil,
        deletionCandidate: String? = nil,
        notice: SharedPresentation.lookups.LookupNotice? = nil
    ) -> SharedPresentation.lookups.ordersources.OrderSourceManagementState {
        SharedPresentation.lookups.ordersources.OrderSourceManagementState(
            content: content ?? SharedContent.Loaded(items: [], isRefreshFailed: false),
            form: form,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }

    /// 建立共用模組的比例費用列，只能改選自己
    ///
    /// - Parameters:
    ///   - feeItemName: 費用項目名稱
    ///   - value: 數值欄的字串
    /// - Returns: 共用模組的費用列
    func makeFeeRow(
        feeItemName: String,
        value: String
    ) -> SharedPresentation.lookups.ordersources.OrderSourceFeeRow {
        SharedPresentation.lookups.ordersources.OrderSourceFeeRow(
            feeItemName: feeItemName,
            calculation: .RATE,
            value: value,
            options: [feeItemName]
        )
    }
}
