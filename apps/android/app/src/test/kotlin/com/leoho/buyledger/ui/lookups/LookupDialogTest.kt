package com.leoho.buyledger.ui.lookups

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試主檔清單同時有幾件事要顯示時，先顯示哪一個確認框或通知 */
class LookupDialogTest {

    /** 驗證刪除確認先於通知，處理完刪除確認才顯示通知 */
    @Test
    fun lookupDialog_刪除確認與通知都要顯示_依固定的順序() {
        // When
        val dialogs = listOf(
            lookupDialog(isFormShown = false, deletionCandidate = "美妝", noticeMessage = MESSAGE),
            lookupDialog(isFormShown = false, deletionCandidate = null, noticeMessage = MESSAGE),
            lookupDialog(isFormShown = false, deletionCandidate = null, noticeMessage = null),
        )

        // Then
        assertEquals(listOf(LookupDialog.Deletion("美妝"), LookupDialog.Notice(MESSAGE), null), dialogs)
    }

    /** 驗證表單還沒關閉時不在它上面疊通知，等它關閉才顯示 */
    @Test
    fun lookupDialog_表單還沒關閉_通知等它關閉() {
        // When
        val dialog = lookupDialog(isFormShown = true, deletionCandidate = null, noticeMessage = MESSAGE)

        // Then
        assertNull(dialog)
    }

    /** 測試共用的通知 */
    private companion object {

        /** 沒有完成的操作 */
        const val MESSAGE = "無法刪除項目，請稍後再試。"
    }
}
