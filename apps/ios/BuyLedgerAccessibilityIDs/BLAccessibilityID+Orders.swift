//
//  BLAccessibilityID+Orders.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/3.
//

// MARK: - Nested Types

extension BLAccessibilityID {

    /// 訂單清單、篩選與詳情
    enum Orders {

        /// 訂單清單的根 accessibility identifier
        static let listRoot = "orders.list.root"

        /// 訂單清單無資料狀態容器
        static let listEmptyState = "orders.list.emptyState"

        /// 訂單清單載入失敗訊息
        static let listLoadFailure = "orders.list.loadFailure"

        /// 訂單清單載入中指示器
        static let listLoading = "orders.list.loading"

        /// 訂單清單載入失敗重試按鈕
        static let listLoadFailureRetryButton = "orders.list.loadFailure.retryButton"

        /// 新增訂單按鈕
        static let addButton = "orders.list.addButton"

        /// 清單工具列的更多操作選單按鈕
        static let moreButton = "orders.list.batchMenuButton"

        /// 「⋯」選單內的選取訂單項目
        static let selectionModeButton = "orders.list.selectionModeButton"

        /// 多選模式的全選與清除切換鈕
        static let selectAllButton = "orders.list.selectAllButton"

        /// 多選模式的批次狀態選單
        static let batchStatusMenuButton = "orders.list.batchStatusMenuButton"

        /// 多選模式的完成按鈕
        static let selectionDoneButton = "orders.list.selectionDoneButton"

        /// 一般模式工具列左側的訂單筆數文字
        static let orderCountLabel = "orders.list.orderCount"

        /// 寬版清單欄多選模式的已選筆數文字
        static let selectionSummary = "orders.list.selectionSummary"

        /// 訂單篩選按鈕
        static let filterButton = "orders.list.filterButton"

        /// 寬版付款方式篩選選單的觸發鈕
        static let paymentMethodMenuButton = "orders.list.paymentMethodMenu"

        /// 寬版付款方式篩選選單的全部選項
        static let paymentMethodMenuAllOption = "orders.list.paymentMethodMenu.all"

        /// 寬版類別選擇器的觸發鈕
        static let categoryFilterButton = "orders.list.categoryFilterButton"

        /// 寬版清單立即清除篩選的按鈕
        static let clearFiltersButton = "orders.list.clearFiltersButton"

        /// 寬版類別選擇器 sheet
        static let categoryPickerSheet = "orders.categoryPicker"

        /// 類別選擇器的完成按鈕
        static let categoryPickerDoneButton = "orders.categoryPicker.doneButton"

        /// 類別選擇器的取消按鈕
        static let categoryPickerCancelButton = "orders.categoryPicker.cancelButton"

        /// 類別選擇器的搜尋欄
        static let categoryPickerSearchField = "orders.categoryPicker.searchField"

        /// 類別選擇器的清除搜尋按鈕
        static let categoryPickerSearchClearButton = "orders.categoryPicker.clearSearchButton"

        /// 類別選擇器的全部類別選項
        static let categoryPickerAllOption = "orders.categoryPicker.all"

        /// AI 摘要按鈕
        static let aiSummaryButton = "orders.list.aiSummaryButton"

        /// 訂單篩選 sheet
        static let filterSheet = "orders.filterSheet"

        /// 套用篩選按鈕
        static let filterApplyButton = "orders.filterSheet.applyButton"

        /// 取消篩選按鈕
        static let filterCancelButton = "orders.filterSheet.cancelButton"

        /// 篩選 sheet 的清除篩選按鈕
        static let filterClearButton = "orders.filterSheet.clearButton"

        /// 篩選 sheet 的日期選單觸發鈕
        static let filterDateMenuButton = "orders.filterSheet.dateMenu"

        /// 篩選 sheet 的付款方式選單觸發鈕
        static let filterPaymentMethodMenuButton = "orders.filterSheet.paymentMethodMenu"

        /// 篩選 sheet 的付款方式全部選項
        static let filterPaymentMethodAllOption = "orders.filterSheet.paymentMethodMenu.all"

        /// 篩選 sheet 的類別搜尋欄
        static let filterSearchField = "orders.filterSheet.searchField"

        /// 篩選 sheet 的清除搜尋按鈕
        static let filterSearchClearButton = "orders.filterSheet.clearSearchButton"

        /// 篩選 sheet 的全部類別選項
        static let filterCategoryAllOption = "orders.filterSheet.categoryAll"

        /// 訂單詳情頁的根 accessibility identifier
        static let detailRoot = "orders.detail.root"

        /// 訂單詳情載入失敗狀態
        static let detailLoadFailure = "orders.detail.loadFailure"

        /// 訂單詳情載入失敗狀態的重試按鈕
        static let detailLoadFailureRetryButton = "orders.detail.loadFailure.retryButton"

        /// 訂單詳情更多操作按鈕
        static let detailMoreButton = "orders.detail.moreButton"

        /// 訂單詳情狀態選單按鈕
        static let detailStatusMenuButton = "orders.detail.statusMenuButton"

        /// 訂單詳情編輯按鈕
        static let detailEditButton = "orders.detail.editButton"

        /// 訂單詳情合併按鈕
        static let detailMergeButton = "orders.detail.mergeButton"

        /// 訂單詳情刪除按鈕
        static let detailDeleteButton = "orders.detail.deleteButton"

        /// 寬版詳情欄沒有選取訂單時的空狀態
        static let detailEmptyState = "orders.detail.emptyState"

        /// 詳情財務摘要卡的種類
        enum SummaryTile: String {

            /// 營收摘要
            case revenue

            /// 成本摘要
            case cost

            /// 獲利摘要
            case profit
        }

        /// 取得狀態瀏覽膠囊的識別碼，以 ``OrderStatusFilter`` 的 `id` 識別 (`all` 或狀態 `rawValue`)
        ///
        /// - Parameter filterID: 訂單狀態篩選識別值
        /// - Returns: 對應狀態膠囊的 accessibility identifier
        static func statusChip(_ filterID: String) -> String {
            option("orders.list.statusChip", key: filterID)
        }

        /// 取得日期瀏覽膠囊的識別碼，以 ``OrderDatePeriod`` 的 `id` 識別
        ///
        /// - Parameter periodID: 日期期間識別值
        /// - Returns: 對應日期膠囊的 accessibility identifier
        static func dateChip(_ periodID: String) -> String {
            option("orders.list.dateChip", key: periodID)
        }

        /// 取得窄版清單日期區段標題的識別碼，以區段由新到舊的序位 (0 起算) 識別
        ///
        /// - Parameter index: 日期區段序位
        /// - Returns: 對應日期區段標題的 accessibility identifier
        static func dateHeader(index: Int) -> String {
            indexed("orders.list.dateHeader", index: index)
        }

        /// 取得訂單列的識別碼，以訂單編號識別
        ///
        /// - Parameter orderID: 訂單編號
        /// - Returns: 對應訂單列的 accessibility identifier
        static func row(orderID: String) -> String {
            BLAccessibilityID.row("orders.list.row", key: orderID)
        }

        /// 取得篩選 sheet 日期選單選項的識別碼，以 ``OrderDatePeriod`` 的 `id` 識別
        ///
        /// - Parameter periodID: 日期期間識別值
        /// - Returns: 對應日期選單選項的 accessibility identifier
        static func filterDatePeriod(_ periodID: String) -> String {
            option("orders.filterSheet.datePeriod", key: periodID)
        }

        /// 取得寬版付款方式篩選選單選項的識別碼，以付款方式名稱識別
        ///
        /// - Parameter name: 付款方式名稱
        /// - Returns: 對應付款方式選項的 accessibility identifier
        static func paymentMethodMenuOption(_ name: String) -> String {
            option("orders.list.paymentMethodMenu.option", key: name)
        }

        /// 取得篩選 sheet 付款方式選項的識別碼，以付款方式名稱識別
        ///
        /// - Parameter name: 付款方式名稱
        /// - Returns: 對應付款方式選項的 accessibility identifier
        static func filterPaymentMethodOption(_ name: String) -> String {
            option("orders.filterSheet.paymentMethodMenu.option", key: name)
        }

        /// 取得類別分組組標題的識別碼，以組別種類的識別值識別
        ///
        /// - Parameter kindID: 組別種類的識別值
        /// - Returns: 對應組標題的 accessibility identifier
        static func categoryGroupHeader(_ kindID: String) -> String {
            option("orders.filter.categoryGroup", key: kindID)
        }

        /// 取得類別格的識別碼，以類別名稱識別
        ///
        /// - Parameter name: 類別名稱
        /// - Returns: 對應類別格的 accessibility identifier
        static func categoryCell(_ name: String) -> String {
            option("orders.filter.category", key: name)
        }

        /// 取得詳情獲利摘要卡的識別碼，主要數值放在各卡的 accessibility value
        ///
        /// - Parameter kind: 財務摘要卡種類
        /// - Returns: 對應摘要卡的 accessibility identifier
        static func detailSummaryTile(_ kind: SummaryTile) -> String {
            option("orders.detail.summaryTile", key: kind.rawValue)
        }
    }

    /// 訂單編輯表單
    enum OrderEdit {

        /// 訂單編輯表單的根 accessibility identifier
        static let root = "orderEdit.root"

        /// 客戶欄位
        static let customerField = "orderEdit.customerField"

        /// 訂單來源選擇列
        static let sourceRow = "orderEdit.sourceRow"

        /// 商品類別選擇列
        static let categoryRow = "orderEdit.categoryRow"

        /// 訂購日期選擇器
        static let orderDatePicker = "orderEdit.orderDatePicker"

        /// 基本資料區段頁尾的訂購時間戳
        static let orderDateTimestamp = "orderEdit.orderDateTimestamp"

        /// 幣別選擇列
        static let currencyRow = "orderEdit.currencyRow"

        /// 付款方式選擇列
        static let paymentRow = "orderEdit.paymentRow"

        /// 對帳狀態選擇列
        static let reconciliationRow = "orderEdit.reconciliationRow"

        /// 開團選擇列
        static let campaignRow = "orderEdit.campaignRow"

        /// 收款金額欄位
        static let chargedAmountField = "orderEdit.chargedAmountField"

        /// 品項名稱欄位
        static let itemNameField = "orderEdit.itemNameField"

        /// 品項單價欄位
        static let itemUnitPriceField = "orderEdit.itemUnitPriceField"

        /// 訂單備註欄位
        static let notesField = "orderEdit.notesField"

        /// 無卡折抵欄位
        static let cardlessDeductionField = "orderEdit.cardlessDeductionField"

        /// 無卡折抵超過實付金額時的紅字提示
        static let cardlessDeductionExceededMessage = "orderEdit.cardlessDeductionExceededMessage"

        /// 無卡付款時收款區段底部的計算方式說明，與紅字檢核訊息分開定位
        static let cardlessPaymentNote = "orderEdit.cardlessPaymentNote"

        /// 無卡補款金額 (TWD) 的輸入欄位
        static let cardlessSupplementField = "orderEdit.cardlessSupplementField"

        /// 儲存訂單按鈕
        static let saveButton = "orderEdit.saveButton"

        /// 取消編輯按鈕
        static let cancelButton = "orderEdit.cancelButton"

        /// 訂單讀取失敗的說明
        static let loadFailure = "orderEdit.loadFailure"

        /// 訂單讀取失敗的重試按鈕
        static let loadFailureRetryButton = "orderEdit.loadFailure.retryButton"

        /// 選項讀取失敗的重試按鈕
        static let referenceRetryButton = "orderEdit.referenceRetryButton"

        /// 只能關閉表單的說明
        static let closedOnlyMessage = "orderEdit.closedOnlyMessage"

        /// 別處已經改過訂單的衝突畫面
        static let conflict = "orderEdit.conflict"

        /// 以最新內容繼續的按鈕
        static let conflictContinueButton = "orderEdit.conflict.continueButton"

        /// 捨棄修改的按鈕
        static let conflictDiscardButton = "orderEdit.conflict.discardButton"

        /// 其他成本區的新增費用按鈕
        static let addOtherCostButton = "orderEdit.addOtherCostButton"

        /// 新增選項頁的根，付款方式沿用付款方式表單的識別碼
        static let addOptionRoot = "orderEdit.addOption.root"

        /// 新增選項頁的名稱欄
        static let addOptionNameField = "orderEdit.addOption.nameField"

        /// 新增選項頁的新增鈕
        static let addOptionConfirmButton = "orderEdit.addOption.confirmButton"

        /// 取得照片縮圖的識別碼，以序位 (0 起算) 識別
        ///
        /// - Parameter index: 照片序位
        /// - Returns: 對應照片縮圖的 accessibility identifier
        static func photoThumbnail(index: Int) -> String {
            indexed("orderEdit.photoThumbnail", index: index)
        }

        /// 取得照片刪除鈕的識別碼，以序位 (0 起算) 識別
        ///
        /// - Parameter index: 照片序位
        /// - Returns: 對應照片刪除鈕的 accessibility identifier
        static func photoDeleteButton(index: Int) -> String {
            indexed("orderEdit.photoDeleteButton", index: index)
        }

        /// 取得費用列的識別碼，以費用名稱識別
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 對應費用列的 accessibility identifier
        static func feeRow(_ name: String) -> String {
            row("orderEdit.feeRow", key: name)
        }

        /// 取得費用數值欄的識別碼，以費用名稱識別
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 對應費用數值欄的 accessibility identifier
        static func feeValueField(_ name: String) -> String {
            row("orderEdit.feeValueField", key: name)
        }

        /// 取得費用刪除按鈕的識別碼，以費用名稱識別
        ///
        /// - Parameter name: 費用名稱
        /// - Returns: 對應費用刪除按鈕的 accessibility identifier
        static func feeDeleteButton(_ name: String) -> String {
            row("orderEdit.feeDeleteButton", key: name)
        }
    }

    /// 訂單合併流程
    enum OrderMerge {

        /// 合併候選訂單清單的根 accessibility identifier
        static let candidateListRoot = "orderMerge.candidateList.root"

        /// 合併候選訂單清單無資料狀態容器
        static let candidateListEmptyState = "orderMerge.candidateList.emptyState"

        /// 合併候選訂單載入失敗狀態
        static let loadFailure = "orderMerge.loadFailure"

        /// 合併候選訂單載入失敗狀態的重試按鈕
        static let loadFailureRetryButton = "orderMerge.loadFailure.retryButton"

        /// 取消合併按鈕
        static let cancelButton = "orderMerge.cancelButton"

        /// 照片挑選步驟的繼續按鈕
        static let photoContinueButton = "orderMerge.photoStep.continueButton"

        /// 取得候選訂單列的識別碼，以訂單編號識別
        ///
        /// - Parameter orderID: 訂單編號
        /// - Returns: 對應候選訂單列的 accessibility identifier
        static func candidateRow(orderID: String) -> String {
            BLAccessibilityID.row("orderMerge.candidateList.row", key: orderID)
        }

        /// 取得照片挑選步驟單格縮圖的識別碼，以序位 (0 起算) 識別
        ///
        /// - Parameter index: 照片格序位
        /// - Returns: 對應照片格的 accessibility identifier
        static func photoCell(index: Int) -> String {
            indexed("orderMerge.photoStep.cell", index: index)
        }
    }

    /// 照片檢視器 (`BLPhotoViewer`)
    enum PhotoViewer {

        /// 照片檢視器的根 accessibility identifier
        static let root = "photoViewer.root"

        /// 取得檢視器中照片的識別碼，以序位 (0 起算) 識別
        ///
        /// - Parameter index: 照片序位
        /// - Returns: 對應照片的 accessibility identifier
        static func image(index: Int) -> String {
            indexed("photoViewer.image", index: index)
        }
    }

    /// AI 商品明細總結 sheet
    enum AISummary {

        /// AI 摘要 sheet 的根 accessibility identifier
        static let root = "aiSummary.root"

        /// 摘要文字與它下方說明的容器，有摘要文字時才存在
        static let summary = "aiSummary.summary"

        /// 關閉 AI 摘要按鈕
        static let closeButton = "aiSummary.closeButton"

        /// AI 摘要重新載入按鈕
        static let retryButton = "aiSummary.retryButton"

        /// 資料傳輸揭露區塊
        static let dataTransferDisclosure = "aiSummary.dataTransferDisclosure"
    }
}
