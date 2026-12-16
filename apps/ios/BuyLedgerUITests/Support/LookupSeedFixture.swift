//
//  LookupSeedFixture.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/16.
//

/// 多個資料夾共用的主檔種子名稱，對應 `lookupsOnly` 等含主檔的種子
enum LookupSeedFixture {

    // MARK: - Properties

    /// 收取平台手續費 5%，接受信用卡 (金流手續費 2%) 的訂單來源
    static let shopeeOrderSource = "蝦皮"

    /// 接受信用卡 (金流手續費 2.75%) 的訂單來源
    static let officialSiteOrderSource = "官方網站"

    /// 只接受銀行轉帳的訂單來源
    static let instagramOrderSource = "Instagram"

    /// 蝦皮與官方網站都接受的付款方式
    static let creditCardPaymentMethod = "信用卡"

    /// Instagram 唯一接受的付款方式
    static let bankTransferPaymentMethod = "銀行轉帳"

    /// 帶無卡旗標、沒有任何訂單來源接受的付款方式
    static let cardlessPaymentMethod = "無卡"

    /// 新訂單自動帶入、預設 1.5% 的比例費用項目
    static let cardFeeItem = "刷卡手續費"

    /// 由蝦皮帶入的比例費用項目，預設值為 0
    static let platformFeeItem = "平台手續費"

    /// 由付款方式組合帶入的比例費用項目
    static let paymentProcessingFeeItem = "金流手續費"

    /// 不自動帶入、預設 30 元的固定金額費用項目
    static let packagingFeeItem = "包材費"
}
