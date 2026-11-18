//
//  LookupWriteFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/17.
//

/// 主檔寫入失敗的類型，決定一次性失敗通知的說明文字
enum LookupWriteFailure: Sendable {

    /// 新增主檔失敗
    case add

    /// 刪除主檔失敗
    case delete

    /// 改名失敗
    case rename

    /// 付款方式更正失敗
    case paymentMethodEdit
}
