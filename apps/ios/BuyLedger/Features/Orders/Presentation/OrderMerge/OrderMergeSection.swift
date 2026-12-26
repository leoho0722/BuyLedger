//
//  OrderMergeSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 合併候選清單中同一天的訂單
struct OrderMergeSection: Equatable, Identifiable, Sendable {

    // MARK: - Properties

    /// 這一天開始的時間，同一天只有一個區段
    let id: Date

    /// 區段標題的內容，和訂單清單使用同一種標題
    let title: OrderDateSectionTitle

    /// 當天的候選訂單
    let candidates: [OrderMergeCandidate]

    /// 候選清單只列出哪些訂單的說明；只有最後一個區段有
    let filterNotice: FilterNotice?
}

// MARK: - Init

extension OrderMergeSection {

    /// 由共用模組的區段建立
    ///
    /// - Parameters:
    ///   - section: 共用模組的區段
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(
        _ section: SharedPresentation.ordermerge.OrderMergeSection,
        reader: SharedFieldReader
    ) {
        let dayStart = EpochMilliseconds(section.dayStartEpochMillis).date
        self.init(
            id: dayStart,
            title: Self.title(for: section.dayKind, dayStart: dayStart),
            candidates: section.candidates.map { OrderMergeCandidate($0, reader: reader) },
            filterNotice: section.filterNotice.map {
                FilterNotice(currencyCode: $0.currencyCode, customerName: $0.customerName)
            }
        )
    }
}

// MARK: - Nested Types

extension OrderMergeSection {

    /// 候選清單的篩選條件
    struct FilterNotice: Equatable, Sendable {

        /// 候選訂單的幣別代碼
        let currencyCode: String

        /// 候選訂單的客戶名稱
        let customerName: String
    }
}

// MARK: - Computed Properties

extension OrderMergeSection.FilterNotice {

    /// 區段底部的說明，帶入幣別代碼與客戶名稱
    var message: LocalizedStringResource {
        LocalizedStringResource(
            "orders.merge.message.candidateFilterNotice",
            defaultValue: "\(currencyCode)\(customerName)"
        )
    }
}

// MARK: - Private Method

private extension OrderMergeSection {

    /// 由共用模組判斷的日期關係取得標題內容
    ///
    /// 列出每種關係、沒有 `default`，共用模組新增種類時編譯失敗
    ///
    /// - Parameters:
    ///   - kind: 這一天和今天的關係
    ///   - dayStart: 這一天開始的時間
    /// - Returns: 區段標題的內容
    static func title(
        for kind: SharedPresentation.ordermerge.OrderMergeDayKind,
        dayStart: Date
    ) -> OrderDateSectionTitle {
        switch kind {
        case .TODAY:
            .today

        case .YESTERDAY:
            .yesterday

        case .SAME_YEAR:
            .sameYear(dayStart)

        case .OTHER_YEAR:
            .otherYear(dayStart)
        }
    }
}
