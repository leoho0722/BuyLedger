//
//  BLAccessibilityID+App.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

// MARK: - Nested Types

extension BLAccessibilityID {

    /// 持久層開啟失敗時的全畫面阻斷狀態
    enum PersistenceFailure {

        /// 持久層開啟失敗畫面的根 accessibility identifier
        static let root = "persistenceFailure.root"

        /// 持久層復原操作按鈕
        static let recoveryButton = "persistenceFailure.recoveryButton"
    }

    /// 帳本鎖定時的阻斷畫面
    enum AppLock {

        /// 帳本鎖定畫面的根 accessibility identifier
        static let root = "appLock.root"

        /// 帳本解鎖重試按鈕
        static let retryButton = "appLock.retryButton"

        /// 生物辨識失敗提示文字
        static let failedMessage = "appLock.failedMessage"
    }

    /// 詢問要不要收集紀錄的同意頁
    enum TelemetryConsent {

        /// 同意頁的根 accessibility identifier
        static let root = "telemetryConsent.root"

        /// 開啟隱私權政策的連結
        static let privacyPolicyLink = "telemetryConsent.privacyPolicyLink"

        /// 同意的按鈕
        static let allowButton = "telemetryConsent.allowButton"

        /// 不同意的按鈕
        static let declineButton = "telemetryConsent.declineButton"
    }

    /// 資料遷移不能讓主內容出現時的阻擋畫面
    enum LaunchBlock {

        /// 阻擋畫面的根 accessibility identifier
        static let root = "launchBlock.root"

        /// 重試按鈕
        static let retryButton = "launchBlock.retryButton"

        /// 以這台裝置上的資料繼續的按鈕
        static let continueButton = "launchBlock.continueButton"

        /// 把共用資料庫移開保留的按鈕
        static let moveAsideButton = "launchBlock.moveAsideButton"

        /// SwiftData 退役之後，以空白帳本開始的按鈕
        static let startEmptyButton = "launchBlock.startEmptyButton"

        /// SwiftData 退役之後，再匯入一次舊資料的按鈕
        static let importRetiredButton = "launchBlock.importRetiredButton"

        /// 用共用資料庫的資料還原的按鈕
        static let restoreButton = "launchBlock.restoreButton"

        /// 復原打不開的 SwiftData 並改用空白資料庫的按鈕
        static let recoverButton = "launchBlock.recoverButton"

        /// 上一次選的動作沒有做完的提示文字
        static let failedMessage = "launchBlock.failedMessage"

        /// 打開資料遷移狀態頁的按鈕
        static let migrationStatusButton = "launchBlock.migrationStatusButton"

        /// 關閉資料遷移狀態頁的按鈕
        static let migrationStatusCloseButton = "launchBlock.migrationStatusCloseButton"
    }

    /// 主內容出現之前更新資料時顯示的畫面
    enum LaunchPreparing {

        /// 準備中畫面的根 accessibility identifier
        static let root = "launchPreparing.root"
    }

    /// 根導覽 (iPhone 分頁列與 iPad 側邊欄)
    enum Root {

        /// 根導覽側邊欄
        static let sidebar = "root.sidebar"

        /// 主導覽分頁的 key
        enum Tab: String {

            /// 總覽分頁
            case dashboard

            /// 訂單分頁
            case orders

            /// 開團分頁
            case campaigns

            /// 分析分頁
            case insights

            /// 更多分頁
            case more
        }

        /// 分頁項目，目前只有 iPad 側邊欄的分頁列吃得到
        ///
        /// - Parameter tab: 主導覽分頁
        /// - Returns: 對應分頁的 accessibility identifier
        static func tab(_ tab: Tab) -> String {
            option("root.tab", key: tab.rawValue)
        }
    }
}
