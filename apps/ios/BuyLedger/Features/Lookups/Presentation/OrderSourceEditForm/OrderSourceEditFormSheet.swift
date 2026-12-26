//
//  OrderSourceEditFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 編輯訂單來源的表單 sheet，名稱、費用、接受的付款方式、焦點與確認框由共用 Store 的宿主持有
struct OrderSourceEditFormSheet: View {

    // MARK: - Properties

    /// App 語言的 `locale`，用來解析朗讀的文字
    @Environment(\.locale) private var locale

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 費用數值欄的最小寬度，隨字級放大，容得下七位數
    @ScaledMetric(relativeTo: .body) private var feeValueMinWidth: CGFloat = 80

    /// 輸入欄的鍵盤焦點
    ///
    /// - Note: 實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: OrderSourceManagementViewState.FocusedField?

    /// 訂單來源管理共用 Store 的宿主，提供表單的值、焦點與輸入元件的綁定
    let host: OrderSourceManagementStoreFactory.Host

    /// 呈現 sheet 時的表單；Store 清掉表單後，關閉動畫期間仍顯示它
    let presentedForm: OrderSourceEditForm

    /// 把使用者的操作交給訂單來源管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.ordersources.OrderSourceManagementIntent
    ) -> Void

    // MARK: - Body

    /// 呈現訂單來源表單，取消、捨棄與送出都交給共用 Store 處理
    var body: some View {
        NavigationStack {
            formContent
        }
        // 有未儲存變更時阻擋下滑關閉，避免草稿靜默遺失；取消鍵改以彈窗確認
        .interactiveDismissDisabled(form.isDismissDisabled)
        .alert(
            "orders.list.label.discardChanges",
            isPresented: isDiscardConfirmationPresented
        ) {
            discardButtons
        } message: {
            Text("orders.lookup.message.itemHasUnsaved")
        }
        .alert(
            "orders.lookup.label.orderSourceMergeTitle",
            isPresented: isMergeConfirmationPresented
        ) {
            mergeButtons
        } message: {
            Text("orders.lookup.message.orderSourceMergeNotice")
        }
    }
}

// MARK: - Private Views

private extension OrderSourceEditFormSheet {

    /// 表單內容：名稱、自身費用、接受的付款方式與各自的費用，以及送出被擋下的原因
    @ViewBuilder
    var formContent: some View {
        Form {
            nameSection

            orderSourceFeeSection

            ForEach(form.acceptedPaymentMethods) {
                acceptedPaymentMethodSection($0)
            }

            addAcceptedPaymentMethodSection

            if let rejection = form.rejection {
                Section {
                    Text(rejection.message)
                        .foregroundStyle(LKColor.dangerInk)
                        .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.problemMessage)
                        .id(BLFormProblemNotice.Row.rejection)
                }
            }

            if let problem = form.problem {
                LookupFormProblemSection(
                    problem: problem,
                    saveFailedMessage: form.saveFailedMessage
                ) {
                    send(OrderSourceManagementIntent.LatestContentRequested.shared)
                }
            }
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.interactively)
        .sharedFocus($focusedField, host: host)
        .blFormProblemFeedback(form.problemNotice(locale: locale))
        .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.root)
        .navigationTitle(Text("orders.lookup.label.editOrderSource"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            formToolbar
        }
    }

    /// 名稱欄
    var nameSection: some View {
        Section {
            BLTextField(
                LookupCatalogKind.orderSource.nameFieldPlaceholder,
                text: name,
                focus: $focusedField,
                equals: .name
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.nameField)
        }
    }

    /// 訂單來源自身的費用與加入費用的按鈕
    var orderSourceFeeSection: some View {
        Section {
            ForEach(form.fees) {
                orderSourceFeeRow($0)
            }

            Button {
                send(OrderSourceManagementIntent.FeeAddTapped.shared)
            } label: {
                Label("orders.lookup.label.addFee", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(!form.canAddFee)
            .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.addFeeButton)
        } header: {
            Text("orders.lookup.label.orderSourceFees")
        } footer: {
            Text("orders.lookup.message.feeItemValueHint")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// 組出訂單來源自身的一列費用
    ///
    /// - Parameter row: 費用列
    /// - Returns: 費用列
    func orderSourceFeeRow(_ row: OrderSourceFeeRow) -> some View {
        feeRow(
            row,
            field: .orderSourceFee(feeItemName: row.feeItemName),
            pickerIdentifier: BLAccessibilityID.OrderSourceEdit.feeItemPicker(index: row.index),
            valueIdentifier: BLAccessibilityID.OrderSourceEdit.feeValueField(index: row.index),
            deleteIdentifier: BLAccessibilityID.OrderSourceEdit.feeDeleteButton(index: row.index)
        ) {
            OrderSourceManagementIntent.FeeItemSelected(previous: row.feeItemName, selected: $0)
        } value: {
            OrderSourceManagementIntent.FeeValueChanged(
                feeItemName: row.feeItemName,
                value: CanonicalDecimal($0).text
            )
        } removal: {
            OrderSourceManagementIntent.FeeRemoved(feeItemName: row.feeItemName)
        }
    }

    /// 組出一個接受的付款方式區段：付款方式選單、它底下的費用與刪除鈕
    ///
    /// - Parameter method: 付款方式區段
    /// - Returns: 付款方式的區段
    func acceptedPaymentMethodSection(_ method: AcceptedPaymentMethodRow) -> some View {
        Section {
            Picker(selection: paymentMethodSelection(method)) {
                ForEach(method.options, id: \.self) {
                    Text(verbatim: $0)
                        .tag($0)
                }
            } label: {
                Text("orders.list.label.paymentMethod")
            }
            .accessibilityIdentifier(
                BLAccessibilityID.OrderSourceEdit.paymentMethodPicker(index: method.index)
            )

            ForEach(method.fees) {
                paymentFeeRow($0, paymentMethodName: method.paymentMethodName)
            }

            Button {
                send(
                    OrderSourceManagementIntent.PaymentFeeAddTapped(
                        paymentMethodName: method.paymentMethodName
                    )
                )
            } label: {
                Label("orders.lookup.label.addFee", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(!method.canAddFee)
            .accessibilityIdentifier(
                BLAccessibilityID.OrderSourceEdit.addPaymentFeeButton(index: method.index)
            )

            Button(role: .destructive) {
                send(
                    OrderSourceManagementIntent.PaymentMethodRemoved(
                        paymentMethodName: method.paymentMethodName
                    )
                )
            } label: {
                Label("common.action.button.delete", systemImage: "trash")
                    .labelStyle(.titleAndIcon)
            }
        } header: {
            Text(verbatim: method.paymentMethodName)
        }
    }

    /// 組出某個付款方式底下的一列費用
    ///
    /// - Parameters:
    ///   - row: 費用列
    ///   - paymentMethodName: 所屬的付款方式名稱
    /// - Returns: 費用列
    func paymentFeeRow(_ row: OrderSourceFeeRow, paymentMethodName: String) -> some View {
        feeRow(
            row,
            field: .paymentFee(
                paymentMethodName: paymentMethodName,
                feeItemName: row.feeItemName
            ),
            pickerIdentifier: BLAccessibilityID.OrderSourceEdit.paymentFeeItemPicker(
                index: row.index
            ),
            valueIdentifier: BLAccessibilityID.OrderSourceEdit.paymentFeeValueField(
                index: row.index
            ),
            deleteIdentifier: BLAccessibilityID.OrderSourceEdit.paymentFeeDeleteButton(
                index: row.index
            )
        ) {
            OrderSourceManagementIntent.PaymentFeeItemSelected(
                paymentMethodName: paymentMethodName,
                previous: row.feeItemName,
                selected: $0
            )
        } value: {
            OrderSourceManagementIntent.PaymentFeeValueChanged(
                paymentMethodName: paymentMethodName,
                feeItemName: row.feeItemName,
                value: CanonicalDecimal($0).text
            )
        } removal: {
            OrderSourceManagementIntent.PaymentFeeRemoved(
                paymentMethodName: paymentMethodName,
                feeItemName: row.feeItemName
            )
        }
    }

    /// 組出一列費用：費用項目選單、數值欄與刪除鈕；數值依費用項目的算法以百分比或 TWD 輸入
    ///
    /// 輔助使用的字級上下排列，選單文字與數值才不會被擠到截斷
    ///
    /// - Parameters:
    ///   - row: 費用列
    ///   - field: 數值欄的焦點值
    ///   - pickerIdentifier: 費用項目選單的無障礙識別碼
    ///   - valueIdentifier: 數值欄的無障礙識別碼
    ///   - deleteIdentifier: 刪除鈕的無障礙識別碼
    ///   - selection: 把改選的費用項目名稱包成意圖
    ///   - value: 把輸入的數值包成意圖
    ///   - removal: 建立刪除這一列的意圖
    /// - Returns: 費用列
    func feeRow(
        _ row: OrderSourceFeeRow,
        field: OrderSourceManagementViewState.FocusedField,
        pickerIdentifier: String,
        valueIdentifier: String,
        deleteIdentifier: String,
        selection: @escaping MakeIntent<String>,
        value: @escaping MakeIntent<Decimal>,
        removal: @escaping @MainActor () -> any OrderSourceManagementIntent
    ) -> some View {
        feeRowLayout {
            Picker(
                selection: Binding {
                    row.feeItemName
                } set: {
                    send(selection($0))
                }
            ) {
                ForEach(row.options, id: \.self) {
                    Text(verbatim: $0)
                        .tag($0)
                }
            } label: {
                Text("orders.lookup.label.feeItem")
            }
            .labelsHidden()
            .layoutPriority(1)
            .accessibilityIdentifier(pickerIdentifier)

            feeValueField(row, field: field, send: value)
                .frame(minWidth: feeValueMinWidth)
                .accessibilityIdentifier(valueIdentifier)

            Button(role: .destructive) {
                send(removal())
            } label: {
                Image(systemName: "minus.circle")
                    .frame(minWidth: LKSize.tapMinIos, minHeight: LKSize.tapMinIos)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("common.action.button.delete"))
            .accessibilityIdentifier(deleteIdentifier)
        }
    }

    /// 組出一列費用的數值欄；數值讀不懂時顯示「—」，不提供編輯
    ///
    /// - Parameters:
    ///   - row: 費用列
    ///   - field: 數值欄的焦點值
    ///   - makeIntent: 把輸入的數值包成意圖
    /// - Returns: 數值欄或「—」
    @ViewBuilder
    func feeValueField(
        _ row: OrderSourceFeeRow,
        field: OrderSourceManagementViewState.FocusedField,
        send makeIntent: @escaping MakeIntent<Decimal>
    ) -> some View {
        if let value = row.value {
            BLNumberField(
                "orders.lookup.label.feeValue",
                value: host.binding(
                    // 這一列移除或改選之前的最後一次讀取，維持最後的數值，不當成 0
                    { currentValue(of: field, in: $0.form?.editing) ?? value },
                    send: makeIntent
                ),
                format: .number.precision(.fractionLength(0...2)).grouping(.never),
                focus: $focusedField,
                equals: field
            )
            .keyboardType(.decimalPad)
        } else {
            Text(verbatim: "—")
                .accessibilityLabel(Text("orders.lookup.label.feeValue"))
                .accessibilityValue(Text(verbatim: "—"))
        }
    }

    /// 加入接受的付款方式的按鈕
    var addAcceptedPaymentMethodSection: some View {
        Section {
            Button {
                send(OrderSourceManagementIntent.PaymentMethodAddTapped.shared)
            } label: {
                Label("orders.lookup.label.addAcceptedPaymentMethod", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(!form.canAddAcceptedPaymentMethod)
            .accessibilityIdentifier(
                BLAccessibilityID.OrderSourceEdit.addAcceptedPaymentMethodButton
            )
        }
    }

    /// 取消、儲存與數字鍵盤的完成鍵
    @ToolbarContentBuilder
    var formToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("common.action.cancel") {
                send(OrderSourceManagementIntent.CancelButtonTapped.shared)
            }
            .disabled(form.isSaving)
            .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.cancelButton)
        }

        ToolbarItem(placement: .confirmationAction) {
            Button {
                send(OrderSourceManagementIntent.SaveButtonTapped.shared)
            } label: {
                Image(systemName: "checkmark")
            }
            .buttonStyle(.borderedProminent)
            .disabled(!form.canSubmit)
            .accessibilityLabel(Text("orders.edit.button.save"))
            .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.saveButton)
        }

        // 費用的數值欄使用數字鍵盤，聚焦時才顯示完成鍵
        if isNumericFieldFocused {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()

                Button {
                    host.focusedField = nil
                } label: {
                    Image(systemName: "checkmark")
                }
                .accessibilityLabel(Text("common.action.button.done"))
                .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
            }
        }
    }

    /// 捨棄確認的捨棄與繼續編輯按鈕
    @ViewBuilder
    var discardButtons: some View {
        Button("orders.list.label.discardChanges", role: .destructive) {
            send(OrderSourceManagementIntent.DiscardConfirmed.shared)
        }

        Button("orders.list.label.keepEditing", role: .cancel) {}
    }

    /// 合併確認的合併與取消按鈕
    @ViewBuilder
    var mergeButtons: some View {
        Button("orders.lookup.label.mergeConfirm") {
            send(OrderSourceManagementIntent.MergeConfirmed.shared)
        }

        Button("common.action.cancel", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension OrderSourceEditFormSheet {

    /// 這個表單送給共用 Store 的意圖
    typealias OrderSourceManagementIntent
        = SharedPresentation.lookups.ordersources.OrderSourceManagementIntent

    /// 把輸入元件寫入的值包成意圖
    ///
    /// - Parameter value: 寫入的值
    /// - Returns: 要送出的意圖
    typealias MakeIntent<Value> = @MainActor (_ value: Value) -> any OrderSourceManagementIntent
}

// MARK: - Private Method

private extension OrderSourceEditFormSheet {

    /// 目前的表單；Store 已經清掉時是呈現 sheet 時的內容
    var form: OrderSourceEditForm {
        host.viewState.form?.editing ?? presentedForm
    }

    /// 目前聚焦的欄位是否為費用的數值欄，名稱欄使用一般鍵盤
    var isNumericFieldFocused: Bool {
        switch host.focusedField {
        case .orderSourceFee, .paymentFee:
            return true

        case .name, nil:
            return false
        }
    }

    /// 費用列的排列：一般字級左右並排，輔助使用的字級上下排列
    var feeRowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout())
    }

    /// 名稱欄的綁定
    var name: Binding<String> {
        host.binding(
            { ($0.form?.editing ?? presentedForm).name },
            send: { OrderSourceManagementIntent.NameChanged(name: $0) }
        )
    }

    /// 捨棄確認的呈現綁定；選擇捨棄時 Store 已經清掉表單，只在繼續編輯時通知
    var isDiscardConfirmationPresented: Binding<Bool> {
        confirmation(
            { $0.isDiscardConfirmationPresented },
            cancel: { OrderSourceManagementIntent.DiscardCancelled.shared }
        )
    }

    /// 合併確認的呈現綁定；選擇合併時 Store 已經開始存檔，只在取消時通知
    var isMergeConfirmationPresented: Binding<Bool> {
        confirmation(
            { $0.isMergeConfirmationPresented },
            cancel: { OrderSourceManagementIntent.MergeCancelled.shared }
        )
    }

    /// 建立付款方式選單的綁定
    ///
    /// - Parameter method: 付款方式區段
    /// - Returns: 改選時送出意圖的綁定
    func paymentMethodSelection(_ method: AcceptedPaymentMethodRow) -> Binding<String> {
        Binding {
            method.paymentMethodName
        } set: {
            send(
                OrderSourceManagementIntent.PaymentMethodSelected(
                    previous: method.paymentMethodName,
                    selected: $0
                )
            )
        }
    }

    /// 讀取數值欄目前的數值
    ///
    /// - Parameters:
    ///   - field: 數值欄的焦點值
    ///   - form: 目前的編輯表單
    /// - Returns: 數值；沒有這一列、數值讀不懂或不是數值欄時為 `nil`
    func currentValue(
        of field: OrderSourceManagementViewState.FocusedField,
        in form: OrderSourceEditForm?
    ) -> Decimal? {
        switch field {
        case .orderSourceFee(let feeItemName):
            return form?.feeValue(of: feeItemName)

        case .paymentFee(let paymentMethodName, let feeItemName):
            return form?.paymentFeeValue(of: feeItemName, under: paymentMethodName)

        case .name:
            return nil
        }
    }

    /// 建立確認框的呈現綁定，確認框仍在詢問時關閉才送出取消
    ///
    /// - Parameters:
    ///   - read: 從表單取出確認框是否呈現
    ///   - makeIntent: 建立取消確認的意圖
    /// - Returns: 確認框的呈現綁定
    func confirmation(
        _ read: @escaping @MainActor (_ form: OrderSourceEditForm) -> Bool,
        cancel makeIntent: @escaping @MainActor () -> any OrderSourceManagementIntent
    ) -> Binding<Bool> {
        Binding {
            // 只看 Store 目前的表單：清掉後不能沿用 `presentedForm`，否則確認框不會關閉
            guard let form = host.viewState.form?.editing else {
                return false
            }
            return read(form)
        } set: { isPresented in
            guard !isPresented, let form = host.viewState.form?.editing, read(form) else {
                return
            }
            send(makeIntent())
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的編輯訂單來源表單
///
/// - Parameter form: 預覽顯示的固定內容
/// - Returns: 編輯訂單來源的表單
@MainActor private func formPreview(_ form: OrderSourceEditForm) -> some View {
    OrderSourceEditFormSheet(
        host: OrderSourceManagementStoreFactory.Handle(
            fixed: .makeSample(form: .editing(form))
        ).host,
        presentedForm: form,
        send: { _ in }
    )
}

#Preview("編輯訂單來源") {
    formPreview(.sample)
}

#Preview("訂單來源已在別處修改") {
    formPreview(.makeSample(name: "蝦皮購物", hasUnsavedChanges: true, problem: .changedElsewhere))
}

#endif
