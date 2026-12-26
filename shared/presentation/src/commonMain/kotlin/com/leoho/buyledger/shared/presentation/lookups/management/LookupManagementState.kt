package com.leoho.buyledger.shared.presentation.lookups.management

import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.presentation.lookups.LookupAddForm
import com.leoho.buyledger.shared.presentation.lookups.LookupFormProblem

/**
 * 類別與對帳狀態管理畫面的狀態
 *
 * [form] 與 [deletionCandidate] 不會同時有值。[notice] 在 [form] 開著時保留在這裡，由平台在 sheet 關閉後才顯示
 *
 * @property content 清單要顯示的內容
 * @property form 開啟中的表單；沒有時是 `null`
 * @property deletionCandidate 正在確認刪除的項目名稱；沒有時是 `null`
 * @property notice 還沒關閉的失敗通知；沒有時是 `null`
 */
public data class LookupManagementState(
    val content: LookupManagementContent,
    val form: LookupManagementForm?,
    val deletionCandidate: String?,
    val notice: LookupManagementNotice?,
)

/** 清單顯示的內容 */
public sealed interface LookupManagementContent {

    /** 第一次讀取還沒有結果 */
    public data object Loading : LookupManagementContent

    /** 還沒有讀到任何內容就失敗了；重試途中也是，讀取成功後才離開 */
    public data object Failed : LookupManagementContent

    /**
     * 讀到的項目
     *
     * @property names 依主檔順序排列的名稱；沒有項目時是空清單
     * @property isRefreshFailed 最近一次讀取是否失敗；失敗時 [names] 是之前讀到的內容
     */
    public data class Loaded(val names: List<String>, val isRefreshFailed: Boolean) : LookupManagementContent
}

/** 畫面上開啟的表單 */
public sealed interface LookupManagementForm {

    /**
     * 新增項目
     *
     * @property form 新增表單
     */
    public data class Add(val form: LookupAddForm) : LookupManagementForm

    /**
     * 改名
     *
     * @property form 改名表單
     */
    public data class Rename(val form: LookupRenameForm) : LookupManagementForm
}

/**
 * 改名表單
 *
 * @property originalName 改名前的名稱
 * @property name 輸入中的名稱，保留使用者輸入的空白
 * @property isSaving 是否正在存檔；存檔途中不能修改、關閉或再次送出
 * @property isDiscardConfirmationPresented 是否正在確認捨棄輸入
 * @property problem 上次存檔失敗的原因；沒有失敗或重新送出後是 `null`
 */
public data class LookupRenameForm(
    val originalName: String,
    val name: String,
    val isSaving: Boolean,
    val isDiscardConfirmationPresented: Boolean,
    val problem: LookupFormProblem?,
) {

    /** 是否可以送出：去掉頭尾空白後不是空的、和原名稱不同，而且原本的項目沒有在別處消失 */
    public val canSubmit: Boolean
        get() = !isSaving && problem != LookupFormProblem.REMOVED_ELSEWHERE && rename.normalizedNewName != null

    /** 是否有還沒儲存的輸入；只差頭尾空白不算 */
    public val hasUnsavedChanges: Boolean
        get() = nameKey(name.trimmedWhitespace()) != nameKey(originalName)

    /** 要寫入的改名，新名稱已去掉頭尾空白 */
    internal val rename: LookupItemRename
        get() = LookupItemRename(oldName = originalName, newName = name.trimmedWhitespace())
}

/** 沒有表單可以顯示原因的失敗 */
public enum class LookupManagementNotice {

    /** 刪除失敗，項目還在 */
    DELETE_FAILED,
}
