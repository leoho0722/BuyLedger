//
//  RecordingLaunchReadinessEmitter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime
import Synchronization

@testable import BuyLedger

/// 把啟動準備的結果轉成可以比較的值，並轉進串流的接收物件
final class RecordingLaunchReadinessEmitter: KotlinBase,
    SharedCapabilities.LaunchReadinessEmitter {

    // MARK: - Properties

    /// 結果的串流與寫入端
    private let stream = AsyncStream.makeStream(of: Record.self)

    /// 由鎖保護的結果
    private let lockedRecords = Mutex<[Record]>([])

    // MARK: - Internal Method

    /// 記下結果並送進串流
    ///
    /// - Parameter readiness: 收到的結果
    func emit(readiness: any SharedCapabilities.LaunchReadiness) {
        let record = Record(readiness)
        lockedRecords.withLock { $0.append(record) }
        stream.continuation.yield(record)
    }
}

// MARK: - Nested Types

extension RecordingLaunchReadinessEmitter {

    /// 共用模組收到的一個結果
    enum Record: Equatable, Sendable {

        /// 還在準備
        ///
        /// - Parameter isUpdatingData: 是否正在更新資料
        case preparing(isUpdatingData: Bool)

        /// 要由使用者決定
        ///
        /// - Parameter prompt: 處置畫面的內容
        case needsResolution(Prompt)

        /// 重新啟動後才能使用
        case relaunchRequired

        /// 可以顯示主內容
        ///
        /// - Parameter legacyData: SwiftData 的資料有沒有匯入
        case dataAvailable(legacyData: LegacyDataState)
    }

    /// 處置畫面的內容
    struct Prompt: Equatable, Sendable {

        /// 可以選的事
        var options: [Option]

        /// 說明的文字
        var explanation: String

        /// 上一次選的事是否沒有做完
        var hasFailedResolution = false

        /// 是否可以打開資料遷移狀態頁
        var offersMigrationStatus = false

        /// 鎖定時是否改為顯示鎖定畫面
        var hidesContentWhileLocked = false
    }

    /// 處置畫面的一個選項
    struct Option: Equatable, Sendable {

        /// 處置代碼
        let code: String

        /// 是否要再確認一次
        var needsConfirmation = false

        /// 是否要先解鎖
        var needsUnlock = false
    }
}

// MARK: - Init

extension RecordingLaunchReadinessEmitter.Record {

    /// 由共用模組的型別轉換
    ///
    /// - Parameter readiness: 共用模組的啟動準備結果
    init(_ readiness: any SharedCapabilities.LaunchReadiness) {
        switch readiness.sealedType() {
        case .preparing(let preparing):
            self = .preparing(isUpdatingData: preparing.value.isUpdatingData)

        case .needsResolution(let prompt):
            self = .needsResolution(
                RecordingLaunchReadinessEmitter.Prompt(
                    options: prompt.value.resolutions.map {
                        RecordingLaunchReadinessEmitter.Option(
                            code: $0.code,
                            needsConfirmation: $0.needsConfirmation,
                            needsUnlock: $0.needsUnlock
                        )
                    },
                    explanation: prompt.value.explanation,
                    hasFailedResolution: prompt.value.hasFailedResolution,
                    offersMigrationStatus: prompt.value.offersMigrationStatus,
                    hidesContentWhileLocked: prompt.value.hidesContentWhileLocked
                )
            )

        case .relaunchRequired:
            self = .relaunchRequired

        case .dataAvailable(let data):
            self = .dataAvailable(legacyData: LegacyDataState(data.value.legacyData))
        }
    }
}

// MARK: - Computed Properties

extension RecordingLaunchReadinessEmitter.Record {

    /// 處置畫面的內容，其他結果為 `nil`
    var prompt: RecordingLaunchReadinessEmitter.Prompt? {
        guard case .needsResolution(let prompt) = self else {
            return nil
        }
        return prompt
    }
}

extension RecordingLaunchReadinessEmitter {

    /// 到目前為止依序收到的結果
    var records: [Record] {
        lockedRecords.withLock { $0 }
    }

    /// 依收到順序的結果；走訪過的不會再出現，同時只能有一個走訪
    var arrivals: AsyncStream<Record> {
        stream.stream
    }
}
