package com.leoho.buyledger.ui.lookups

import androidx.annotation.StringRes
import com.leoho.buyledger.R

/**
 * 一種可以管理的主檔在清單與表單使用的字串
 *
 * @property titleId 管理畫面的標題
 * @property addLabelId 新增按鈕朗讀的名稱
 * @property editLabelId 一列的修改動作
 * @property emptyTitleId 沒有項目時的標題
 * @property emptyMessageId 沒有項目時的說明
 * @property addFormTitleId 新增表單的標題
 * @property addFormMessageId 新增表單的說明
 * @property editFormTitleId 修改表單的標題
 * @property nameFieldId 名稱欄位的標題
 */
internal data class LookupListKind(
    @param:StringRes val titleId: Int,
    @param:StringRes val addLabelId: Int,
    @param:StringRes val editLabelId: Int,
    @param:StringRes val emptyTitleId: Int,
    @param:StringRes val emptyMessageId: Int,
    @param:StringRes val addFormTitleId: Int,
    @param:StringRes val addFormMessageId: Int,
    @param:StringRes val editFormTitleId: Int,
    @param:StringRes val nameFieldId: Int,
) {

    /** 各種主檔的字串 */
    companion object {

        /** 訂單來源 */
        val ORDER_SOURCE = LookupListKind(
            titleId = R.string.orders_lookup_label_order_sources,
            addLabelId = R.string.orders_edit_label_add_source,
            editLabelId = R.string.common_action_button_edit,
            emptyTitleId = R.string.orders_edit_label_no_sources,
            emptyMessageId = R.string.orders_lookup_message_use_add_source,
            addFormTitleId = R.string.orders_edit_label_add_order_source,
            addFormMessageId = R.string.orders_lookup_message_enter_new_order_source,
            editFormTitleId = R.string.orders_lookup_label_edit_order_source,
            nameFieldId = R.string.orders_edit_label_source_name,
        )

        /** 商品類別 */
        val CATEGORY = LookupListKind(
            titleId = R.string.orders_lookup_label_item_categories,
            addLabelId = R.string.orders_edit_label_add_category,
            editLabelId = R.string.orders_lookup_label_rename,
            emptyTitleId = R.string.orders_edit_label_no_categories,
            emptyMessageId = R.string.orders_lookup_message_use_add_category,
            addFormTitleId = R.string.orders_edit_label_add_item_category,
            addFormMessageId = R.string.orders_lookup_message_enter_new_item_category,
            editFormTitleId = R.string.orders_lookup_label_rename_product_category,
            nameFieldId = R.string.orders_edit_label_category_name,
        )

        /** 付款方式 */
        val PAYMENT_METHOD = LookupListKind(
            titleId = R.string.orders_detail_label_payment_methods,
            addLabelId = R.string.orders_edit_label_add_payment_method,
            editLabelId = R.string.common_action_button_edit,
            emptyTitleId = R.string.orders_edit_label_no_payment_methods,
            emptyMessageId = R.string.orders_lookup_message_use_add_payment,
            addFormTitleId = R.string.orders_edit_label_add_payment_method,
            addFormMessageId = R.string.orders_lookup_message_enter_new_payment_method,
            editFormTitleId = R.string.orders_lookup_label_edit_payment_method,
            nameFieldId = R.string.orders_detail_label_payment_method_name,
        )

        /** 對帳狀態 */
        val RECONCILIATION_STATUS = LookupListKind(
            titleId = R.string.orders_lookup_label_reconciliation_statuses,
            addLabelId = R.string.orders_edit_label_add_status,
            editLabelId = R.string.orders_lookup_label_rename,
            emptyTitleId = R.string.orders_edit_label_no_reconciliation_statuses,
            emptyMessageId = R.string.orders_lookup_message_use_add_reconciliation,
            addFormTitleId = R.string.orders_edit_label_add_status,
            addFormMessageId = R.string.orders_lookup_message_enter_new_reconciliation,
            editFormTitleId = R.string.orders_lookup_label_rename_status,
            nameFieldId = R.string.orders_edit_label_reconciliation_status_name,
        )

        /** 費用項目 */
        val FEE_ITEM = LookupListKind(
            titleId = R.string.orders_lookup_label_fee_items,
            addLabelId = R.string.orders_edit_label_add_fee_item,
            editLabelId = R.string.common_action_button_edit,
            emptyTitleId = R.string.orders_edit_label_no_fee_items,
            emptyMessageId = R.string.orders_lookup_message_use_add_fee_item,
            addFormTitleId = R.string.orders_edit_label_add_fee_item,
            addFormMessageId = R.string.orders_lookup_message_enter_new_fee_item,
            editFormTitleId = R.string.orders_lookup_label_edit_fee_item,
            nameFieldId = R.string.orders_edit_label_fee_item_name,
        )
    }
}
