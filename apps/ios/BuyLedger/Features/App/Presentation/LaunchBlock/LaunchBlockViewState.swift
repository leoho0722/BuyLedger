//
//  LaunchBlockViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 阻擋畫面顯示的值
struct LaunchBlockViewState: Equatable, Sendable {

    // MARK: - Properties

    /// 不能顯示主內容的原因、筆數與可以選擇的動作
    var block: LaunchBlock

    /// 正在詢問要不要執行的動作，沒有在詢問時為 `nil`
    var confirmation: LaunchResolution?

    /// 上一次復原 SwiftData 失敗的原因，沒有失敗過或已經改選其他動作時為 `nil`
    var recoveryFailureReason: String?

    /// 上一次選的動作是否因為沒有通過驗證而沒有執行
    var hasFailedUnlock = false

    /// 沒有通過驗證是不是因為裝置沒有設定密碼
    var isScreenLockMissing = false

    /// 是否開著資料遷移狀態頁
    var isMigrationStatusPresented = false
}

// MARK: - Computed Properties

extension LaunchBlockViewState {

    /// 是否正在呈現確認視窗或狀態頁
    var isPresentingModal: Bool {
        confirmation != nil || isMigrationStatusPresented
    }
}
