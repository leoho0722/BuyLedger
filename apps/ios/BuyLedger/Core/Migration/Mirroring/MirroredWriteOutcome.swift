//
//  MirroredWriteOutcome.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 在第二個資料庫重做一次寫入的結果
enum MirroredWriteOutcome: Equatable, Sendable {

    /// 和主要來源相同
    case same

    /// 兩邊的結果不同，包含重做失敗
    ///
    /// - Parameter difference: 不同的地方
    case different(ReturnedContentDifference)

    /// 不能確定其中一邊有沒有寫進去，例如等待途中被取消
    case unknown

    // MARK: - Init

    /// 在 SwiftData 重做一筆共用資料庫已經提交的寫入
    ///
    /// - Parameters:
    ///   - committed: 共用資料庫交回的內容，沒有內容時是空的
    ///   - replay: 在 SwiftData 重做，並攤平它交回的內容；失敗時比較失敗的代碼
    init<Failure: MirroredOperationError>(
        comparingWith committed: ReturnedContent = ReturnedContent(),
        _ replay: () async throws(Failure) -> ReturnedContent
    ) async {
        let content: ReturnedContent
        do throws(Failure) {
            content = try await replay()
        } catch {
            guard !error.isOutcomeUnknown else {
                self = .unknown
                return
            }
            content = ReturnedContent(resultCode: error.resultCode)
        }
        self = content.difference(from: committed).map { .different($0) } ?? .same
    }
}
