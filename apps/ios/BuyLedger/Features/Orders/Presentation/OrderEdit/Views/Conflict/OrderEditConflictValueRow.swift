//
//  OrderEditConflictValueRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 衝突畫面上一個欄位的其中一份內容，標示是目前的還是使用者輸入的
struct OrderEditConflictValueRow: View {

    // MARK: - Properties

    /// Dynamic Type 尺寸，無障礙字級時明細與費用的並排內容改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 訂購日期使用的時區
    @Environment(\.timeZone) private var timeZone

    /// 內容的來源：目前的內容或使用者輸入的內容
    let title: LocalizedStringResource

    /// 要顯示的內容
    let value: OrderEditConflictValue

    /// 讀取並核對照片
    let photoLoader: OrderPhotoLoader

    // MARK: - Body

    /// 來源在上、內容在下，長備註與放大的字級都不會互相擠壓
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            Text(title)
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)

            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Private Views

private extension OrderEditConflictValueRow {

    /// 依欄位的種類顯示內容
    @ViewBuilder
    var content: some View {
        switch value {
        case .text(let text):
            verbatimText(text)

        case .currencyCode(let code):
            Text(code, format: .currencyName(locale: locale))

        case .amount(let amount):
            Text(amount, format: .optionalPlaceholder(.twd(locale: locale)))
                .monospacedDigit()
                .blSingleLineAmount()

        case .names(let names):
            verbatimText(names.formatted(.ideographicCommaList(omitsBlank: false)))

        case .date(let date):
            Text(date, format: .fullTimestamp(timeZone: timeZone, locale: locale))
                .monospacedDigit()

        case .status(let status):
            Text(status.title)

        case .receiptStatus(let status):
            Text(status.title)

        case .items(let items):
            itemList(items)

        case .fees(let fees):
            feeList(fees)

        case .photos(let photos):
            photoList(photos)
        }
    }

    /// 沒有內容時的符號
    var placeholder: some View {
        Text(verbatim: "—")
    }

    /// 使用者輸入的文字，空白時顯示「—」
    ///
    /// - Parameter text: 原文
    /// - Returns: 原文或沒有內容的符號
    @ViewBuilder
    func verbatimText(_ text: String) -> some View {
        if text.isEmpty {
            placeholder
        } else {
            Text(verbatim: text)
        }
    }

    /// 全部商品明細的名稱、數量與單價
    ///
    /// - Parameter items: 商品明細
    /// - Returns: 每筆明細一組文字；沒有明細時是「—」
    @ViewBuilder
    func itemList(_ items: [OrderEditItem]) -> some View {
        if items.isEmpty {
            placeholder
        } else {
            ForEach(items) { item in
                itemRow(item)
            }
        }
    }

    /// 一筆商品明細
    ///
    /// - Parameter item: 商品明細
    /// - Returns: 名稱，以及下方的數量與單價
    func itemRow(_ item: OrderEditItem) -> some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing0) {
            verbatimText(item.name)

            rowLayout {
                if let quantityText = item.quantityText {
                    Text(quantityText)
                } else {
                    placeholder
                }

                HStack(spacing: LKSpacing.spacing8) {
                    Text("orders.edit.label.unitPrice")

                    Text(
                        item.unitPrice,
                        format: .optionalPlaceholder(Decimal.FormatStyle(locale: locale))
                    )
                    .blSingleLineAmount()
                    .layoutPriority(1)
                }
            }
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.textSecondary)
            .monospacedDigit()
        }
    }

    /// 全部費用的名稱與數值
    ///
    /// - Parameter fees: 費用
    /// - Returns: 每筆費用一列；沒有費用時是「—」
    @ViewBuilder
    func feeList(_ fees: [OrderEditFee]) -> some View {
        if fees.isEmpty {
            placeholder
        } else {
            ForEach(fees, id: \.name) { fee in
                rowLayout {
                    Text(verbatim: fee.name)

                    Text(verbatim: fee.valueText(locale: locale))
                        .foregroundStyle(LKColor.textSecondary)
                        .monospacedDigit()
                        .blSingleLineAmount()
                        .layoutPriority(1)
                }
            }
        }
    }

    /// 可左右捲動的照片
    ///
    /// - Parameter photos: 照片
    /// - Returns: 依順序排列的縮圖；沒有照片時是「—」
    @ViewBuilder
    func photoList(_ photos: [OrderEditPhoto]) -> some View {
        if photos.isEmpty {
            placeholder
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: LKSpacing.spacing8) {
                    ForEach(photos) { photo in
                        OrderPhotoView(reference: photo.reference, loader: photoLoader)
                            .frame(width: Layout.photoSize, height: Layout.photoSize)
                            .clipShape(LKShape.md)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

// MARK: - Private Method

private extension OrderEditConflictValueRow {

    /// 並排內容在一般字級時依首行基線橫排，無障礙字級時上下堆疊
    var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(
                HStackLayout(alignment: .firstTextBaseline, spacing: LKSpacing.spacing8)
            )
    }
}

// MARK: - Nested Types

private extension OrderEditConflictValueRow {

    /// 內容的版面常數
    enum Layout {

        /// 照片縮圖的寬與高，和表單的縮圖相同
        static let photoSize: CGFloat = 72
    }
}

// MARK: - Preview

#if DEBUG

#Preview("商品明細") {
    Form {
        OrderEditConflictValueRow(
            title: "orders.edit.label.conflictCurrent",
            value: .items([
                OrderEditItem(id: "item-1", name: "保濕化妝水", quantity: 2, unitPrice: 580),
                OrderEditItem(id: "item-2", name: "面膜", quantity: 1, unitPrice: nil),
            ]),
            photoLoader: .fixed()
        )
    }
}

#endif
