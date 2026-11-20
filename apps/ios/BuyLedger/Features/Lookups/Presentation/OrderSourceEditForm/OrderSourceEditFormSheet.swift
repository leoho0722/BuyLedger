//
//  OrderSourceEditFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import SwiftUI

/// 編輯訂單來源的表單 sheet，名稱、費用、接受的付款方式、焦點與確認框由子 store 持有
struct OrderSourceEditFormSheet: View {

    // MARK: - Properties

    /// 訂單來源表單的 scoped store，草稿與確認框由此讀寫
    @Bindable var store: StoreOf<OrderSourceEditFormFeature>

    /// 目前持有鍵盤焦點的欄位，與 `store.focusedField` 同步
    @FocusState private var focusedField: OrderSourceEditFormFeature.Field?

    // MARK: - Body

    /// 呈現訂單來源表單，取消、捨棄與送出都交給子 store 的 reducer 處理
    var body: some View {
        NavigationStack {
            formContent
        }
        // 有未儲存變更時阻擋下滑關閉，避免草稿靜默遺失；取消鍵改以彈窗確認
        .interactiveDismissDisabled(store.isDirty)
        .alert($store.scope(state: \.$destination, action: \.destination).alert)
    }
}

// MARK: - Private Views

private extension OrderSourceEditFormSheet {

    /// 表單內容：名稱、自身費用、接受的付款方式與各自的費用，以及送出被擋下的原因
    @ViewBuilder
    var formContent: some View {
        Form {
            Section {
                BLTextField(
                    LookupCatalogKind.orderSource.nameFieldPlaceholder,
                    text: $store.draftName,
                    focus: $focusedField,
                    equals: .name
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.nameField)
            }

            Section {
                ForEach(store.state.orderSourceFeeRows) { row in
                    feeRow(
                        row.draft,
                        options: store.state.orderSourceFeeOptions(current: row.id),
                        field: .orderSourceFee(feeItemName: row.id),
                        pickerIdentifier: BLAccessibilityID.OrderSourceEdit.feeItemPicker(
                            index: row.index
                        ),
                        valueIdentifier: BLAccessibilityID.OrderSourceEdit.feeValueField(
                            index: row.index
                        )
                    ) {
                        store.send(
                            .view(.orderSourceFeeItemSelected(previous: row.id, selected: $0))
                        )
                    } onValue: {
                        store.send(
                            .view(.orderSourceFeeValueChanged(feeItemName: row.id, value: $0))
                        )
                    } onRemove: {
                        store.send(.view(.removeOrderSourceFeeButtonTapped(feeItemName: row.id)))
                    }
                }

                Button {
                    store.send(.view(.addOrderSourceFeeButtonTapped))
                } label: {
                    Label("orders.lookup.label.addFee", systemImage: "plus")
                        .labelStyle(.titleAndIcon)
                }
                .disabled(!store.canAddOrderSourceFee)
                .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.addFeeButton)
            } header: {
                Text("orders.lookup.label.orderSourceFees")
            } footer: {
                Text("orders.lookup.message.feeItemValueHint")
                    .blTextStyle(.footnote)
                    .foregroundStyle(.blSecondaryLabel)
            }

            ForEach(store.state.acceptedPaymentMethodRows) {
                acceptedPaymentMethodSection($0)
            }

            Section {
                Button {
                    store.send(.view(.addAcceptedPaymentMethodButtonTapped))
                } label: {
                    Label("orders.lookup.label.addAcceptedPaymentMethod", systemImage: "plus")
                        .labelStyle(.titleAndIcon)
                }
                .disabled(!store.canAddAcceptedPaymentMethod)
                .accessibilityIdentifier(
                    BLAccessibilityID.OrderSourceEdit.addAcceptedPaymentMethodButton
                )
            }

            if let problem = store.problem {
                Section {
                    Text(problem.message)
                        .foregroundStyle(.blRed)
                        .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.problemMessage)
                }
            }
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.interactively)
        .bind($store.focusedField, to: $focusedField)
        .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.root)
        .navigationTitle(Text("orders.lookup.label.editOrderSource"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.action.cancel") {
                    store.send(.view(.cancelButtonTapped))
                }
                .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.cancelButton)
            }

            ToolbarItem(placement: .confirmationAction) {
                Button {
                    store.send(.view(.saveButtonTapped))
                } label: {
                    Image(systemName: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(Text("orders.edit.button.save"))
                .accessibilityIdentifier(BLAccessibilityID.OrderSourceEdit.saveButton)
            }

            // 費用的數值欄位使用數字鍵盤，聚焦時才顯示完成鍵
            if isNumericFieldFocused {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()

                    Button {
                        store.focusedField = nil
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .accessibilityLabel(Text("common.action.button.done"))
                    .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
                }
            }
        }
    }

    /// 組出一列費用：費用項目選單、數值欄位與刪除鈕；數值依費用項目的算法以百分比或 TWD 輸入
    ///
    /// - Parameters:
    ///   - fee: 費用草稿
    ///   - options: 該列可選的費用項目
    ///   - field: 數值欄位的焦點值
    ///   - pickerIdentifier: 費用項目選單的無障礙識別碼
    ///   - valueIdentifier: 數值欄位的無障礙識別碼
    ///   - onSelect: 改選費用項目的處理
    ///   - onValue: 輸入數值的處理
    ///   - onRemove: 刪除該列的處理
    /// - Returns: 費用列
    func feeRow(
        _ fee: OrderSourceFeeDraft,
        options: [FeeItemInfo],
        field: OrderSourceEditFormFeature.Field,
        pickerIdentifier: String,
        valueIdentifier: String,
        onSelect: @escaping (String) -> Void,
        onValue: @escaping (Decimal) -> Void,
        onRemove: @escaping () -> Void
    ) -> some View {
        HStack {
            Picker(
                selection: Binding {
                    fee.feeItemName
                } set: {
                    onSelect($0)
                }
            ) {
                ForEach(options, id: \.name) {
                    Text(verbatim: $0.name)
                        .tag($0.name)
                }
            } label: {
                Text("orders.lookup.label.feeItem")
            }
            .labelsHidden()
            .accessibilityIdentifier(pickerIdentifier)

            BLNumberField(
                "orders.lookup.label.feeValue",
                value: Binding {
                    fee.value
                } set: {
                    onValue($0)
                },
                format: .number.precision(.fractionLength(0...2)).grouping(.never),
                focus: $focusedField,
                equals: field
            )
            .keyboardType(.decimalPad)
            .accessibilityIdentifier(valueIdentifier)

            Button(role: .destructive, action: onRemove) {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("common.action.button.delete"))
        }
    }

    /// 組出一個接受的付款方式區段：付款方式選單、它底下的費用與刪除鈕
    ///
    /// - Parameter section: 付款方式區段，序位與底下費用列由狀態提供
    /// - Returns: 付款方式的區段
    func acceptedPaymentMethodSection(_ section: AcceptedPaymentMethodRow) -> some View {
        let methodName = section.draft.paymentMethodName
        return Section {
            Picker(
                selection: Binding {
                    methodName
                } set: {
                    store.send(
                        .view(.acceptedPaymentMethodSelected(previous: methodName, selected: $0))
                    )
                }
            ) {
                ForEach(store.state.paymentMethodOptions(current: methodName), id: \.name) {
                    Text(verbatim: $0.name)
                        .tag($0.name)
                }
            } label: {
                Text("orders.list.label.paymentMethod")
            }
            .accessibilityIdentifier(
                BLAccessibilityID.OrderSourceEdit.paymentMethodPicker(index: section.index)
            )

            ForEach(section.fees) { row in
                feeRow(
                    row.draft,
                    options: store.state.paymentFeeOptions(
                        paymentMethodName: methodName,
                        current: row.id
                    ),
                    field: .paymentFee(paymentMethodName: methodName, feeItemName: row.id),
                    pickerIdentifier: BLAccessibilityID.OrderSourceEdit.paymentFeeItemPicker(
                        index: row.index
                    ),
                    valueIdentifier: BLAccessibilityID.OrderSourceEdit.paymentFeeValueField(
                        index: row.index
                    )
                ) {
                    store.send(
                        .view(
                            .paymentFeeItemSelected(
                                paymentMethodName: methodName,
                                previous: row.id,
                                selected: $0
                            )
                        )
                    )
                } onValue: {
                    store.send(
                        .view(
                            .paymentFeeValueChanged(
                                paymentMethodName: methodName,
                                feeItemName: row.id,
                                value: $0
                            )
                        )
                    )
                } onRemove: {
                    store.send(
                        .view(
                            .removePaymentFeeButtonTapped(
                                paymentMethodName: methodName,
                                feeItemName: row.id
                            )
                        )
                    )
                }
            }

            Button {
                store.send(.view(.addPaymentFeeButtonTapped(paymentMethodName: methodName)))
            } label: {
                Label("orders.lookup.label.addFee", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(!store.state.canAddPaymentFee(paymentMethodName: methodName))
            .accessibilityIdentifier(
                BLAccessibilityID.OrderSourceEdit.addPaymentFeeButton(index: section.index)
            )

            Button(role: .destructive) {
                store.send(
                    .view(.removeAcceptedPaymentMethodButtonTapped(paymentMethodName: methodName))
                )
            } label: {
                Label("common.action.button.delete", systemImage: "trash")
                    .labelStyle(.titleAndIcon)
            }
        } header: {
            Text(verbatim: methodName)
        }
    }
}

// MARK: - Private Method

private extension OrderSourceEditFormSheet {

    /// 目前聚焦的欄位是否為費用的數值欄位，名稱欄使用一般鍵盤
    var isNumericFieldFocused: Bool {
        switch store.focusedField {
        case .orderSourceFee, .paymentFee:
            true

        case .name, nil:
            false
        }
    }
}

// MARK: - Preview

#Preview("編輯訂單來源") {
    OrderSourceEditFormSheet(
        store: Store(
            initialState: OrderSourceEditFormFeature.State(
                original: OrderSourceInfo(name: "蝦皮", fees: [], acceptedPaymentMethods: []),
                catalog: LookupCatalog()
            )
        ) {
            OrderSourceEditFormFeature()
        }
    )
}
