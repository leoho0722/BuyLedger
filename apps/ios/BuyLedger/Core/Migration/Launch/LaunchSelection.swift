//
//  LaunchSelection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 使用者在啟動處置畫面選的事，以代碼交給共用模組再交回來
enum LaunchSelection: Hashable, Sendable {

    /// 執行阻擋畫面列出的動作
    ///
    /// - Parameter resolution: 選擇的動作
    case resolution(LaunchResolution)

    /// 復原 SwiftData 失敗後不再嘗試，回到原本的阻擋畫面
    case recoveryCancellation
}

// MARK: - Init

extension LaunchSelection {

    /// 由共用模組交回的代碼還原
    ///
    /// - Parameter code: 處置代碼；不認得時結果是 `nil`
    init?(code: String) {
        if code == Self.recoveryCancellation.code {
            self = .recoveryCancellation
            return
        }
        guard let resolution = LaunchResolution(rawValue: code) else {
            return nil
        }
        self = .resolution(resolution)
    }
}

// MARK: - Computed Properties

extension LaunchSelection {

    /// 交給共用模組的處置代碼
    var code: String {
        switch self {
        case .resolution(let resolution):
            resolution.rawValue

        case .recoveryCancellation:
            "cancelRecovery"
        }
    }

    /// 是否要先解鎖才能執行
    var needsUnlock: Bool {
        switch self {
        case .resolution(let resolution):
            resolution.needsUnlock

        case .recoveryCancellation:
            false
        }
    }

    /// 是否要先再確認一次
    var needsConfirmation: Bool {
        switch self {
        case .resolution(let resolution):
            resolution.needsConfirmation

        case .recoveryCancellation:
            false
        }
    }
}
