//
//  FeeItemRejectionMessageTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/18.
//

import Foundation
import Testing

@testable import BuyLedger

/// `FeeItemRejection` 的單元測試，涵蓋表單上的說明文字以 catalog key 攜帶，比例範圍的百分比依畫面語系格式化
struct FeeItemRejectionMessageTests {

    /// 驗證中文語系的比例範圍說明，0% 與 100% 依語系帶入位置參數
    @Test
    func localizedMessage_比例超出範圍_中文語系帶入百分比() {
        // Given
        let rejection = FeeItemRejection.invalidValue(.rateOutOfRange)
        let locale = AppLanguage.traditionalChinese.locale

        // When
        let resource = rejection.localizedMessage(locale: locale)

        // Then
        #expect(resource.key == "orders.lookup.message.feeItemRateRange")
        #expect(AppLanguage.resolve(resource, locale: locale) == "比例須介於 0% 至 100% 之間")
    }

    /// 驗證英文語系的比例範圍說明，0% 與 100% 依語系帶入位置參數
    @Test
    func localizedMessage_比例超出範圍_英文語系帶入百分比() {
        // Given
        let rejection = FeeItemRejection.invalidValue(.rateOutOfRange)
        let locale = AppLanguage.english.locale

        // When
        let resource = rejection.localizedMessage(locale: locale)

        // Then
        #expect(resource.key == "orders.lookup.message.feeItemRateRange")
        #expect(
            AppLanguage.resolve(resource, locale: locale)
                == "The rate must be between 0% and 100%."
        )
    }

    /// 驗證通知用的比例超出範圍說明是不含百分比的專屬文字，不是寫入失敗的重試提示
    @Test
    func message_比例超出範圍_回傳不含數字的專屬說明() {
        // Given
        let rejection = FeeItemRejection.invalidValue(.rateOutOfRange)

        // When
        let resource = rejection.message

        // Then
        #expect(resource.key == "orders.lookup.message.feeItemRateInvalid")
        #expect(
            AppLanguage.resolve(resource, locale: AppLanguage.traditionalChinese.locale)
                == "比例超出可設定的範圍"
        )
        #expect(
            AppLanguage.resolve(resource, locale: AppLanguage.english.locale)
                == "The rate is outside the allowed range."
        )
    }

    /// 驗證被訂單來源引用的說明以 catalog key 攜帶，訂單來源名稱帶入位置參數
    @Test
    func localizedMessage_計算方式被引用_帶入訂單來源名稱() {
        // Given
        let rejection = FeeItemRejection.calculationLocked(referencingOrderSources: ["蝦皮"])
        let locale = AppLanguage.traditionalChinese.locale

        // When
        let resource = rejection.localizedMessage(locale: locale)

        // Then
        #expect(resource.key == "orders.lookup.message.feeItemCalculationLocked")
        #expect(AppLanguage.resolve(resource, locale: locale) == "無法變更算法，以下訂單來源正在使用此費用項目：蝦皮")
        #expect(
            AppLanguage.resolve(resource, locale: AppLanguage.english.locale)
                == "The calculation cannot be changed while these order sources use this fee item: 蝦皮"
        )
    }
}
