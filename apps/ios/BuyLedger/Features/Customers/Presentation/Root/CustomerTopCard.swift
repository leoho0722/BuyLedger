//
//  CustomerTopCard.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/23.
//

import SwiftUI

/// 客戶名單的 Top 客戶卡片，顯示名次、分級與累計消費
struct CustomerTopCard: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 頭像尺寸，隨 Dynamic Type 縮放
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = 44

    /// 客戶資料
    let customer: CustomerSummary

    /// 名次 (1 / 2 / 3)
    let rank: Int

    // MARK: - Body

    /// Top 客戶卡片內容
    var body: some View {
        BLCard {
            VStack(alignment: .leading, spacing: BLSpacing.small) {
                header

                Divider()

                summary
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Private Views

private extension CustomerTopCard {

    /// 頭像、名稱、分級與名次
    var header: some View {
        let tierTitle = CustomerTierTitleFormatStyle(locale: locale).format(customer.tier)

        return HStack(spacing: BLSpacing.small) {
            // 姓名就在同一卡片內，頭像屬重複資訊；標為裝飾避免被朗讀兩次
            BLAvatar(
                name: customer.name,
                initials: customer.initials,
                size: avatarSize,
                isDecorative: true
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(customer.name)
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))
                    .foregroundStyle(.blLabel)

                HStack(spacing: BLSpacing.extraSmall) {
                    if customer.tier == .vip {
                        Text(verbatim: "★ \(tierTitle)")
                            .font(BLTypographyStyle.caption.font.weight(.semibold))
                            .foregroundStyle(.blOrange)
                    } else {
                        Text(verbatim: tierTitle)
                            .blTextStyle(.caption)
                            .foregroundStyle(.blSecondaryLabel)
                    }

                    Text(verbatim: "·")
                        .foregroundStyle(.blSecondaryLabel)

                    Text(
                        LocalizedStringResource(
                            "customers.list.label.orderCount",
                            defaultValue: "\(customer.orderCount)"
                        )
                    )
                    .blTextStyle(.caption)
                    .foregroundStyle(.blSecondaryLabel)
                }
            }

            Spacer()

            rankBadge
        }
    }

    /// 名次膠囊，配色依名次決定
    var rankBadge: some View {
        let style = CustomerRankBadgeStyle.style(forRank: rank)

        return Text(verbatim: "#\(rank)")
            .padding(.horizontal, BLSpacing.small)
            .padding(.vertical, 2)
            .font(BLTypographyStyle.caption.font.weight(.bold))
            .foregroundStyle(style.numeral)
            .background(style.background)
            .clipShape(Capsule())
    }

    /// 累計消費與最近訂單日期
    var summary: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("customers.list.label.totalSpending")
                    .blTextStyle(.caption)
                    .foregroundStyle(.blSecondaryLabel)
                    .textCase(.uppercase)

                // 金額由卡片的 `accessibilityValue` 朗讀，這裡隱藏避免重複
                Text(
                    OptionalPlaceholderFormatStyle(.twd(locale: locale))
                        .format(customer.totalSpent)
                )
                .blTextStyle(.title3Bold)
                .monospacedDigit()
                .foregroundStyle(.blLabel)
                .accessibilityHidden(true)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("customers.list.label.recentOrders")
                    .blTextStyle(.caption)
                    .foregroundStyle(.blSecondaryLabel)
                    .textCase(.uppercase)

                Text(
                    customer.lastOrderDate.formatted(
                        .dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)
                    )
                )
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .foregroundStyle(.blLabel)
            }
        }
    }
}

// MARK: - Preview

#Preview("Top 客戶卡片") {
    CustomerTopCard(
        customer: CustomerSummary(
            name: "陳小美",
            initials: "陳",
            tier: .vip,
            orderCount: 12,
            totalSpent: 48_600,
            lastOrderDate: Date(timeIntervalSince1970: 1_777_000_000)
        ),
        rank: 1
    )
    .padding()
}
