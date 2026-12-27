//
//  CampaignDetailDistributionSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import LeoKit
import SwiftUI

/// 開團詳情的客戶分貨區段：未收款篩選、可展開的客戶列與逐筆收款鍵
struct CampaignDetailDistributionSection: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 分貨區沒有可見客戶時的空狀態文案
    let emptyMessage: LocalizedStringResource

    /// 是否只顯示尚未全部收款的客戶
    let isShowingUnpaidOnly: Bool

    /// 點擊指定訂單收款鍵的動作
    let onReceiptToggle: (LedgerOrder.ID) -> Void

    /// 切換只看未收款的動作
    let onUnpaidOnlyChange: (Bool) -> Void

    /// 可見的分貨列
    let rows: [CampaignDistributionItem]

    // MARK: - Body

    /// 呈現未收款開關與可見分貨列，沒有資料時顯示空狀態
    var body: some View {
        Section {
            unpaidOnlyToggle

            if rows.isEmpty {
                emptyState
            } else {
                distributionRows
            }
        } header: {
            sectionHeader
        }
    }
}

// MARK: - Private Views

private extension CampaignDetailDistributionSection {

    /// 分貨區段標題
    var sectionHeader: some View {
        Text("campaigns.detail.label.customerAllocation")
    }

    /// 只看未收款開關，切換意圖交由呼叫端處理
    var unpaidOnlyToggle: some View {
        Toggle("campaigns.detail.label.unpaidOnly", isOn: unpaidOnlyBinding)
            .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailUnpaidToggle)
    }

    /// 依篩選開關呈現分貨空狀態
    var emptyState: some View {
        Text(emptyMessage)
            .font(LKFont.subhead)
            .foregroundStyle(LKColor.textSecondary)
    }

    /// 每個客戶的分貨列可展開為該客戶的訂單清單
    var distributionRows: some View {
        ForEach(rows) { row in
            DisclosureGroup {
                ForEach(row.orders) {
                    orderRow($0)
                }
            } label: {
                distributionLabel(row)
            }
        }
    }

    /// 組出分貨列標題，含客戶、件數、金額與收款標記；輔助使用的字級把件數與金額排到客戶下方
    ///
    /// - Parameter row: 分貨列
    /// - Returns: 客戶分貨列的標題
    func distributionLabel(_ row: CampaignDistributionItem) -> some View {
        let totalAmount = row.totalAmount.formatted(.optionalPlaceholder(.twd(locale: locale)))

        return distributionLayout {
            HStack(spacing: LKSpacing.spacing8) {
                Image(systemName: row.isFullyReceived ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(
                        row.isFullyReceived ? LKColor.success : LKColor.textSecondary
                    )
                    .accessibilityLabel(Text(row.receiptAccessibilityLabel))

                Text(row.customerName)
                    .font(LKFont.subhead.weight(.medium))
                    .foregroundStyle(LKColor.textPrimary)
                    .accessibilityIdentifier(
                        BLAccessibilityID.Campaigns.detailDistributionRow(
                            customerName: row.customerName
                        )
                    )
            }

            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: LKSpacing.spacing0)
            }

            Text(
                LocalizedStringResource(
                    "campaigns.detail.label.quantityWithAmount",
                    defaultValue: "\(row.totalQuantity)\(totalAmount)"
                )
            )
            .font(LKFont.caption)
            .foregroundStyle(LKColor.textSecondary)
            .monospacedDigit()
            .blSingleLineAmount()
            // 名稱太長時由名稱換行，金額維持原本的大小
            .layoutPriority(1)
        }
    }

    /// 組出分貨列展開後的單筆訂單列，含品項摘要、金額與收款鍵
    ///
    /// - Parameter order: 該客戶在此開團的訂單
    /// - Returns: 訂單列
    func orderRow(_ order: CampaignOrderItem) -> some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            Text(order.displayID)
                .font(LKFont.caption)
                .foregroundStyle(LKColor.textSecondary)

            Group {
                if let itemSummary = order.itemSummary {
                    Text(verbatim: itemSummary)
                } else {
                    Text("orders.general.label.unnamedItem")
                }
            }
            .font(LKFont.footnote)
            .foregroundStyle(LKColor.textPrimary)

            amountLayout {
                Text(order.chargedAmount.formatted(.optionalPlaceholder(.twd(locale: locale))))
                    .font(LKFont.footnote.weight(.medium))
                    .foregroundStyle(LKColor.textPrimary)
                    .monospacedDigit()
                    .blSingleLineAmount()

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: LKSpacing.spacing0)
                }

                receiptButton(for: order)
            }
        }
        .padding(.leading, LKSpacing.spacing8)
    }

    /// 組出逐筆收款鍵，標籤內撐到 44pt 命中區
    ///
    /// - Parameter order: 要切換收款狀態的訂單
    /// - Returns: 收款鍵
    func receiptButton(for order: CampaignOrderItem) -> some View {
        Button {
            onReceiptToggle(order.id)
        } label: {
            Label {
                Text(order.receiptStatus.title)
            } icon: {
                Image(
                    systemName: order.receiptStatus == .received
                        ? "checkmark.circle.fill"
                        : "circle"
                )
            }
            // 命中區放在標籤內部撐到 44pt，不增加視覺尺寸
            .frame(minHeight: LKSize.tapMinIos)
            .font(LKFont.caption)
            .foregroundStyle(
                order.receiptStatus == .received ? LKColor.successInk : LKColor.brandInk
            )
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier(BLAccessibilityID.Campaigns.detailReceiptToggle(orderID: order.id))
    }
}

// MARK: - Private Method

private extension CampaignDetailDistributionSection {

    /// 分貨列標題的排列：一般字級左右並排，輔助使用的字級上下排列
    var distributionLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }

    /// 金額與收款鍵的排列：一般字級左右並排，輔助使用的字級上下排列
    var amountLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing8))
    }

    /// 未收款篩選的 binding，讀取傳入值並回報切換意圖
    var unpaidOnlyBinding: Binding<Bool> {
        Binding {
            isShowingUnpaidOnly
        } set: {
            onUnpaidOnlyChange($0)
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的分貨區段
///
/// - Parameter rows: 預覽顯示的分貨列
/// - Returns: 放在清單裡的分貨區段
@MainActor private func distributionPreview(_ rows: [CampaignDistributionItem]) -> some View {
    List {
        CampaignDetailDistributionSection(
            emptyMessage: "campaigns.detail.message.ordersAssignedCampaign",
            isShowingUnpaidOnly: false,
            onReceiptToggle: { _ in },
            onUnpaidOnlyChange: { _ in },
            rows: rows
        )
    }
}

#Preview("campaigns.detail.label.customerAllocation") {
    distributionPreview(CampaignDetailFigures.sample.distribution)
}

#Preview("客戶分貨空狀態") {
    distributionPreview([])
}

#endif
