//
//  OrderListViewState+DisplayText.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

// MARK: - Computed Properties

extension OrderListViewState {

    /// 清單標題，多選模式顯示已勾選的筆數
    var navigationTitle: LocalizedStringResource {
        guard isSelecting else {
            return LocalizedStringResource("orders.list.title")
        }
        guard !selectedOrderIDs.isEmpty else {
            return LocalizedStringResource("orders.edit.label.selectOrders")
        }
        return LocalizedStringResource(
            "orders.batch.message.selectedCount",
            defaultValue: "\(selectedOrderIDs.count)"
        )
    }

    /// 通知的內文；沒有通知時為 `nil`
    var noticeMessage: LocalizedStringResource? {
        notice?.message
    }

    /// 刪除確認的內文；沒有等待確認的刪除時為 `nil`
    var deleteConfirmationMessage: LocalizedStringResource? {
        deleteConfirmation?.message
    }
}

// MARK: - Internal Method

extension OrderListViewState {

    /// 已套用的日期、類別與付款方式的摘要，窄版與寬版使用相同的文字
    ///
    /// - Parameter language: 畫面使用的語言
    /// - Returns: 以間隔號連接的條件，類別與付款方式名稱保留原文；都沒有套用時為「全部」
    func filterSummary(language: AppLanguage) -> String {
        var parts: [String] = []
        if datePeriod != .all {
            parts.append(language.resolve(datePeriod.title))
        }
        if selectedCategories.count >= 2 {
            parts.append(
                language.resolve(
                    LocalizedStringResource(
                        "orders.filter.label.categoryCount",
                        defaultValue: "\(selectedCategories.count)"
                    )
                )
            )
        } else if let category = selectedCategories.first {
            parts.append(category)
        }
        if let selectedPaymentMethod {
            parts.append(selectedPaymentMethod)
        }
        return parts.isEmpty
            ? language.resolve(LocalizedStringResource("common.action.label.all"))
            : parts.joined(separator: " · ")
    }

    /// 整合篩選按鈕的標題
    ///
    /// - Parameter language: 畫面使用的語言
    /// - Returns: 「篩選」與已套用條件的摘要
    func unifiedFilterTitle(language: AppLanguage) -> LocalizedStringResource {
        LocalizedStringResource(
            "orders.filter.label.filterSummary",
            defaultValue: "\(filterSummary(language: language))"
        )
    }

    /// 類別篩選按鈕的標題
    ///
    /// - Parameter language: 畫面使用的語言
    /// - Returns: 選取兩項以上時為項數，一項時為類別名稱原文，沒有選取時為「全部」
    func categoryFilterTitle(language: AppLanguage) -> LocalizedStringResource {
        guard selectedCategories.count < 2 else {
            return LocalizedStringResource(
                "orders.filter.label.categoryCountFormat",
                defaultValue: "\(selectedCategories.count)"
            )
        }
        let current = selectedCategories.first
            ?? language.resolve(LocalizedStringResource("common.action.label.all"))
        return LocalizedStringResource(
            "orders.filter.label.categoryFormat",
            defaultValue: "\(current)"
        )
    }

    /// 付款方式篩選按鈕的標題
    ///
    /// - Parameter language: 畫面使用的語言
    /// - Returns: 付款方式名稱原文，沒有選取時為「全部」
    func paymentMethodFilterTitle(language: AppLanguage) -> LocalizedStringResource {
        let current = selectedPaymentMethod
            ?? language.resolve(LocalizedStringResource("common.action.label.all"))
        return LocalizedStringResource(
            "orders.filter.label.paymentMethodFormat",
            defaultValue: "\(current)"
        )
    }
}
