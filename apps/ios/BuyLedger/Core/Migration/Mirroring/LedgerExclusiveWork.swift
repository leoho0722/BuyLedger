//
//  LedgerExclusiveWork.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData
import KotlinRuntime

/// 在共用模組寫入器的排他區段內執行一次的工作，執行期間沒有帳本寫入
///
/// - Important: 工作裡不可以寫入帳本，也不可以呼叫 `LedgerWriteCoordinator` 的控制方法，
///   它們都在等同一個鎖，會永遠等不到
final class LedgerExclusiveWork: KotlinBase, SharedData.ExclusiveWork {

    // MARK: - Properties

    /// 目前的程式是否在排他區段內執行；區段內啟動而不等待的工作要用 `startOutside(priority:_:)`，才不會繼承
    @TaskLocal static var isInside = false

    /// 在排他區段內要求等同一個鎖時執行；只有測試會換掉
    @TaskLocal static var reportMisuse: @Sendable (String) -> Void = { message in
        fatalError(message)
    }

    /// 要執行的工作
    private let work: @Sendable () async -> Void

    // MARK: - Init

    /// 指定要執行的工作
    ///
    /// - Parameter work: 要執行的工作；它的結果由呼叫端自己保存
    init(_ work: @escaping @Sendable () async -> Void) {
        self.work = work
        super.init()
    }

    // MARK: - Internal Method

    /// 執行工作
    func run() async throws {
        await Self.$isInside.withValue(true) {
            await work()
        }
    }

    /// 啟動一件不等待的工作；在排他區段內啟動時，它不算在區段內執行
    ///
    /// - Parameters:
    ///   - priority: 工作的優先權，`nil` 時和呼叫端相同
    ///   - work: 要執行的工作
    static func startOutside(
        priority: TaskPriority? = nil,
        _ work: @escaping @Sendable () async -> Void
    ) {
        $isInside.withValue(false) {
            _ = Task(priority: priority) {
                await work()
            }
        }
    }

    /// 等待寫入器的鎖之前呼叫；已經在排他區段內時回報誤用，不會無聲卡住
    ///
    /// - Parameter operation: 要等待鎖的操作
    static func requireOutside(_ operation: StaticString = #function) {
        if isInside {
            reportMisuse("排他區段內不可以呼叫 \(operation)，它在等同一個鎖")
        }
    }
}
