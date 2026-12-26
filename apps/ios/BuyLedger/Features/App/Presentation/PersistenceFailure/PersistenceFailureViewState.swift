//
//  PersistenceFailureViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// SwiftData 打不開時顯示的值
struct PersistenceFailureViewState: Equatable, Sendable {

    // MARK: - Properties

    /// 目前所處的復原階段
    var phase = Phase.blocked

    /// 上一次搬移失敗的原因，沒有失敗過時為 `nil`
    var recoveryFailureReason: String?

    /// 是否正在詢問要不要復原
    var isConfirmingRecovery = false

    /// 取消復原時，是否要請共用模組回到原本的阻擋畫面
    var returnsToBlockOnCancel = false
}

// MARK: - Nested Types

extension PersistenceFailureViewState {

    /// 失敗畫面的復原階段
    enum Phase: Equatable, Sendable {

        /// 原始資料仍留在原處，使用者尚未確認復原
        case blocked

        /// 檔案已經移到備份目錄，重新啟動後才能使用新的空白資料庫
        case relaunchRequired
    }
}
