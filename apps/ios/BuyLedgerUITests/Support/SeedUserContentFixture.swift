//
//  SeedUserContentFixture.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/26.
//

/// `campaignsWithOrders` 種子裡的中文使用者資料，英文介面仍應原樣顯示
struct SeedUserContentFixture {

    // MARK: - Properties

    /// 訂單的客戶名稱
    let customerNames = ["林書宇", "Mika 周", "Ariel 陳", "Joyce 黃", "Vivi 王", "Iris 楊"]

    /// 訂單的商品名稱
    let productNames = [
        "Tamburins 香水 Chamo 50ml",
        "Snidel 春季針織外套 (M)",
        "Polène Numéro Un Nano 米色",
        "Sulwhasoo 滋陰生 60ml",
        "Innisfree 綠茶精華 80ml",
        "Adererror 標準 Logo Tee 黑",
        "Hince 絲絨唇釉 #07",
        "Matin Kim 寬版牛仔褲 (S)",
    ]

    /// 訂單備註
    let orderNotes = [
        "客戶指定到貨後先拍照確認，再安排出貨。",
        "報價中，待客戶確認顏色後再下單。",
        "已收訂金，尾款到貨後結清。",
        "原訂單 A 備註。\n----------\n原訂單 B 備註。",
    ]

    /// 開團名稱與備註
    let campaignTexts = ["四月韓國團", "三月日本團", "美妝與服飾為主，集運倉收滿即出。"]

    /// 商品類別、付款方式、訂單來源、對帳狀態與費用項目的名稱
    let lookupNames = [
        "美妝",
        "服飾",
        "精品",
        "生活雜貨",
        "待對帳",
        "對帳成功",
        "對帳失敗",
        "代購社團",
        "貨到付款",
        LookupSeedFixture.shopeeOrderSource,
        LookupSeedFixture.officialSiteOrderSource,
        LookupSeedFixture.creditCardPaymentMethod,
        LookupSeedFixture.bankTransferPaymentMethod,
        LookupSeedFixture.cardlessPaymentMethod,
        LookupSeedFixture.cardFeeItem,
        LookupSeedFixture.platformFeeItem,
        LookupSeedFixture.paymentProcessingFeeItem,
        LookupSeedFixture.packagingFeeItem,
    ]

    /// 語言選項以該語言自己的名稱顯示
    let languageEndonyms = ["正體中文"]
}

// MARK: - Computed Properties

extension SeedUserContentFixture {

    /// 英文介面允許原樣出現的全部中文內容
    var all: [String] {
        customerNames + productNames + orderNotes + campaignTexts + lookupNames + languageEndonyms
    }
}
