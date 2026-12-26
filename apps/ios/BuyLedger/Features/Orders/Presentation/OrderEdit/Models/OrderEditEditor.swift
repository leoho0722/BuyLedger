//
//  OrderEditEditor.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 訂單表單可以編輯之後的全部內容
struct OrderEditEditor: Equatable, Sendable {

    // MARK: - Properties

    /// 目前輸入的內容
    var form: OrderEditForm

    /// 各選擇器可以選的項目
    var options: OrderEditOptions

    /// 由共用模組判斷好的條件
    var flags: OrderEditFlags

    /// 照片區段
    var photos: OrderEditPhotoGallery

    /// 正在編輯的訂單的短識別碼；新訂單為 `nil`
    var originalDisplayID: String?
}

// MARK: - Init

extension OrderEditEditor {

    /// 由共用模組的表單建立
    ///
    /// - Parameters:
    ///   - editor: 共用模組的表單
    ///   - reader: 讀取以字串交出的數值
    ///   - photoOrderID: 已存檔的照片所屬的訂單編號
    @MainActor
    init(
        _ editor: SharedPresentation.orderedit.OrderEditEditor,
        reader: SharedFieldReader,
        photoOrderID: String?
    ) {
        self.init(
            form: OrderEditForm(editor.form, reader: reader),
            options: OrderEditOptions(editor.options),
            flags: OrderEditFlags(editor.flags),
            photos: OrderEditPhotoGallery(editor.photos, orderID: photoOrderID),
            originalDisplayID: editor.originalDisplayId
        )
    }
}

// MARK: - Nested Types

extension OrderEditEditor {

    /// 開團選擇列的呈現資料，區分走本地化的未歸團與維持原文的開團名稱
    enum CampaignsDisplayText: Equatable, Sendable {

        /// 尚未歸屬任何開團，由畫面以本地化鍵顯示
        case unassigned

        /// 已選開團名稱，屬使用者資料，畫面以 verbatim 顯示
        ///
        /// - Parameter string: 以頓號串接的開團名稱
        case names(String)
    }
}

// MARK: - Computed Properties

extension OrderEditEditor {

    /// 開團選擇列的呈現資料；未選時為未歸團，已選時帶以頓號串接的原開團名稱
    var campaignsDisplayText: CampaignsDisplayText {
        guard !form.campaignNames.isEmpty else {
            return .unassigned
        }
        return .names(form.campaignNames.formatted(.ideographicCommaList(omitsBlank: false)))
    }

    /// 含幣別代碼的商品明細標題
    var itemDetailsTitle: LocalizedStringResource {
        LocalizedStringResource(
            "orders.edit.label.itemDetailsCurrency",
            defaultValue: "\(form.currencyCode)"
        )
    }
}

#if DEBUG

extension OrderEditEditor {

    /// Preview 與測試使用的空白新訂單
    static var sample: Self {
        Self(
            form: .sample,
            options: .sample,
            flags: .sample,
            photos: .sample,
            originalDisplayID: nil
        )
    }
}

#endif

// MARK: - Internal Method

extension OrderEditEditor {

    /// 完整的訂購日期說明
    ///
    /// - Parameters:
    ///   - timeZone: 畫面使用的時區
    ///   - locale: 畫面目前套用的語言與地區
    /// - Returns: 含完整時間戳參數的本地化資源
    func orderDateTimestampText(timeZone: TimeZone, locale: Locale) -> LocalizedStringResource {
        let timestamp = form.date.formatted(.fullTimestamp(timeZone: timeZone, locale: locale))
        return LocalizedStringResource(
            "orders.edit.label.orderDateTimestamp",
            defaultValue: "\(timestamp)"
        )
    }

    /// 數字欄位目前的數值
    ///
    /// - Parameter field: 要取得數值的輸入欄
    /// - Returns: 目前的數值；不是數字欄位、欄位已不存在或數值讀不懂時為 `nil`
    func value(of field: OrderEditViewState.FocusedField) -> Decimal? {
        switch field {
        case .chargedAmount:
            form.chargedAmount

        case .cardlessDeduction:
            form.cardlessDeductionAmount

        case .cardlessSupplement:
            form.cardlessSupplementAmount

        case .itemCost:
            form.itemCost

        case .foreignDomesticShipping:
            form.foreignDomesticShipping

        case .internationalShipping:
            form.internationalShipping

        case .domesticShipping:
            form.domesticShipping

        case .feeValue(let name):
            (form.sourceFees + form.otherFees).first { $0.name == name }?.value

        case .itemUnitPrice(let id):
            form.items.first { $0.id == id }?.unitPrice

        case .customerName, .itemName, .notes:
            nil
        }
    }

    /// 輸入欄目前是否顯示在表單上
    ///
    /// - Parameter field: 要檢查的輸入欄
    /// - Returns: 顯示而且可以輸入時為 `true`
    func contains(_ field: OrderEditViewState.FocusedField) -> Bool {
        switch field {
        case .customerName, .notes:
            true

        case .itemName(let id):
            form.items.contains { $0.id == id }

        case .cardlessDeduction, .cardlessSupplement:
            flags.isCardless && value(of: field) != nil

        case .chargedAmount, .itemCost, .foreignDomesticShipping, .internationalShipping,
                .domesticShipping, .feeValue, .itemUnitPrice:
            value(of: field) != nil
        }
    }
}
