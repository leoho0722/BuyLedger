//
//  LedgerWriteBackHook.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData
import KotlinRuntime

/// 接在共用模組寫入器上的掛勾，把每筆寫入交給寫入協調者
///
/// 兩個成員都在寫入器的鎖內被呼叫，要立刻返回
final class LedgerWriteBackHook: KotlinBase, SharedData.LegacyWriteBack {

    // MARK: - Properties

    /// 記住序號，並依序重做寫入
    private let coordinator: LedgerWriteCoordinator

    /// 在 SwiftData 重做一筆寫入
    private let replay: Replay

    /// 記錄一次重做的結果
    private let recordWrite: RecordWrite

    // MARK: - Init

    /// 指定交給哪一個協調者，以及重做與記錄的方式
    ///
    /// - Parameters:
    ///   - coordinator: 記住序號，並依序重做寫入
    ///   - replay: 在 SwiftData 重做一筆寫入
    ///   - recordWrite: 記錄一次重做的結果
    init(
        coordinator: LedgerWriteCoordinator,
        replay: @escaping Replay,
        recordWrite: @escaping RecordWrite
    ) {
        self.coordinator = coordinator
        self.replay = replay
        self.recordWrite = recordWrite
        super.init()
    }

    // MARK: - Internal Method

    /// 取得下一筆寫入的序號並存檔
    ///
    /// - Returns: 這一筆寫入的序號
    func beginWrite() -> Int64 {
        coordinator.beginWrite()
    }

    /// 排入一筆寫入的重做；沒有寫入時只推進序號
    ///
    /// - Parameters:
    ///   - sequence: 寫入的序號
    ///   - operation: 要重做的寫入，沒有寫入時為 `nil`
    ///   - resultCode: 寫入的結果
    func finishWrite(
        sequence: Int64,
        operation: (any SharedData.WriteBackOperation)?,
        resultCode: SharedData.WriteResultCode
    ) {
        guard resultCode == .WRITTEN, let operation else {
            coordinator.finishWrite(sequence, replay: nil)
            return
        }

        let committedOperation = KotlinReference(operation)
        coordinator.finishWrite(sequence) { [replay, recordWrite] in
            let outcome = await replay(committedOperation)
            await recordWrite(committedOperation.object.name, outcome)
            return outcome
        }
    }
}

// MARK: - Nested Types

extension LedgerWriteBackHook {

    /// 在 SwiftData 重做一筆寫入
    typealias Replay = @Sendable (
        _ operation: KotlinReference<any SharedData.WriteBackOperation>
    ) async -> MirroredWriteOutcome

    /// 記錄一次重做的結果；和共用資料庫不同或結果不明時，另外要求比對
    typealias RecordWrite = @Sendable (
        _ operationName: String,
        _ outcome: MirroredWriteOutcome
    ) async -> Void
}
