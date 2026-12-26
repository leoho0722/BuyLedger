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

    /// 資料遷移不能讓主內容出現時的阻擋畫面
    enum LaunchBlock {

        /// 阻擋畫面的根 accessibility identifier
        static let root = "launchBlock.root"

        /// 重試按鈕
        static let retryButton = "launchBlock.retryButton"

        /// 以這台裝置上的資料繼續的按鈕
        static let continueButton = "launchBlock.continueButton"

        /// 用共用資料庫的資料還原的按鈕
        static let restoreButton = "launchBlock.restoreButton"

        /// 復原打不開的 SwiftData 並改用空白資料庫的按鈕
        static let recoverButton = "launchBlock.recoverButton"

        /// 維持沒有訂單並繼續的按鈕
        static let continueEmptyButton = "launchBlock.continueEmptyButton"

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

    /// 只給 Debug 使用、驗證共用 Store 輸入的合成訂單清單
    enum SyntheticOrderList {

        /// 清單的根 accessibility identifier
        static let root = "syntheticOrderList.root"

        /// 自由文字欄
        static let noteField = "syntheticOrderList.noteField"

        /// 金額欄
        static let amountField = "syntheticOrderList.amountField"

        /// 儲存按鈕
        static let saveButton = "syntheticOrderList.saveButton"

        /// 最近一次儲存的自由文字
        static let savedNote = "syntheticOrderList.savedNote"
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
