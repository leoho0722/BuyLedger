//
//  CalendarReminderService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension CalendarReminderService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            currentAccess: UnsetOperation(name: "CalendarReminderService.currentAccess")
                .returning(.denied),
            requestAccess: UnsetOperation(name: "CalendarReminderService.requestAccess")
                .returning(.denied),
            addReminder: UnsetOperation(name: "CalendarReminderService.addReminder").returning(""),
            removeReminder: UnsetOperation(name: "CalendarReminderService.removeReminder")
                .returningNothing()
        )
    }
}
