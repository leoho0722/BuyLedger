//
//  MigrationCountRow.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import LeoKit
import SwiftUI

/// 狀態頁的一種紀錄：名稱，以及 SwiftData 與共用資料庫的筆數
struct MigrationCountRow: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 目前的字級，輔助字級時兩個筆數改為上下排列
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 紀錄的種類
    let entity: DatasetEntity

    /// SwiftData 的筆數，讀不出來時為 `nil`
    let legacyCount: Int?

    /// 共用資料庫的筆數，讀不出來時為 `nil`
    let sharedCount: Int?

    // MARK: - Body

    /// 名稱在上，兩個筆數在下
    var body: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing4) {
            Text(entity.title)

            counts
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(entity.title))
        .accessibilityValue(Text(countsValueText))
    }
}

// MARK: - Private Views

private extension MigrationCountRow {

    /// 並排的兩個筆數；`fixedSize` 讓大字級時完整換行，不被截斷
    var counts: some View {
        countsLayout {
            Text(legacyCountText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(sharedCountText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(LKFont.footnote)
        .monospacedDigit()
        .foregroundStyle(LKColor.textSecondary)
    }
}

// MARK: - Computed Properties

private extension MigrationCountRow {

    /// 一般字級左右並排，輔助字級上下排列
    var countsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: LKSpacing.spacing4))
            : AnyLayout(HStackLayout(spacing: LKSpacing.spacing12))
    }

    /// SwiftData 的筆數文字
    var legacyCountText: LocalizedStringResource {
        LocalizedStringResource(
            "settings.migration.label.legacyCount",
            defaultValue: "\(formatted(legacyCount))"
        )
    }

    /// 共用資料庫的筆數文字
    var sharedCountText: LocalizedStringResource {
        LocalizedStringResource(
            "settings.migration.label.sharedCount",
            defaultValue: "\(formatted(sharedCount))"
        )
    }

    /// 朗讀的兩個筆數
    var countsValueText: LocalizedStringResource {
        LocalizedStringResource(
            "settings.migration.accessibility.recordCounts",
            defaultValue: "\(formatted(legacyCount))\(formatted(sharedCount))"
        )
    }
}

// MARK: - Private Method

private extension MigrationCountRow {

    /// 依 App 語言格式化筆數
    ///
    /// - Parameter count: 筆數
    /// - Returns: 筆數文字，沒有值時為「—」
    func formatted(_ count: Int?) -> String {
        OptionalPlaceholderFormatStyle(IntegerFormatStyle<Int>.number.locale(locale)).format(count)
    }
}

// MARK: - Preview

#Preview {
    List {
        MigrationCountRow(entity: .order, legacyCount: 1_239, sharedCount: 1_239)
    }
}
