//
//  AppLogger.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/8/23.
//

import Foundation
import OSLog

/// 建立 BuyLedger 共用的 OSLog 日誌分類
enum AppLogger {

}

// MARK: - Computed Properties

extension AppLogger {

    /// 持久化層日誌
    static var persistence: Logger {
        Logger(subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger", category: "Persistence")
    }

    /// AI 推論日誌
    static var inference: Logger {
        Logger(subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger", category: "Inference")
    }

    /// 呼叫後端的日誌
    static var networking: Logger {
        Logger(subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger", category: "Networking")
    }

    /// 共用畫面 Store 與 SwiftUI 端承接它的物件的日誌
    static var sharedStore: Logger {
        Logger(subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger", category: "SharedStore")
    }

    /// 遙測日誌，只留在裝置上
    static var telemetry: Logger {
        Logger(subsystem: Bundle.main.bundleIdentifier ?? "BuyLedger", category: "Telemetry")
    }
}
