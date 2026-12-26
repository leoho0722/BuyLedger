//
//  CustomerTopCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import LeoKit
import SwiftUI

/// 客戶名單的 Top 客戶卡片，顯示名次、分級與累計消費
struct CustomerTopCard: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 客戶資料
    let customer: CustomerSummary

    /// 名次 (1 / 2 / 3)
    let rank: Int

    // MARK: - Body

    /// Top 客戶卡片內容
    var body: some View {
        LKCard {
            VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
                header

                Divider()

                summary
            }
        }
    }
}

// MARK: - Private Views

private extension CustomerTopCard {

    /// 頭像、名稱、分級與名次；輔助使用的字級把名稱與分級排到頭像下方，使用整張卡片的寬度
    @ViewBuilder
    var header: some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(spacing: LKSpacing.spacing8) {
                CustomerAvatar(name: customer.name, size: .large)

                Spacer()

                rankBadge
            }

            // 名次排在上一列，仍要先朗讀姓名
            identity
                .accessibilitySortPriority(1)
        } else {
            HStack(spacing: LKSpacing.spacing8) {
                CustomerAvatar(name: customer.name, size: .large)

                identity

                Spacer()

                rankBadge
            }
        }
    }

    /// 名稱、分級與筆數
    var identity: some View {
        let tierTitle = CustomerTierTitleFormatStyle(locale: locale).format(customer.tier)

        return VStack(alignment: .leading, spacing: LKSpacing.spacing2) {
            Text(customer.name)
                .font(LKFont.label)
                .foregroundStyle(LKColor.textPrimary)

            HStack(spacing: LKSpacing.spacing4) {
                if customer.tier == .vip {
                    Text(verbatim: "★ \(tierTitle)")
                        .font(LKFont.labelSm)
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

    /// 名次標記
    var rankBadge: some View {
        LKBadge(rankLabel, tone: Self.badgeTone(forRank: rank))
    }

    /// 累計消費與最近訂單日期
    var summary: some View {
        summaryLayout {
            VStack(alignment: .leading, spacing: LKSpacing.spacing2) {
                Text("customers.list.label.totalSpending")
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.textSecondary)
                    .textCase(.uppercase)

                // 金額由卡片的 `accessibilityValue` 朗讀，這裡隱藏避免重複
                Text(
                    OptionalPlaceholderFormatStyle(.twd(locale: locale))
                        .format(customer.totalSpent)
                )
                .font(LKFont.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(LKColor.textPrimary)
                .accessibilityHidden(true)
            }

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer()
            }

            VStack(
                alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing,
                spacing: LKSpacing.spacing2
            ) {
                Text("customers.list.label.recentOrders")
                    .font(LKFont.caption)
                    .foregroundStyle(LKColor.textSecondary)
                    .textCase(.uppercase)

                Text(
                    customer.lastOrderDate.formatted(
                        .dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)
                    )
                )
                .font(LKFont.label)
                .foregroundStyle(LKColor.textPrimary)
            }
        }
    }
}

// MARK: - Internal Method

extension CustomerTopCard {

    /// 名次標記的語意色調，只強調第一名
    ///
    /// - Parameter rank: 名次，自 1 起算
    /// - Returns: 標記的語意色調
    static func badgeTone(forRank rank: Int) -> LKBadgeTone {
        if rank == 1 {
            .brand
        } else {
            .neutral
        }
    }
}

// MARK: - Private Method

private extension CustomerTopCard {

    /// 名次標記的文字
    var rankLabel: String {
        "#\(rank)"
    }

    /// 累計消費與最近訂單的排列：一般字級左右並排，輔助使用的字級上下排列
    var summaryLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing8))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }
}

// MARK: - Preview

#Preview("Top 客戶卡片") {
    CustomerTopCard(
        customer: CustomerSummary(
            name: "陳小美",
            tier: .vip,
            orderCount: 12,
            totalSpent: 48_600,
            lastOrderDate: Date(timeIntervalSince1970: 1_777_000_000)
        ),
        rank: 1
    )
    .padding()
}
