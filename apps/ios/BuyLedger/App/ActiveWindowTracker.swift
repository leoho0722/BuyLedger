//
//  ActiveWindowTracker.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Observation

/// 記住哪一個視窗正在使用，由 App 進入點建立一次，所有視窗共用
///
/// iPad 並排的兩個視窗都在前景，所以不能只看視窗自己的場景階段；最後一個進入使用中的才算
@MainActor
@Observable
final class ActiveWindowTracker {

    // MARK: - Properties

    /// 在前景的視窗，最後進入使用中的排在最後
    private var foregroundWindows: [ObjectIdentifier] = []
}

// MARK: - Internal Method

extension ActiveWindowTracker {

    /// 這個視窗是不是正在使用的那一個
    ///
    /// - Parameter window: 視窗的識別值
    /// - Returns: 是否為最後進入使用中、還在前景的視窗
    func isActive(_ window: ObjectIdentifier) -> Bool {
        foregroundWindows.last == window
    }

    /// 視窗的場景階段改變；短暫的非使用中不影響順序，例如下拉通知中心
    ///
    /// - Parameters:
    ///   - window: 視窗的識別值
    ///   - scenePhase: 視窗新的場景階段
    func updateScenePhase(of window: ObjectIdentifier, to scenePhase: AppScenePhase) {
        switch scenePhase {
        case .active:
            guard !isActive(window) else {
                return
            }
            foregroundWindows = foregroundWindows.filter { $0 != window } + [window]

        case .inactive:
            break

        case .background:
            remove(window)
        }
    }

    /// 視窗已經關閉或進入背景
    ///
    /// - Parameter window: 視窗的識別值
    func remove(_ window: ObjectIdentifier) {
        guard foregroundWindows.contains(window) else {
            return
        }
        foregroundWindows.removeAll { $0 == window }
    }
}
