//
//  CustomerListRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import LeoKit
import SwiftUI

/// 客戶名單的單列：姓名、分級、累計消費與最近訂單日期
struct CustomerListRow: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 客戶資料
    let customer: CustomerSummary

    // MARK: - Body

    /// 客戶列內容；輔助使用的字級把金額排到姓名下方，數字才不會從中間換行
    var body: some View {
        HStack(spacing: LKSpacing.spacing8) {
            CustomerAvatar(name: customer.name, size: .medium)

            detailLayout {
                identity

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                amounts
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, LKSpacing.spacing16)
        .padding(.vertical, LKSpacing.spacing12)
    }
}

// MARK: - Private Views

private extension CustomerListRow {

    /// 姓名與分級、筆數
    var identity: some View {
        let tierTitle = CustomerTierTitleFormatStyle(locale: locale).format(customer.tier)

        return VStack(alignment: .leading, spacing: LKSpacing.spacing2) {
            Text(customer.name)
                .font(LKFont.label)
                .foregroundStyle(LKColor.textPrimary)

            HStack(spacing: LKSpacing.spacing4) {
                if customer.tier == .vip {
                    Text(verbatim: tierTitle)
                        .font(LKFont.caption)
                        .foregroundStyle(LKColor.brandInk)
                } else {
                    Text(verbatim: tierTitle)
                        .font(LKFont.caption)
                        .foregroundStyle(LKColor.textSecondary)
                }

                Text(verbatim: "·")
                    .foregroundStyle(LKColor.textSecondary)

                Text(
                    LocalizedStringResource(
                        "customers.list.label.orderCount",
                        defaultValue: "\(customer.orderCount)"
                    )
                )
                .font(LKFont.caption)
                .foregroundStyle(LKColor.textSecondary)
            }
        }
    }

    /// 累計消費與最近訂單日期
    var amounts: some View {
        VStack(
            alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing,
            spacing: LKSpacing.spacing2
        ) {
            // 金額已放入呼叫端的 `accessibilityValue`，避免重複朗讀
            Text(
                OptionalPlaceholderFormatStyle(.twd(locale: locale))
                    .format(customer.totalSpent)
            )
            .font(LKFont.label)
            .monospacedDigit()
            .foregroundStyle(LKColor.textPrimary)
            .accessibilityHidden(true)

            Text(
                customer.lastOrderDate.formatted(
                    .dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)
                )
            )
            .font(LKFont.caption)
            .foregroundStyle(LKColor.textSecondary)
        }
    }
}

// MARK: - Computed Properties

extension CustomerListRow {

    /// 讓列間分隔線對齊文字起點的左側縮排，`avatarMd` 是中型頭像的邊長
    static var dividerInset: CGFloat {
        LKSpacing.spacing16 + LKSize.avatarMd + LKSpacing.spacing8
    }
}

// MARK: - Private Method

private extension CustomerListRow {

    /// 姓名與金額的排列：一般字級左右並排，輔助使用的字級上下排列
    var detailLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }
}

// MARK: - Preview

#Preview("客戶列") {
    VStack(spacing: LKSpacing.spacing0) {
        CustomerListRow(
            customer: CustomerSummary(
                name: "陳小美",
                tier: .vip,
                orderCount: 12,
                totalSpent: 48_600,
                lastOrderDate: Date(timeIntervalSince1970: 1_777_000_000)
            )
        )

        Divider()
            .padding(.leading, CustomerListRow.dividerInset)

        CustomerListRow(
            customer: CustomerSummary(
                name: "林大同",
                tier: .regular,
                orderCount: 3,
                totalSpent: 5_200,
                lastOrderDate: Date(timeIntervalSince1970: 1_776_000_000)
            )
        )
    }
}
