//
//  BLFormProblemNotice.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 表單正在說明的一個原因，表單依它捲到那一列並讓 VoiceOver 朗讀
struct BLFormProblemNotice: Equatable, Sendable {

    // MARK: - Properties

    /// 不能送出或沒有存成功的原因
    let reason: Reason

    /// 表單上顯示的說明，已依 App 語言解析
    let message: String
}

// MARK: - Nested Types

extension BLFormProblemNotice {

    /// 不能送出或沒有存成功的原因
    enum Reason: Equatable, Sendable {

        /// 輸入的內容不符合規則
        case inputRejected

        /// 寫入失敗
        case saveFailed

        /// 內容已在別處修改
        case changedElsewhere

        /// 內容已在別處刪除
        case removedElsewhere

        /// 最新內容沒有載入成功
        case reloadFailed
    }

    /// 顯示說明的列；那一列以 `id(_:)` 設定同一個值，表單才捲得到
    enum Row: Hashable, Sendable {

        /// 輸入的內容不符合規則的說明
        case rejection

        /// 沒有存成功的說明
        case problem
    }
}

// MARK: - Computed Properties

extension BLFormProblemNotice {

    /// 這個原因顯示在哪一列
    var row: Row {
        switch reason {
        case .inputRejected:
            .rejection

        case .saveFailed, .changedElsewhere, .removedElsewhere, .reloadFailed:
            .problem
        }
    }
}

// MARK: - Internal Method

extension BLFormProblemNotice {

    /// 換成這個原因時要不要朗讀
    ///
    /// 載入最新內容失敗後再試一次時，表單會先換回「已在別處修改」，使用者已經知道，所以不朗讀
    ///
    /// - Parameter previous: 原本說明的原因；沒有時為 `nil`
    /// - Returns: 是否朗讀
    func needsAnnouncement(replacing previous: BLFormProblemNotice?) -> Bool {
        !(previous?.reason == .reloadFailed && reason == .changedElsewhere)
    }
}
