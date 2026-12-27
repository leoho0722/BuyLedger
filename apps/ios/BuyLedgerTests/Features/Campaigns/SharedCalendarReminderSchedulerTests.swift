//
//  SharedCalendarReminderSchedulerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import Testing

@testable import BuyLedger

/// `SharedCalendarReminderScheduler` 轉換權限、提醒內容與失敗種類的單元測試
@Suite(.timeLimit(.hangLimit))
struct SharedCalendarReminderSchedulerTests {

    /// 驗證服務回報的目前權限逐一對應，還沒決定時是尚未詢問
    @Test("目前的權限逐一對應")
    func access_每一種結果_對應() {
        // Given
        let results: [CalendarAccessResult?] = [nil, .granted, .denied, .restricted]

        // When
        let accesses = results.map { makeScheduler(currentAccess: $0).access() }

        // Then
        #expect(accesses == [.NOT_DETERMINED, .GRANTED, .DENIED, .RESTRICTED])
    }

    /// 驗證詢問權限的三種結果逐一對應
    ///
    /// - Throws: 詢問權限失敗時丟出錯誤
    @Test("詢問權限的結果逐一對應")
    func requestAccess_每一種結果_對應() async throws {
        // Given
        let results: [CalendarAccessResult] = [.granted, .denied, .restricted]
        var accesses: [SharedCapabilities.CalendarAccess] = []

        // When
        for result in results {
            let scheduler = makeScheduler(requestAccess: { result })
            accesses.append(try await scheduler.requestAccess())
        }

        // Then
        #expect(accesses == [.GRANTED, .DENIED, .RESTRICTED])
    }

    /// 驗證使用者還沒回答就被取消時立刻返回取消錯誤
    @Test("等待使用者回答時取消會立刻返回")
    func requestAccess_呼叫端取消_丟出取消錯誤() async {
        // Given
        let asked = Signal()
        let answered = Signal()
        let scheduler = KotlinReference(
            makeScheduler(requestAccess: {
                asked.send()
                await answered.wait()
                return .granted
            })
        )
        let task = Task { _ = try await scheduler.object.requestAccess() }
        await asked.wait()

        // When
        task.cancel()

        // Then
        await #expect(throws: CancellationError.self) { try await task.value }
        answered.send()
    }

    // spectra-scenario: campaign-calendar-reminder / All-day event on the chosen date with alert at the chosen time
    /// 驗證共用程式碼交來的提醒寫成提醒當天的全天事件，標題帶開團名稱，提示時間是從當天開始算的秒數
    ///
    /// - Parameter timeZoneId: 裝置的時區
    /// - Throws: 找不到時區、組不出日期或建立提醒失敗時丟出錯誤
    @Test("提醒寫成當天的全天事件並帶提示時間", arguments: ["Asia/Taipei", "America/Los_Angeles"])
    func addReminder_共用的提醒內容_寫入當天的全天事件(timeZoneId: String) async throws {
        // Given
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: timeZoneId))
        let eventDay = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 4, day: 20))
        )
        let written = LockedValue<[WrittenEvent]>([])
        let scheduler = makeScheduler(addReminder: { title, date, alarmOffset in
            written.withValue {
                $0.append(WrittenEvent(title: title, date: date, alarmOffset: alarmOffset))
            }
            return "event-1"
        })

        // When
        let creation = try await scheduler.addReminder(
            reminder: SharedCapabilities.CalendarReminder(
                campaignId: "C1",
                campaignName: "四月團",
                dayStartEpochMillis: EpochMilliseconds(eventDay).value,
                alarmMinuteOfDay: 18 * 60
            )
        )

        // Then
        #expect(
            written.value == [
                WrittenEvent(
                    title: "「四月團」訂購提醒",
                    date: eventDay,
                    alarmOffset: 18 * 60 * 60
                ),
            ]
        )
        #expect(label(of: creation) == "created:event-1")
    }

    /// 驗證建立失敗時分辨沒有可寫入的行事曆與其他失敗
    ///
    /// - Parameter failure: 服務丟出的錯誤與預期的結果
    /// - Throws: 建立提醒丟出錯誤時
    @Test(
        "建立失敗時分辨沒有行事曆與其他原因",
        arguments: [CreationFailure.noWritableCalendar, .identifierMissing, .system]
    )
    func addReminder_服務丟出錯誤_交回失敗種類(failure: CreationFailure) async throws {
        // Given
        let scheduler = makeScheduler(addReminder: { _, _, _ throws(CalendarReminderError) in
            throw failure.error
        })

        // When
        let creation = try await scheduler.addReminder(reminder: makeReminder())

        // Then
        #expect(label(of: creation) == failure.expectedLabel)
    }

    /// 驗證呼叫端取消時事件照樣建立並交回識別碼，之後才能移除
    ///
    /// - Throws: 建立提醒失敗時丟出錯誤
    @Test("取消時仍交回已建立事件的識別碼")
    func addReminder_呼叫端已取消_仍交回識別碼() async throws {
        // Given
        let scheduler = KotlinReference(makeScheduler(addReminder: { _, _, _ in "event-1" }))
        let reminderName = "四月團"

        // When
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            let creation = try await scheduler.object.addReminder(
                reminder: SharedCapabilities.CalendarReminder(
                    campaignId: "C1",
                    campaignName: reminderName,
                    dayStartEpochMillis: 0,
                    alarmMinuteOfDay: 540
                )
            )
            guard case .created(let created) = creation.sealedType() else {
                return ""
            }
            return created.value.eventIdentifier
        }
        let identifier = try await task.value

        // Then
        #expect(identifier == "event-1")
    }

    /// 驗證移除時把識別碼交給服務，服務丟出錯誤時回報失敗
    ///
    /// - Parameter isFailing: 服務是否丟出錯誤
    /// - Throws: 移除提醒丟出錯誤時
    @Test("移除時交出識別碼，失敗時回報", arguments: [false, true])
    func removeReminder_服務回報結果_交回是否成功(isFailing: Bool) async throws {
        // Given
        let removed = LockedValue<[String]>([])
        let scheduler = makeScheduler(removeReminder: { identifier throws(CalendarReminderError) in
            removed.withValue { $0.append(identifier) }
            if isFailing {
                throw .system(underlying: TestErrors.makeUnderlyingError(message: "移除失敗"))
            }
        })

        // When
        let isRemoved = try await scheduler.removeReminder(
            campaignId: "C1",
            eventIdentifier: "event-1"
        )

        // Then
        #expect(isRemoved == !isFailing)
        #expect(removed.value == ["event-1"])
    }

    // spectra-scenario: campaign-calendar-reminder / Reminder removal without calendar access tells the user
    /// 驗證沒有完整權限時回報移除失敗，不詢問權限，也不呼叫服務移除
    ///
    /// - Parameter currentAccess: 服務回報的目前權限
    /// - Throws: 移除提醒丟出錯誤時
    @Test(
        "沒有完整權限時回報移除失敗且不詢問",
        arguments: [nil, .denied, .restricted] as [CalendarAccessResult?]
    )
    func removeReminder_沒有完整權限_回報失敗且不詢問(
        currentAccess: CalendarAccessResult?
    ) async throws {
        // Given
        let calls = EventLog()
        let scheduler = makeScheduler(
            currentAccess: currentAccess,
            requestAccess: {
                calls.append("requestAccess")
                return .granted
            },
            removeReminder: { calls.append($0) }
        )

        // When
        let isRemoved = try await scheduler.removeReminder(
            campaignId: "C1",
            eventIdentifier: "event-1"
        )

        // Then
        #expect(!isRemoved)
        #expect(calls.events.isEmpty)
    }

    /// 驗證建立能力時不取用行事曆提醒服務
    @Test("建立時不取用行事曆提醒服務")
    func init_建立能力_不取用服務() {
        // Given
        let accessCount = LockedValue(0)

        // When
        _ = SharedCalendarReminderScheduler {
            accessCount.withValue { $0 += 1 }
            return CalendarReminderService.unset
        }

        // Then
        #expect(accessCount.value == 0)
    }
}

// MARK: - Nested Types

extension SharedCalendarReminderSchedulerTests {

    /// 服務建立事件失敗的種類
    enum CreationFailure: CaseIterable, Sendable {

        /// 沒有可寫入的行事曆
        case noWritableCalendar

        /// 取不到事件識別碼
        case identifierMissing

        /// 系統行事曆回報錯誤
        case system
    }
}

private extension SharedCalendarReminderSchedulerTests {

    /// 寫進行事曆的事件內容
    struct WrittenEvent: Equatable, Sendable {

        /// 事件標題
        let title: String

        /// 全天事件的日期
        let date: Date

        /// 從當天零點到提示時間的秒數
        let alarmOffset: TimeInterval
    }
}

private extension SharedCalendarReminderSchedulerTests.CreationFailure {

    /// 服務丟出的錯誤
    var error: CalendarReminderError {
        switch self {
        case .noWritableCalendar:
            return .noWritableCalendar

        case .identifierMissing:
            return .eventIdentifierMissing

        case .system:
            return .system(underlying: TestErrors.makeUnderlyingError(message: "儲存失敗"))
        }
    }

    /// 預期的建立結果
    var expectedLabel: String {
        switch self {
        case .noWritableCalendar:
            return "noWritableCalendar"

        case .identifierMissing, .system:
            return "failed"
        }
    }
}

// MARK: - Private Method

private extension SharedCalendarReminderSchedulerTests {

    /// 以固定行為建立能力
    ///
    /// - Parameters:
    ///   - currentAccess: 服務回報的目前權限
    ///   - requestAccess: 詢問權限的行為
    ///   - addReminder: 建立事件的行為
    ///   - removeReminder: 移除事件的行為
    /// - Returns: 包住替身服務的能力
    func makeScheduler(
        currentAccess: CalendarAccessResult? = .granted,
        requestAccess: @escaping CalendarReminderService.RequestAccess = { .granted },
        addReminder: @escaping CalendarReminderService.AddReminder = { _, _, _ in "event-1" },
        removeReminder: @escaping CalendarReminderService.RemoveReminder = { _ in }
    ) -> SharedCalendarReminderScheduler {
        let service = CalendarReminderService(
            currentAccess: { currentAccess },
            requestAccess: requestAccess,
            addReminder: addReminder,
            removeReminder: removeReminder
        )
        return SharedCalendarReminderScheduler { service }
    }

    /// 建立固定內容的提醒
    ///
    /// - Returns: 提醒
    func makeReminder() -> SharedCapabilities.CalendarReminder {
        SharedCapabilities.CalendarReminder(
            campaignId: "C1",
            campaignName: "四月團",
            dayStartEpochMillis: 1_774_972_800_000,
            alarmMinuteOfDay: 540
        )
    }

    /// 把建立結果轉成可以比較的文字
    ///
    /// - Parameter creation: 建立結果
    /// - Returns: 結果的名稱，建立成功時帶事件識別碼
    func label(of creation: any SharedCapabilities.CalendarReminderCreation) -> String {
        switch creation.sealedType() {
        case .created(let created):
            return "created:\(created.value.eventIdentifier)"

        case .noWritableCalendar:
            return "noWritableCalendar"

        case .failed:
            return "failed"
        }
    }
}
