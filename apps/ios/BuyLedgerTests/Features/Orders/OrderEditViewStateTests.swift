//
//  OrderEditViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditViewState` 的單元測試，涵蓋階段、表單每個欄位、選擇器、對話框與能否儲存的對映
struct OrderEditViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的數值紀錄
    private let faults = EventLog()

    /// 對映使用的讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    @MainActor
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "訂單編輯表單", record: { faults.append($0) })
    }

    /// 驗證表單的十個階段各對映成一種
    @Test("表單的階段逐一對映")
    @MainActor
    func init_每個階段_逐一對映() {
        // Given
        let phases: [any Shared.OrderEditPhase] = [
            Shared.OrderEditPhase.Loading.shared,
            Shared.OrderEditPhase.Editing.shared,
            Shared.OrderEditPhase.Saving.shared,
            Shared.OrderEditPhase.Saved.shared,
            Shared.OrderEditPhase.Closed.shared,
            Shared.OrderEditPhase.Missing.shared,
            Shared.OrderEditPhase.LoadFailed.shared,
            Shared.OrderEditPhase.Conflict(fields: []),
            Shared.OrderEditPhase.Deleted.shared,
            Shared.OrderEditPhase.SourcesChanged.shared,
        ]

        // When
        let mapped = phases.map {
            OrderEditViewState(makeState(phase: $0), reader: reader).phase
        }

        // Then
        #expect(
            mapped == [
                .loading,
                .editing,
                .saving,
                .saved,
                .closed,
                .missing,
                .loadFailed,
                .conflict(fields: []),
                .deleted,
                .sourcesChanged,
            ]
        )
    }

    /// 驗證表單每個欄位、選項、條件與照片都對映到自己的位置，同一種型別的欄位各用不同的值
    @Test("表單的每個欄位逐一對映")
    @MainActor
    func init_可以編輯的表單_每個欄位逐一對映() {
        // Given
        let state = makeState(phase: Shared.OrderEditPhase.Editing.shared, editor: makeEditor())

        // When
        let viewState = OrderEditViewState(state, reader: reader)

        // Then
        #expect(viewState.editor?.form == makeExpectedForm())
        #expect(
            viewState.editor?.options == OrderEditOptions(
                orderSources: ["官網"],
                categories: ["美妝"],
                paymentMethods: ["信用卡"],
                reconciliationStatuses: ["未對帳"],
                campaigns: ["四月韓國團"],
                currencyCodes: ["JPY", "TWD"],
                statuses: [.quoting, .shipping],
                feeItems: ["包材費"]
            )
        )
        #expect(viewState.editor?.flags.isCardlessDeductionExceeded == true)
        #expect(viewState.editor?.originalDisplayID == "BL-2604-018")
        #expect(faults.events == [])
    }

    /// 驗證條件逐一對映，每次只有一個是 `true` 時也只有同名的欄位是 `true`
    ///
    /// - Note: 位置 6 是「要重新選付款方式」，畫面以空白的付款方式與不能儲存呈現，沒有自己的欄位
    @Test("由共用模組判斷的條件逐一對映")
    func flags_每次一個條件成立_只有同名的欄位成立() {
        // Given
        let positions = Array(0..<13)
        let displayedPositions = [0, 1, 2, 3, 4, 5, 7, 8, 9, 10, 11, 12]

        // When
        let mapped = positions.map { position in
            let flags = OrderEditFlags(makeFlags(truePosition: position))
            return [
                flags.isDirty,
                flags.canSave,
                flags.hasRequiredFields,
                flags.isCardless,
                flags.isCardlessDeductionExceeded,
                flags.showsReconciliationStatus,
                flags.isPaymentMethodSelectable,
                flags.isMergeContext,
                flags.hasSourceFeeRate,
                flags.hasOtherFeeRate,
                flags.isDismissalBlocked,
                flags.isAddingInBackground,
            ]
        }

        // Then
        #expect(
            mapped == positions.map { position in
                displayedPositions.map { $0 == position }
            }
        )
    }

    /// 驗證已存檔的照片以雜湊與訂單編號指向照片檔，暫存的照片從檔名取得雜湊而且沒有訂單編號，匯入中也對映
    @Test("照片對映成檔案的位置，張數、提示與匯入中都對映")
    func photos_已存檔與暫存的照片_各自指向自己的檔案() {
        // Given
        let hash = Data([1]).sha256
        let stagedPath = "/staging/PHOTO-\(hash)"
        let section = Shared.OrderEditPhotoSection(
            photos: [
                Shared.OrderEditPhoto.Saved(id: "saved", sha256: "abc", byteCount: 12),
                Shared.OrderEditPhoto.Staged(id: "staged", path: stagedPath),
            ],
            maximumCount: 5,
            remainingCount: 3,
            failedImportCount: 1,
            unavailableCount: 2,
            isImporting: true
        )

        // When
        let gallery = OrderEditPhotoGallery(section)

        // Then
        #expect(
            gallery == OrderEditPhotoGallery(
                photos: [
                    OrderEditPhoto(
                        id: "saved",
                        reference: OrderPhotoReference(path: "abc", sha256: "abc")
                    ),
                    OrderEditPhoto(
                        id: "staged",
                        reference: OrderPhotoReference(path: stagedPath, sha256: hash)
                    ),
                ],
                maximumCount: 5,
                remainingCount: 3,
                failedImportCount: 1,
                unavailableCount: 2,
                isImporting: true
            )
        )
    }

    /// 驗證讀不懂的數值沒有值並留下紀錄，不會變成 0 讓使用者存回去
    @Test("讀不懂的數值沒有值並留下紀錄")
    @MainActor
    func init_數值讀不懂_沒有值並留下紀錄() {
        // Given
        let item = Shared.OrderEditItem(
            id: "item-1",
            name: "面膜",
            quantity: makeNumber("一"),
            unitPrice: makeNumber("1,000")
        )

        // When
        let mapped = OrderEditItem(item, reader: reader)

        // Then
        #expect(mapped == OrderEditItem(id: "item-1", name: "面膜", quantity: nil, unitPrice: nil))
        #expect(mapped.quantityText == nil)
        #expect(
            faults.events == [
                "訂單編輯表單的欄位讀不懂：itemQuantity",
                "訂單編輯表單的欄位讀不懂：itemUnitPrice",
            ]
        )
    }

    // spectra-scenario: shared-presentation-store / A malformed amount in a form
    /// 驗證收款金額讀不懂時，那個欄位不能編輯，共用模組判斷可以儲存時表單也不能儲存
    ///
    /// - Throws: 沒有表單內容時由 `#require` 丟出
    @Test("收款金額讀不懂時不能編輯也不能儲存")
    @MainActor
    func canSave_收款金額讀不懂_不能編輯也不能儲存() throws {
        // Given
        let state = makeState(
            phase: Shared.OrderEditPhase.Editing.shared,
            editor: makeEditor(chargedAmount: "abc", flags: makeFlags(truePosition: 1))
        )

        // When
        let viewState = OrderEditViewState(state, reader: reader)

        // Then
        let editor = try #require(viewState.editor)
        #expect(!editor.contains(.chargedAmount))
        #expect(editor.contains(.itemCost))
        #expect(editor.flags.canSave)
        #expect(!viewState.canSave)
        #expect(faults.events == ["訂單編輯表單的欄位讀不懂：chargedAmount"])
    }

    /// 驗證每一個金額、商品數量、單價與費用，任何一個讀不懂都算有讀不懂的數值，全部讀得懂時不算
    @Test("任何一個數值讀不懂都算讀不懂")
    func hasUnreadableNumber_任何一個數值讀不懂_成立() {
        // Given
        let amounts: [WritableKeyPath<OrderEditForm, Decimal?>] = [
            \.itemCost,
            \.domesticShipping,
            \.internationalShipping,
            \.foreignDomesticShipping,
            \.chargedAmount,
            \.cardlessDeductionAmount,
            \.cardlessSupplementAmount,
        ]
        let items = [
            OrderEditItem(id: "item-1", name: "面膜", quantity: nil, unitPrice: 100),
            OrderEditItem(id: "item-1", name: "面膜", quantity: 2, unitPrice: nil),
        ]
        let fee = OrderEditFee(name: "包材費", calculation: .fixedAmount, value: nil)
        let readableForm = makeExpectedForm()

        // When
        var forms = amounts.map { amount in
            var form = readableForm
            form[keyPath: amount] = nil
            return form
        }
        forms += items.map { item in
            var form = readableForm
            form.items.append(item)
            return form
        }
        forms += [\OrderEditForm.sourceFees, \.otherFees].map { fees in
            var form = readableForm
            form[keyPath: fees].append(fee)
            return form
        }
        let readableForms = forms.filter { !$0.hasUnreadableNumber }

        // Then
        #expect(forms.count == 11)
        #expect(readableForms.isEmpty)
        #expect(!readableForm.hasUnreadableNumber)
    }

    /// 驗證七種選擇器雙向對映，送出與讀回是同一種
    @Test("選擇器雙向對映")
    func picker_每一種選擇器_雙向對映() {
        // Given
        let pickers = OrderEditPicker.allCases

        // When
        let roundTripped = pickers.map { OrderEditPicker($0.sharedPicker) }

        // Then
        #expect(roundTripped == pickers)
        #expect(Set(pickers.map(\.sharedPicker)).count == Shared.OrderEditPicker.allCases.count)
    }

    /// 驗證四種可新增的主檔雙向對映，沒有新增成功時各有自己的說明
    @Test("可新增的主檔雙向對映，失敗時各有自己的說明")
    func addOption_每一種主檔_雙向對映並各有說明() {
        // Given
        let kinds = OrderEditOptionKind.allCases

        // When
        let options = kinds.map {
            OrderEditAddOption(
                Shared.OrderEditAddOption(
                    kind: $0.sharedKind,
                    form: makeAddForm(problem: .SAVE_FAILED)
                )
            )
        }
        let messages = options.map {
            OrderEditViewState.makeSample(addOption: $0).addOptionFailureMessage?.key
        }

        // Then
        #expect(
            options == kinds.map {
                OrderEditAddOption(kind: $0, name: "新選項", canSubmit: true, hasFailed: true)
            }
        )
        #expect(kinds.count == Shared.OrderEditOptionKind.allCases.count)
        #expect(
            messages == [
                "orders.general.message.orderSourceAdditionFailed",
                "orders.general.message.categoryAdditionFailed",
                "orders.general.message.paymentMethodAdditionFailed",
                "orders.general.message.reconciliationStatusAdditionFailed",
            ]
        )
    }

    /// 驗證新增還在進行時沒有失敗說明
    @Test("新增還在進行時沒有失敗說明")
    func addOptionFailureMessage_新增進行中_沒有說明() {
        // Given
        let option = OrderEditAddOption(
            Shared.OrderEditAddOption(kind: .CATEGORY, form: makeAddForm(problem: nil))
        )

        // When
        let viewState = OrderEditViewState.makeSample(addOption: option)

        // Then
        #expect(
            option == OrderEditAddOption(
                kind: .category,
                name: "新選項",
                isSaving: true,
                hasFailed: false
            )
        )
        #expect(viewState.addOptionFailureMessage == nil)
        #expect(!viewState.isPresentingModal)
    }

    /// 驗證四種主檔沒有新增成功時，新增選項頁各有自己的說明
    @Test("新增失敗時頁面說明各種類的原因")
    func problemNotice_四種主檔新增失敗_各有自己的說明() {
        // Given
        let options = OrderEditOptionKind.allCases.map {
            OrderEditAddOption(kind: $0, hasFailed: true)
        }

        // When
        let notices = options.map {
            $0.problemNotice(locale: AppLanguage.traditionalChinese.locale)
        }

        // Then
        #expect(
            notices == [
                BLFormProblemNotice(reason: .saveFailed, message: "訂單來源新增失敗，請稍後再試。"),
                BLFormProblemNotice(reason: .saveFailed, message: "商品類別新增失敗，請稍後再試。"),
                BLFormProblemNotice(reason: .saveFailed, message: "付款方式新增失敗，請稍後再試。"),
                BLFormProblemNotice(reason: .saveFailed, message: "對帳狀態新增失敗，請稍後再試。"),
            ]
        )
    }

    /// 驗證沒有失敗時新增選項頁沒有說明可以捲動與朗讀
    @Test("沒有失敗時新增選項頁沒有說明")
    func problemNotice_尚未失敗_沒有說明() {
        // Given
        let option = OrderEditAddOption(kind: .category, isSaving: true, hasFailed: false)

        // When
        let notice = option.problemNotice(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(notice == nil)
    }

    /// 驗證沒有存成功的四種原因各有自己的說明
    @Test("新增或修改失敗、合併失敗、照片無法使用與選項沒有新增各有說明")
    func problem_四種原因_各有自己的說明() {
        // Given
        let problems = Shared.OrderEditProblem.allCases

        // When
        let mapped = problems.map { OrderEditProblem($0) }

        // Then
        #expect(mapped == [.saveFailed, .mergeFailed, .photoUnavailable, .optionNotAdded])
        #expect(
            mapped.map(\.message.key) == [
                "orders.general.message.orderSaveFailed",
                "orders.general.message.mergedOrderSaveFailed",
                "orders.edit.message.photoUnavailable",
                "orders.edit.message.optionNotAdded",
            ]
        )
    }

    /// 驗證選擇器、捨棄確認、失敗原因與選項讀取失敗都由共用模組的狀態帶入
    @Test("選擇器與各種提示由共用模組的狀態帶入")
    @MainActor
    func init_各種提示_逐一對映() {
        // Given
        let state = Shared.OrderEditState(
            content: Shared.OrderEditContent(
                phase: Shared.OrderEditPhase.Editing.shared,
                isNewOrder: false,
                editor: nil,
                presentedPicker: .CURRENCY,
                addOption: nil,
                isDiscardConfirmationPresented: true,
                problem: .SAVE_FAILED,
                isReferenceLoadFailed: true
            )
        )

        // When
        let viewState = OrderEditViewState(state, reader: reader)

        // Then
        #expect(
            viewState == .makeSample(
                isNewOrder: false,
                editor: nil,
                presentedPicker: .currency,
                isDiscardConfirmationPresented: true,
                problem: .saveFailed,
                isReferenceLoadFailed: true
            )
        )
    }

    /// 驗證導覽標題分辨新訂單與既有訂單
    ///
    /// - Parameters:
    ///   - isNewOrder: 是否會存成新的訂單
    ///   - expected: 預期標題
    @Test("標題分辨新訂單與既有訂單", arguments: zip([true, false], ["新訂單", "編輯訂單"]))
    func title_新訂單與既有訂單_顯示各自的標題(isNewOrder: Bool, expected: String) {
        // Given
        let viewState = OrderEditViewState.makeSample(isNewOrder: isNewOrder)

        // When
        let title = AppLanguage.traditionalChinese.resolve(viewState.title)

        // Then
        #expect(title == expected)
    }

    /// 驗證只有可以編輯而且共用模組判斷可以儲存時才能按儲存，儲存途中與儲存後都不能再按
    @Test("可以編輯而且內容完整時才能儲存")
    func canSave_各個階段_只有編輯中可以儲存() {
        // Given
        var editor = OrderEditEditor.sample
        editor.flags.canSave = true
        let phases: [OrderEditViewState.Phase] = [
            .loading,
            .editing,
            .saving,
            .saved,
            .conflict(fields: []),
        ]

        // When
        let canSave = phases.map { phase in
            OrderEditViewState.makeSample(phase: phase, editor: editor).canSave
        }
        let isSaving = phases.map { phase in
            OrderEditViewState.makeSample(phase: phase, editor: editor).isSaving
        }

        // Then
        #expect(canSave == [false, true, false, false, false])
        #expect(isSaving == [false, false, true, true, false])
        #expect(!OrderEditViewState.makeSample().canSave)
    }

    // spectra-scenario: sheet-dismissal-safeguard / Dirty edit sheet resists swipe-to-dismiss
    // spectra-scenario: sheet-dismissal-safeguard / Clean edit sheet dismisses freely
    /// 驗證下滑關閉依共用模組的判斷阻擋，還沒有內容時不阻擋
    @Test("下滑關閉依共用模組的判斷阻擋")
    func isDismissDisabled_有無修改_依共用模組的判斷() {
        // Given
        var editor = OrderEditEditor.sample
        editor.flags.isDismissalBlocked = true
        let viewStates: [OrderEditViewState] = [
            .makeSample(),
            .makeSample(editor: editor),
            .makeSample(phase: .loading, editor: nil),
        ]

        // When
        let isDisabled = viewStates.map(\.isDismissDisabled)

        // Then
        #expect(isDisabled == [false, true, false])
    }

    /// 驗證捨棄確認與存檔失敗算這個畫面自己的對話框，推入的選擇器與新增選項頁不算
    @Test("捨棄確認與失敗說明算對話框，推入的畫面不算")
    func isPresentingModal_各種呈現_只算自己的對話框() {
        // Given
        let viewStates: [OrderEditViewState] = [
            .makeSample(),
            .makeSample(presentedPicker: .category),
            .makeSample(isDiscardConfirmationPresented: true),
            .makeSample(problem: .mergeFailed),
            .makeSample(addOption: OrderEditAddOption(kind: .category, hasFailed: true)),
        ]

        // When
        let isPresenting = viewStates.map(\.isPresentingModal)

        // Then
        #expect(isPresenting == [false, false, true, true, false])
    }

    /// 驗證衝突時不顯示儲存鈕與關閉鈕，只能關閉的階段只留下關閉鈕
    @Test("衝突與只能關閉的階段不顯示儲存鈕")
    func phase_工具列按鈕_依階段顯示() {
        // Given
        let phases: [OrderEditViewState.Phase] = [
            .loading,
            .editing,
            .saving,
            .saved,
            .closed,
            .missing,
            .loadFailed,
            .deleted,
            .sourcesChanged,
            .conflict(fields: []),
        ]

        // When
        let buttons = phases.map { [$0.showsCloseButton, $0.showsSaveButton] }

        // Then
        #expect(
            buttons == [
                [true, true],
                [true, true],
                [true, true],
                [true, true],
                [true, true],
                [true, false],
                [true, false],
                [true, false],
                [true, false],
                [false, false],
            ]
        )
    }
}

// MARK: - Nested Types

private extension OrderEditViewStateTests {

    /// 訂單表單在共用模組的型別
    typealias Shared = SharedPresentation.orderedit
}

// MARK: - Private Method

private extension OrderEditViewStateTests {

    /// 建立指定階段的表單狀態
    ///
    /// - Parameters:
    ///   - phase: 表單的階段
    ///   - editor: 表單內容
    /// - Returns: 共用模組的表單狀態
    func makeState(
        phase: any Shared.OrderEditPhase,
        editor: Shared.OrderEditEditor? = nil
    ) -> Shared.OrderEditState {
        Shared.OrderEditState(
            content: Shared.OrderEditContent(
                phase: phase,
                isNewOrder: true,
                editor: editor,
                presentedPicker: nil,
                addOption: nil,
                isDiscardConfirmationPresented: false,
                problem: nil,
                isReferenceLoadFailed: false
            )
        )
    }

    /// 建立每個欄位的值都不同的表單
    ///
    /// - Parameters:
    ///   - chargedAmount: 收款金額的字串
    ///   - flags: 表單的條件；`nil` 時只有無卡折抵超過上限成立
    /// - Returns: 共用模組的表單
    func makeEditor(
        chargedAmount: String = "5.5",
        flags: Shared.OrderEditFlags? = nil
    ) -> Shared.OrderEditEditor {
        Shared.OrderEditEditor(
            form: makeForm(chargedAmount: chargedAmount),
            options: Shared.OrderEditOptions(
                orderSources: ["官網"],
                categories: ["美妝"],
                paymentMethods: ["信用卡"],
                reconciliationStatuses: ["未對帳"],
                campaigns: ["四月韓國團"],
                currencyCodes: ["JPY", "TWD"],
                statuses: [
                    SharedPresentation.OrderStatusOption(status: .QUOTING),
                    SharedPresentation.OrderStatusOption(status: .SHIPPING),
                ],
                feeItems: ["包材費"]
            ),
            flags: flags ?? makeFlags(truePosition: 4),
            photos: Shared.OrderEditPhotoSection(
                photos: [],
                maximumCount: 5,
                remainingCount: 5,
                failedImportCount: 0,
                unavailableCount: 0,
                isImporting: false
            ),
            originalDisplayId: "BL-2604-018"
        )
    }

    /// 建立每個欄位的值都不同的輸入內容
    ///
    /// - Parameter chargedAmount: 收款金額的字串
    /// - Returns: 共用模組的輸入內容
    func makeForm(chargedAmount: String = "5.5") -> Shared.OrderEditForm {
        Shared.OrderEditForm(
            customerName: "陳美惠",
            orderSource: "官網",
            categories: ["美妝", "服飾"],
            status: .SHIPPING,
            currencyCode: "JPY",
            dateEpochMillis: 1_777_507_200_000,
            paymentMethod: "信用卡",
            reconciliationStatus: "未對帳",
            campaignNames: ["四月韓國團"],
            paymentReceiptStatus: .RECEIVED,
            itemCost: makeNumber("1"),
            domesticShipping: makeNumber("2"),
            internationalShipping: makeNumber("3"),
            foreignDomesticShipping: makeNumber("4"),
            chargedAmount: makeNumber(chargedAmount),
            cardlessDeductionAmount: makeNumber("6"),
            cardlessSupplementAmount: makeNumber("7"),
            items: [
                Shared.OrderEditItem(
                    id: "item-1",
                    name: "保濕化妝水",
                    quantity: makeNumber("2"),
                    unitPrice: makeNumber("580")
                ),
            ],
            sourceFees: [makeFee(name: "平台手續費", calculation: .RATE, value: "4.56")],
            otherFees: [makeFee(name: "包材費", calculation: .FIXED_AMOUNT, value: "30")],
            notes: "改寄超商"
        )
    }

    /// `makeForm()` 對映後的內容
    ///
    /// - Returns: 每個欄位都有值的表單內容
    func makeExpectedForm() -> OrderEditForm {
        OrderEditForm(
            customerName: "陳美惠",
            orderSource: "官網",
            categories: ["美妝", "服飾"],
            status: .shipping,
            currencyCode: "JPY",
            date: Date(timeIntervalSince1970: 1_777_507_200),
            paymentMethod: "信用卡",
            reconciliationStatus: "未對帳",
            campaignNames: ["四月韓國團"],
            paymentReceiptStatus: .received,
            itemCost: 1,
            domesticShipping: 2,
            internationalShipping: 3,
            foreignDomesticShipping: 4,
            chargedAmount: Decimal(literal: "5.5"),
            cardlessDeductionAmount: 6,
            cardlessSupplementAmount: 7,
            items: [
                OrderEditItem(id: "item-1", name: "保濕化妝水", quantity: 2, unitPrice: 580),
            ],
            sourceFees: [
                OrderEditFee(name: "平台手續費", calculation: .rate, value: Decimal(literal: "4.56")),
            ],
            otherFees: [OrderEditFee(name: "包材費", calculation: .fixedAmount, value: 30)],
            notes: "改寄超商"
        )
    }

    /// 建立只有一個條件成立的條件
    ///
    /// - Parameter truePosition: 成立的條件在宣告裡的位置
    /// - Returns: 共用模組的條件
    func makeFlags(truePosition: Int) -> Shared.OrderEditFlags {
        Shared.OrderEditFlags(
            isDirty: truePosition == 0,
            canSave: truePosition == 1,
            hasRequiredFields: truePosition == 2,
            isCardless: truePosition == 3,
            isCardlessDeductionExceeded: truePosition == 4,
            showsReconciliationStatus: truePosition == 5,
            needsPaymentMethodSelection: truePosition == 6,
            isPaymentMethodSelectable: truePosition == 7,
            isMergeContext: truePosition == 8,
            hasSourceFeeRate: truePosition == 9,
            hasOtherFeeRate: truePosition == 10,
            isDismissalBlocked: truePosition == 11,
            isAddingInBackground: truePosition == 12
        )
    }

    /// 建立一筆費用
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - calculation: 計算方式
    ///   - value: 數值的字串
    /// - Returns: 共用模組的費用
    func makeFee(
        name: String,
        calculation: SharedCoreModel.FeeCalculation,
        value: String
    ) -> Shared.OrderEditFee {
        Shared.OrderEditFee(
            name: name,
            calculation: calculation,
            rateBase: .CHARGED_AMOUNT,
            value: makeNumber(value),
            origin: .OTHER
        )
    }

    /// 建立文字與數值相同的數字欄位
    ///
    /// - Parameter text: 十進位字串
    /// - Returns: 共用模組的數字欄位
    func makeNumber(_ text: String) -> Shared.OrderEditNumber {
        Shared.OrderEditNumber(text: text, value: text)
    }

    /// 建立已經送出的主檔新增表單
    ///
    /// - Parameter problem: 沒有新增成功的原因
    /// - Returns: 共用模組的新增表單
    func makeAddForm(
        problem: SharedPresentation.lookups.LookupFormProblem?
    ) -> SharedPresentation.lookups.LookupAddForm {
        SharedPresentation.lookups.LookupAddForm(
            hasClassification: false,
            name: "新選項",
            isCardless: false,
            isBankTransfer: false,
            isSaving: problem == nil,
            isDiscardConfirmationPresented: false,
            problem: problem
        )
    }
}
