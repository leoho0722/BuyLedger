//
//  BLAccessibilityID+More.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

// MARK: - Nested Types

extension BLAccessibilityID {

    /// 更多分頁
    enum More {

        /// 更多分頁的根 accessibility identifier
        static let root = "more.root"

        /// 更多分頁各列的目的地 key
        enum Row: String {

            /// 匯率工具
            case fx

            /// 客戶名單
            case customers

            /// 報價試算
            case quote

            /// 訂單來源主檔
            case orderSources

            /// 商品類別主檔
            case categories

            /// 付款方式主檔
            case paymentMethods

            /// 費用項目主檔
            case feeItems

            /// 對帳狀態主檔
            case reconciliationStatuses

            /// 設定頁
            case settings
        }

        /// 取得導向各工具與設定列的識別碼 (以目的地 key 指定)
        ///
        /// - Parameter row: 更多分頁目的地
        /// - Returns: 對應目的地列的 accessibility identifier
        static func row(_ row: Row) -> String {
            option("more.row", key: row.rawValue)
        }
    }

    /// 客戶名單
    enum Customers {

        /// 客戶清單的根 accessibility identifier
        static let listRoot = "customers.list.root"

        /// 客戶清單無資料狀態容器
        static let listEmptyState = "customers.list.emptyState"

        /// 客戶清單載入中的進度指示器
        static let listLoading = "customers.list.loading"

        /// 客戶清單載入失敗畫面的容器
        static let listLoadFailure = "customers.list.loadFailure"

        /// 客戶清單載入失敗畫面的重試鍵
        static let listLoadFailureRetryButton = "customers.list.loadFailure.retryButton"

        /// 取得 Top 3 卡片的識別碼，以客戶名稱識別
        ///
        /// - Parameter customerName: 客戶名稱
        /// - Returns: 對應 Top 卡片的 accessibility identifier
        static func topCard(customerName: String) -> String {
            BLAccessibilityID.row("customers.topCard", key: customerName)
        }

        /// 取得全部客戶列的識別碼，以客戶名稱識別
        ///
        /// - Parameter customerName: 客戶名稱
        /// - Returns: 對應客戶列的 accessibility identifier
        static func row(customerName: String) -> String {
            BLAccessibilityID.row("customers.list.row", key: customerName)
        }
    }

    /// 匯率工具
    enum Fx {

        /// 匯率工具的根 accessibility identifier
        static let root = "fx.root"

        /// 匯率查詢狀態橫幅
        static let statusBanner = "fx.statusBanner"

        /// 匯率狀態橫幅的載入中指示器
        static let loading = "fx.loading"

        /// 匯率狀態橫幅的失敗訊息
        static let loadFailure = "fx.loadFailure"

        /// 匯率狀態橫幅的重試鍵
        static let retryButton = "fx.retryButton"

        /// 幣別選擇按鈕
        static let currencyPickerButton = "fx.currencyPickerButton"

        /// 金額輸入欄位
        static let amountField = "fx.amountField"

        /// 換算後金額
        static let convertedValue = "fx.convertedValue"

        /// 取得快捷金額按鈕的識別碼，以未格式化的金額字串識別
        ///
        /// - Parameter amount: 不含千分位與小數點的金額字串
        /// - Returns: 對應快捷金額按鈕的 accessibility identifier
        static func presetAmountButton(amount: String) -> String {
            BLAccessibilityID.row("fx.presetAmountButton", key: amount)
        }
    }

    /// 報價試算
    enum Quote {

        /// 報價試算頁的根 accessibility identifier
        static let root = "quote.root"

        /// 幣別選擇按鈕
        static let currencyPickerButton = "quote.currencyPickerButton"

        /// 本金輸入欄位
        static let principalField = "quote.principalField"

        /// 當地運費輸入欄位
        static let localShippingField = "quote.localShippingField"

        /// 國際運費輸入欄位
        static let internationalShippingField = "quote.internationalShippingField"

        /// 國內運費輸入欄位
        static let domesticShippingField = "quote.domesticShippingField"

        /// 訂單來源選擇列
        static let orderSourceRow = "quote.orderSourceRow"

        /// 付款方式選擇列
        static let paymentMethodRow = "quote.paymentMethodRow"

        /// 加入費用按鈕
        static let addFeeButton = "quote.addFeeButton"

        /// 目標毛利率輸入欄位
        static let targetMarginField = "quote.targetMarginField"

        /// 建議售價
        static let suggestedPriceValue = "quote.suggestedPriceValue"

        /// 可用比例用盡時狀態橫幅中的說明文字
        static let marginLimitMessage = "quote.marginLimitMessage"

        /// 報價試算狀態橫幅
        static let statusBanner = "quote.statusBanner"

        /// 報價狀態橫幅的載入中指示器
        static let loading = "quote.loading"

        /// 報價狀態橫幅的失敗訊息
        static let loadFailure = "quote.loadFailure"

        /// 報價試算重新載入按鈕
        static let retryButton = "quote.retryButton"

        /// 取得費用列的識別碼，以費用名稱識別
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 對應費用列的 accessibility identifier
        static func feeRow(_ name: String) -> String {
            row("quote.feeRow", key: name)
        }

        /// 取得費用數值欄的識別碼，以費用名稱識別
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 對應費用數值欄的 accessibility identifier
        static func feeValueField(_ name: String) -> String {
            row("quote.feeValueField", key: name)
        }

        /// 取得費用刪除按鈕的識別碼，以費用名稱識別
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 對應費用刪除按鈕的 accessibility identifier
        static func feeDeleteButton(_ name: String) -> String {
            row("quote.feeDeleteButton", key: name)
        }

        /// 取得成本拆解列的識別碼，以成本明細種類的識別字串識別
        ///
        /// - Parameter identifier: 成本明細種類的識別字串，費用為 `fee:` 加費用名稱
        /// - Returns: 對應成本拆解列的 accessibility identifier
        static func breakdownRow(_ identifier: String) -> String {
            row("quote.breakdownRow", key: identifier)
        }
    }

    /// 設定頁
    enum Settings {

        /// 設定頁的根 accessibility identifier
        static let root = "settings.root"

        /// 語言選擇器
        static let languagePicker = "settings.languagePicker"

        /// 預設幣別選擇列
        static let defaultCurrencyRow = "settings.defaultCurrencyRow"

        /// 每月目標金額欄位
        static let monthlyGoalField = "settings.monthlyGoalField"

        /// AI 摘要功能切換鈕
        static let aiSummaryToggle = "settings.aiSummaryToggle"

        /// AI 摘要模型選擇列
        static let aiSummaryModelRow = "settings.aiSummaryModelRow"

        /// 無法取得可選擇的 AI 摘要模型時的說明
        static let aiSummaryModelsUnavailable = "settings.aiSummaryModelsUnavailable"

        /// 重新取得可選擇的 AI 摘要模型
        static let aiSummaryModelsRetryButton = "settings.aiSummaryModelsRetryButton"

        /// AI 摘要金鑰列，點選後開啟自填金鑰的 sheet
        static let aiKeyRow = "settings.aiKeyRow"

        /// 自填金鑰 sheet 的表單
        static let aiKeyEditorRoot = "settings.aiKeyEditor.root"

        /// 自填金鑰的輸入欄
        static let aiKeyField = "settings.aiKeyEditor.keyField"

        /// 自填金鑰 sheet 的取消鍵
        static let aiKeyCancelButton = "settings.aiKeyEditor.cancelButton"

        /// 自填金鑰 sheet 的儲存鍵
        static let aiKeySaveButton = "settings.aiKeyEditor.saveButton"

        /// 沒有存成功或沒有清除的說明
        static let aiKeyProblemMessage = "settings.aiKeyEditor.problemMessage"

        /// 清除自填金鑰的按鈕
        static let aiKeyClearButton = "settings.aiKeyEditor.clearButton"

        /// 確認清除對話框的清除鍵
        static let aiKeyClearConfirmButton = "settings.aiKeyEditor.clearConfirmButton"

        /// 帳本鎖定功能切換鈕
        static let appLockToggle = "settings.appLockToggle"

        /// 收集紀錄的切換鈕
        static let telemetryToggle = "settings.telemetryToggle"

        /// 開啟隱私權政策的連結
        static let privacyPolicyLink = "settings.privacyPolicyLink"

        /// App 版本列
        static let versionRow = "settings.versionRow"

        /// 資料遷移狀態列
        static let dataMigrationRow = "settings.dataMigrationRow"

        /// 取得語言選項的識別碼，以語言選項識別值指定
        ///
        /// - Parameter key: 語言選項識別值
        /// - Returns: 對應語言選項的 accessibility identifier
        static func languageOption(_ key: String) -> String {
            option("settings.languageOption", key: key)
        }
    }

    /// 資料遷移狀態頁
    enum MigrationStatus {

        /// 狀態頁的根 accessibility identifier
        static let root = "migrationStatus.root"

        /// 目前模式的列
        static let modeRow = "migrationStatus.modeRow"

        /// 資料能不能正常使用，或需要處理的原因
        static let statusMessage = "migrationStatus.statusMessage"

        /// 匯入完成時間的列
        static let completionTimeRow = "migrationStatus.completionTimeRow"

        /// 重新檢查按鈕
        static let recheckButton = "migrationStatus.recheckButton"

        /// 改用共用資料庫的時間的列
        static let switchTimeRow = "migrationStatus.switchTimeRow"

        /// 舊資料停用時間的列
        static let retirementTimeRow = "migrationStatus.retirementTimeRow"

        /// 舊資料截止日期的列
        static let dataThroughRow = "migrationStatus.dataThroughRow"

        /// 移開保留的共用資料庫數量的列
        static let movedAsideCountRow = "migrationStatus.movedAsideCountRow"

        /// 取得筆數列的識別碼，以紀錄種類指定
        ///
        /// - Parameter entity: 紀錄種類的原始字串
        /// - Returns: 對應筆數列的 accessibility identifier
        static func countRow(_ entity: String) -> String {
            row("migrationStatus.countRow", key: entity)
        }
    }

    /// 主檔管理頁面與付款方式編輯表單
    enum LookupManagement {

        /// 主檔管理頁面的根 accessibility identifier
        static let root = "lookupManagement.root"

        /// 新增主檔項目的按鈕
        static let addButton = "lookupManagement.addButton"

        /// 主檔清單標題「目前已建立 N 項」的 accessibility identifier
        static let itemCountHeader = "lookupManagement.itemCountHeader"

        /// 單欄名稱表單的根 accessibility identifier，用於計數呈現中的名稱表單
        static let nameEditorRoot = "lookupManagement.nameEditor.root"

        /// 單欄名稱表單的輸入欄位
        static let nameField = "lookupManagement.nameField"

        /// 單欄名稱表單的送出按鈕
        static let nameSubmitButton = "lookupManagement.nameSubmitButton"

        /// 單欄名稱表單的取消按鈕
        static let nameCancelButton = "lookupManagement.nameCancelButton"

        /// 單欄名稱表單捨棄確認彈窗的捨棄按鈕
        static let discardAlertDiscardButton = "lookupManagement.discardAlert.discardButton"

        /// 單欄名稱表單捨棄確認彈窗的繼續編輯按鈕
        static let discardAlertKeepEditingButton = "lookupManagement.discardAlert.keepEditingButton"

        /// 主檔管理頁的載入失敗文字
        static let loadFailureMessage = "lookupManagement.loadFailureMessage"

        /// 主檔表單沒有存成功的原因文字，各種主檔表單共用
        static let formProblemMessage = "lookupManagement.form.problemMessage"

        /// 主檔表單載入最新內容的按鈕，各種主檔表單共用
        static let loadLatestButton = "lookupManagement.form.loadLatestButton"

        /// 付款方式名稱輸入欄位
        static let paymentMethodNameField = "lookupManagement.paymentMethodEditor.nameField"

        /// 付款方式編輯表單的捲動容器
        static let paymentMethodEditorRoot = "lookupManagement.paymentMethodEditor.root"

        /// 付款方式無卡旗標
        static let paymentMethodCardlessToggle =
            "lookupManagement.paymentMethodEditor.cardlessToggle"

        /// 付款方式銀行匯款旗標
        static let paymentMethodBankTransferToggle =
            "lookupManagement.paymentMethodEditor.bankTransferToggle"

        /// 付款方式編輯表單取消按鈕
        static let paymentMethodCancelButton = "lookupManagement.paymentMethodEditor.cancelButton"

        /// 付款方式編輯表單儲存按鈕
        static let paymentMethodSaveButton = "lookupManagement.paymentMethodEditor.saveButton"

        /// 取得刪除主檔項目按鈕的識別碼，以項目名稱識別
        ///
        /// - Parameter name: 主檔項目名稱
        /// - Returns: 對應刪除按鈕的 accessibility identifier
        static func deleteButton(_ name: String) -> String {
            BLAccessibilityID.row("lookupManagement.deleteButton", key: name)
        }

        /// 取得主檔項目列的識別碼，以項目名稱識別
        ///
        /// - Parameter name: 主檔項目名稱
        /// - Returns: 主檔項目列的 accessibility identifier
        static func row(_ name: String) -> String {
            BLAccessibilityID.row("lookupManagement.row", key: name)
        }

        /// 取得編輯按鈕的識別碼，以項目名稱識別
        ///
        /// - Parameter name: 主檔項目名稱
        /// - Returns: 編輯操作按鈕的 accessibility identifier
        static func editButton(_ name: String) -> String {
            BLAccessibilityID.row("lookupManagement.editButton", key: name)
        }

        /// 取得其他主檔項目重新命名按鈕的識別碼，以項目名稱識別
        ///
        /// - Parameter name: 主檔項目名稱
        /// - Returns: 重新命名操作按鈕的 accessibility identifier
        static func renameButton(_ name: String) -> String {
            BLAccessibilityID.row("lookupManagement.renameButton", key: name)
        }
    }

    /// 費用項目編輯表單
    enum FeeItemEdit {

        /// 表單根
        static let root = "feeItemEdit.root"

        /// 名稱欄位
        static let nameField = "feeItemEdit.nameField"

        /// 算法選單
        static let calculationPicker = "feeItemEdit.calculationPicker"

        /// 比例基準選單
        static let rateBasePicker = "feeItemEdit.rateBasePicker"

        /// 尾數處理選單
        static let roundingPicker = "feeItemEdit.roundingPicker"

        /// 預設值欄位
        static let valueField = "feeItemEdit.valueField"

        /// 新訂單自動帶入開關
        static let appliesToNewOrdersToggle = "feeItemEdit.appliesToNewOrdersToggle"

        /// 送出被擋下的原因文字
        static let rejectionMessage = "feeItemEdit.problemMessage"

        /// 取消按鈕
        static let cancelButton = "feeItemEdit.cancelButton"

        /// 儲存按鈕
        static let saveButton = "feeItemEdit.saveButton"
    }

    /// 訂單來源編輯表單
    enum OrderSourceEdit {

        /// 表單根
        static let root = "orderSourceEdit.root"

        /// 名稱欄位
        static let nameField = "orderSourceEdit.nameField"

        /// 新增訂單來源費用的按鈕
        static let addFeeButton = "orderSourceEdit.addFeeButton"

        /// 新增接受付款方式的按鈕
        static let addAcceptedPaymentMethodButton = "orderSourceEdit.addAcceptedPaymentMethodButton"

        /// 送出被擋下的原因文字
        static let rejectionMessage = "orderSourceEdit.problemMessage"

        /// 取消按鈕
        static let cancelButton = "orderSourceEdit.cancelButton"

        /// 儲存按鈕
        static let saveButton = "orderSourceEdit.saveButton"

        /// 取得自身費用第 N 列的費用項目選單識別碼
        ///
        /// - Parameter index: 自身費用的列序位，從 0 起算
        /// - Returns: 該列費用項目選單的 accessibility identifier
        static func feeItemPicker(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.feeItemPicker", index: index)
        }

        /// 取得自身費用第 N 列的數值欄識別碼
        ///
        /// - Parameter index: 自身費用的列序位，從 0 起算
        /// - Returns: 該列數值欄的 accessibility identifier
        static func feeValueField(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.feeValueField", index: index)
        }

        /// 取得自身費用第 N 列的刪除鈕識別碼
        ///
        /// - Parameter index: 自身費用的列序位，從 0 起算
        /// - Returns: 該列刪除鈕的 accessibility identifier
        static func feeDeleteButton(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.feeDeleteButton", index: index)
        }

        /// 取得第 N 個接受的付款方式區段的付款方式選單識別碼
        ///
        /// - Parameter index: 接受的付款方式序位，從 0 起算
        /// - Returns: 該區段付款方式選單的 accessibility identifier
        static func paymentMethodPicker(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.paymentMethodPicker", index: index)
        }

        /// 取得第 N 個接受的付款方式區段的新增費用按鈕識別碼
        ///
        /// - Parameter index: 接受的付款方式序位，從 0 起算
        /// - Returns: 該區段新增費用按鈕的 accessibility identifier
        static func addPaymentFeeButton(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.addPaymentFeeButton", index: index)
        }

        /// 取得付款方式費用第 N 列的費用項目選單識別碼
        ///
        /// - Parameter index: 依畫面順序把所有付款方式的費用列攤平後的序位，從 0 起算
        /// - Returns: 該列費用項目選單的 accessibility identifier
        static func paymentFeeItemPicker(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.paymentFeeItemPicker", index: index)
        }

        /// 取得付款方式費用第 N 列的數值欄識別碼
        ///
        /// - Parameter index: 依畫面順序把所有付款方式的費用列攤平後的序位，從 0 起算
        /// - Returns: 該列數值欄的 accessibility identifier
        static func paymentFeeValueField(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.paymentFeeValueField", index: index)
        }

        /// 取得付款方式費用第 N 列的刪除鈕識別碼
        ///
        /// - Parameter index: 依畫面順序把所有付款方式的費用列攤平後的序位，從 0 起算
        /// - Returns: 該列刪除鈕的 accessibility identifier
        static func paymentFeeDeleteButton(index: Int) -> String {
            BLAccessibilityID.indexed("orderSourceEdit.paymentFeeDeleteButton", index: index)
        }
    }
}
