//
//  OrderEditPickerDestination.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 訂單選項與照片檢視的導覽目的地
struct OrderEditPickerDestination: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 目前呈現的選擇器或照片檢視路徑
    let route: OrderEditRoute

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

    /// 讀取並核對照片
    let photoLoader: OrderPhotoLoader

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 單選完成；共用 Store 會關閉它開啟的選擇器，宿主自己留著的選擇器由宿主關閉
    let onSelectionFinished: () -> Void

    /// 新增選擇器裡填好的主檔選項
    let onAddOption: (_ draft: OrderEditOptionDraft) -> Void

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        switch route {
        case .picker(let picker):
            pickerSheet(for: picker)

        case .photoViewer(let index):
            // 照片與選項共用導覽堆疊，返回時由宿主的路徑綁定清空
            OrderPhotoViewer(
                references: editor.photos.photos.map(\.reference),
                initialIndex: index,
                loader: photoLoader
            )
        }
    }
}

// MARK: - Private Views

private extension OrderEditPickerDestination {

    /// 依種類建立嵌入式選項選擇器
    ///
    /// - Parameter picker: 要顯示的選擇器
    /// - Returns: 對應的選擇器
    @ViewBuilder
    func pickerSheet(for picker: OrderEditPicker) -> some View {
        switch picker {
        case .orderSource:
            orderSourcePicker

        case .category:
            categoryPicker

        case .campaign:
            campaignPicker

        case .paymentMethod:
            paymentMethodPicker

        case .reconciliationStatus:
            reconciliationStatusPicker

        case .currency:
            currencyPicker

        case .feeItem:
            feeItemPicker
        }
    }

    /// 訂單來源，可以新增
    var orderSourcePicker: some View {
        OptionPickerSheet(
            title: "orders.edit.label.selectOrderSource",
            options: editor.options.orderSources,
            selection: .single(
                selected: editor.form.orderSource,
                onSelect: {
                    select(OrderEditIntent.OrderSourceSelected(name: $0))
                }
            ),
            addition: .prompt(
                .init(
                    buttonTitle: "orders.edit.label.addSource",
                    title: "orders.edit.label.addOrderSource",
                    message: "orders.edit.message.enterNewOrder",
                    placeholder: "orders.edit.label.sourceName"
                )
            ) {
                onAddOption(OrderEditOptionDraft(kind: .orderSource, name: $0))
            },
            emptyState: .init(
                title: "orders.edit.label.sources",
                description: "orders.edit.message.addFirstOrder"
            ),
            isEmbedded: true,
            dismissesAfterSelection: false
        )
    }

    /// 商品類別，可以新增；合併時可以選多個
    var categoryPicker: some View {
        OptionPickerSheet(
            title: "orders.list.label.category1",
            options: editor.options.categories,
            selection: categorySelection,
            addition: .prompt(
                .init(
                    buttonTitle: "orders.edit.label.addCategory",
                    title: "orders.edit.label.addItemCategory",
                    message: "orders.edit.message.enterNewProduct",
                    placeholder: "orders.edit.label.categoryName"
                )
            ) {
                onAddOption(OrderEditOptionDraft(kind: .category, name: $0))
            },
            emptyState: .init(
                title: "orders.edit.label.categories",
                description: "orders.edit.message.addFirstCategory"
            ),
            isEmbedded: true,
            dismissesAfterSelection: false
        )
    }

    /// 合併訂單使用的開團，可以選多個
    var campaignPicker: some View {
        OptionPickerSheet(
            title: "orders.edit.label.selectCampaigns",
            options: editor.options.campaigns,
            selection: .multiple(selections: Set(editor.form.campaignNames)) {
                send(OrderEditIntent.CampaignToggled(name: $0))
            },
            emptyState: .init(
                title: "orders.edit.label.campaigns",
                description: "orders.edit.message.createCampaignCampaigns"
            ),
            isEmbedded: true
        )
    }

    /// 付款方式，可以連同無卡與匯款分類一起新增
    var paymentMethodPicker: some View {
        OptionPickerSheet(
            title: "orders.list.label.selectPaymentMethod",
            options: editor.options.paymentMethods,
            selection: .single(
                selected: editor.form.paymentMethod,
                onSelect: {
                    select(OrderEditIntent.PaymentMethodSelected(name: $0))
                }
            ),
            addition: .paymentMethod(
                .init(
                    buttonTitle: "orders.edit.label.addPaymentMethod",
                    title: "orders.edit.label.addPaymentMethod",
                    message: "orders.edit.message.enterNewPayment",
                    placeholder: "orders.detail.label.paymentMethodName"
                )
            ) { name, isCardless, isBankTransfer in
                onAddOption(
                    OrderEditOptionDraft(
                        kind: .paymentMethod,
                        name: name,
                        isCardless: isCardless,
                        isBankTransfer: isBankTransfer
                    )
                )
            },
            emptyState: .init(
                title: "orders.edit.label.paymentMethods",
                description: "orders.edit.message.addFirstPayment"
            ),
            isEmbedded: true,
            dismissesAfterSelection: false
        )
    }

    /// 對帳狀態，可以新增
    var reconciliationStatusPicker: some View {
        OptionPickerSheet(
            title: "orders.edit.label.reconciliationStatus2",
            options: editor.options.reconciliationStatuses,
            selection: .single(
                selected: editor.form.reconciliationStatus,
                onSelect: {
                    select(OrderEditIntent.ReconciliationStatusSelected(name: $0))
                }
            ),
            addition: .prompt(
                .init(
                    buttonTitle: "orders.edit.label.addStatus",
                    title: "orders.edit.label.addStatus",
                    message: "orders.edit.message.enterNewReconciliation",
                    placeholder: "orders.edit.label.reconciliationStatusName"
                )
            ) {
                onAddOption(OrderEditOptionDraft(kind: .reconciliationStatus, name: $0))
            },
            emptyState: .init(
                title: "orders.edit.label.reconciliationStatuses",
                description: "orders.edit.message.addFirstReconciliation"
            ),
            isEmbedded: true,
            dismissesAfterSelection: false
        )
    }

    /// 幣別，可以用代碼或名稱搜尋
    var currencyPicker: some View {
        OptionPickerSheet(
            title: "orders.edit.label.selectCurrency",
            options: editor.options.currencyCodes,
            selection: .single(
                selected: editor.form.currencyCode,
                onSelect: {
                    select(OrderEditIntent.CurrencySelected(code: $0))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.currenciesAvailable",
                description: "orders.edit.message.internetConnectionRequired"
            ),
            labeling: CurrencyDisplayName.optionLabeling(locale: locale),
            isSearchEnabled: true,
            isEmbedded: true,
            dismissesAfterSelection: false
        )
    }

    /// 還沒加入這張訂單的費用項目，選了就加入其他成本
    var feeItemPicker: some View {
        OptionPickerSheet(
            title: "orders.lookup.label.feeItem",
            options: editor.options.feeItems,
            selection: .single(
                selected: "",
                onSelect: {
                    select(OrderEditIntent.FeeItemSelected(name: $0))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.feeItems",
                description: "orders.edit.message.noAddableFeeItems"
            ),
            isEmbedded: true,
            dismissesAfterSelection: false
        )
    }
}

// MARK: - Nested Types

private extension OrderEditPickerDestination {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderEditIntent = SharedPresentation.orderedit.OrderEditIntent
}

// MARK: - Private Method

private extension OrderEditPickerDestination {

    /// 送出單選的結果並通知宿主返回表單
    ///
    /// - Parameter intent: 選取結果的意圖
    func select(_ intent: any SharedPresentation.orderedit.OrderEditIntent) {
        send(intent)
        onSelectionFinished()
    }

    /// 合併時使用多選模式，其餘情境使用單選
    var categorySelection: OptionPickerSheet.Selection {
        if editor.flags.isMergeContext {
            return .multiple(selections: Set(editor.form.categories)) {
                send(OrderEditIntent.CategoryToggled(name: $0))
            }
        }
        return .single(
            selected: editor.form.categories.first ?? "",
            onSelect: {
                select(OrderEditIntent.CategorySelected(name: $0))
            }
        )
    }
}

// MARK: - Preview

#if DEBUG

#Preview {
    NavigationStack {
        OrderEditPickerDestination(
            route: .picker(.orderSource),
            editor: .sample,
            photoLoader: .fixed(),
            send: { _ in },
            onSelectionFinished: {},
            onAddOption: { _ in }
        )
    }
}

#endif
