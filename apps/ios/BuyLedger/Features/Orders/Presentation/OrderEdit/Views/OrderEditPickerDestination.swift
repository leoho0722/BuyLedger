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

    /// 使用者要新增主檔選項，參數是主檔種類
    let onAddOption: (_ kind: OrderEditOptionKind) -> Void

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

        case .addOption:
            // 新增選項頁由表單畫面建立
            EmptyView()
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
                    send(OrderEditIntent.OrderSourceSelected(name: $0))
                }
            ),
            addition: addButton(for: .orderSource),
            emptyState: .init(
                title: "orders.edit.label.noSources",
                description: "orders.edit.message.addFirstOrderSource"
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
            addition: addButton(for: .category),
            emptyState: .init(
                title: "orders.edit.label.noCategories",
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
                title: "orders.edit.label.noCampaigns",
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
                    send(OrderEditIntent.PaymentMethodSelected(name: $0))
                }
            ),
            addition: addButton(for: .paymentMethod),
            emptyState: .init(
                title: "orders.edit.label.noPaymentMethods",
                description: "orders.edit.message.addFirstPaymentMethod"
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
                    send(OrderEditIntent.ReconciliationStatusSelected(name: $0))
                }
            ),
            addition: addButton(for: .reconciliationStatus),
            emptyState: .init(
                title: "orders.edit.label.noReconciliationStatuses",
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
                    send(OrderEditIntent.CurrencySelected(code: $0))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.noCurrencies",
                description: "orders.edit.message.internetConnectionRequired"
            ),
            labeling: CurrencyDisplayName(locale: locale).optionLabeling(),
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
                    send(OrderEditIntent.FeeItemSelected(name: $0))
                }
            ),
            emptyState: .init(
                title: "orders.edit.label.noFeeItems",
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

    /// 選擇器上的新增按鈕，新增表單由表單畫面推入；前一個選項還在寫入時不能按
    ///
    /// - Parameter kind: 要新增的主檔種類
    /// - Returns: 選擇器的新增入口
    func addButton(for kind: OrderEditOptionKind) -> OptionPickerSheet.Addition {
        .button(title: kind.addButtonTitle, isEnabled: !editor.flags.isAddingInBackground) {
            onAddOption(kind)
        }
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
                send(OrderEditIntent.CategorySelected(name: $0))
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
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            send: { _ in },
            onAddOption: { _ in }
        )
    }
}

#endif
