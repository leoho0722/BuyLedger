//
//  SharedCalendarReminderScheduler.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime

/// 以 `CalendarReminderService` 提供共用程式碼的行事曆提醒
final class SharedCalendarReminderScheduler: KotlinBase,
    SharedCapabilities.CalendarReminderScheduler {

    // MARK: - Properties

    /// 取用行事曆提醒服務
    private let makeService: MakeService

    // MARK: - Init

    /// 指定取用行事曆提醒服務的方式，建立時不取用
    ///
    /// - Parameter makeService: 每次呼叫時取用行事曆提醒服務
    init(makeService: @escaping MakeService) {
        self.makeService = makeService
        super.init()
    }

    // MARK: - Internal Method

    /// 目前的行事曆權限，不詢問使用者
    ///
    /// - Returns: 目前的權限
    func access() -> SharedCapabilities.CalendarAccess {
        guard let result = makeService().currentAccess() else {
            return .NOT_DETERMINED
        }
        return sharedAccess(for: result)
    }

    /// 要求行事曆權限，已經決定過時系統直接回覆
    ///
    /// - Returns: 詢問之後的權限
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func requestAccess() async throws -> SharedCapabilities.CalendarAccess {
        let service = makeService()
        let (results, continuation) = AsyncStream.makeStream(of: CalendarAccessResult.self)
        // 系統的權限詢問無法取消；另起 `Task` 詢問，呼叫端取消時才能不等使用者回答就返回
        Task {
            continuation.yield(await service.requestAccess())
            continuation.finish()
        }
        for await result in results {
            return sharedAccess(for: result)
        }
        throw CancellationError()
    }

    /// 建立全天提醒事件
    ///
    /// 事件一旦寫入就要交回識別碼，否則之後無法移除，所以取消時不丟出錯誤
    ///
    /// - Parameter reminder: 要建立的提醒
    /// - Returns: 事件識別碼或失敗的種類
    /// - Throws: 不丟出錯誤
    func addReminder(
        reminder: SharedCapabilities.CalendarReminder
    ) async throws -> any SharedCapabilities.CalendarReminderCreation {
        let service = makeService()
        let title = Campaign.reminderTitle(name: reminder.campaignName)
        let date = EpochMilliseconds(reminder.dayStartEpochMillis).date
        let alarmOffset = TimeInterval(reminder.alarmMinuteOfDay * 60)
        do throws(CalendarReminderError) {
            let identifier = try await service.addReminder(title, date, alarmOffset)
            return SharedCapabilities.CalendarReminderCreation.Created(eventIdentifier: identifier)
        } catch {
            switch error {
            case .noWritableCalendar:
                return SharedCapabilities.CalendarReminderCreation.NoWritableCalendar.shared

            case .eventIdentifierMissing, .system:
                return SharedCapabilities.CalendarReminderCreation.Failed.shared
            }
        }
    }

    /// 移除提醒事件，事件已經不存在時也算成功；沒有完整權限時不詢問，直接回報失敗
    ///
    /// 系統的事件識別碼不會指向別的事件，不需要再以開團確認
    ///
    /// - Parameters:
    ///   - campaignId: 事件所屬開團的識別碼，不使用
    ///   - eventIdentifier: 事件識別碼
    /// - Returns: 沒有完整權限或移除失敗時為 `false`
    /// - Throws: 不丟出錯誤
    func removeReminder(campaignId: String, eventIdentifier: String) async throws -> Bool {
        let service = makeService()
        // 沒有完整權限時系統查不到事件，不能當成事件已經不存在
        guard service.currentAccess() == .granted else {
            return false
        }
        do throws(CalendarReminderError) {
            try await service.removeReminder(eventIdentifier)
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Nested Types

extension SharedCalendarReminderScheduler {

    /// 取用行事曆提醒服務
    ///
    /// - Returns: 目前使用的行事曆提醒服務
    typealias MakeService = @Sendable () -> CalendarReminderService
}

// MARK: - Private Method

private extension SharedCalendarReminderScheduler {

    /// 把授權結果轉成共用的權限
    ///
    /// - Parameter result: 行事曆提醒服務的授權結果
    /// - Returns: 對應的權限
    func sharedAccess(for result: CalendarAccessResult) -> SharedCapabilities.CalendarAccess {
        switch result {
        case .granted:
            return .GRANTED

        case .denied:
            return .DENIED

        case .restricted:
            return .RESTRICTED
        }
    }
}
