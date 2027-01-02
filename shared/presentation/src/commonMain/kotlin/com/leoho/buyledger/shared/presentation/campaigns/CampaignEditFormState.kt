package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace

/**
 * 開團表單的狀態
 *
 * @property isNewCampaign 是新增開團還是編輯既有開團
 * @property phase 表單內容是否讀好
 * @property draft 正在輸入的內容
 * @property isNameTaken 儲存時發現名稱和其他開團重複；修改名稱後清除
 * @property problem 儲存或重新載入遇到的問題；沒有時為 `null`
 * @property isSaving 正在儲存或已經儲存，欄位不能修改，畫面不能關閉
 * @property isDiscardConfirmationPresented 是否正在詢問要不要捨棄修改
 * @property baseline 編輯前讀到的內容，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class CampaignEditFormState internal constructor(
    val isNewCampaign: Boolean,
    val phase: CampaignFormPhase,
    val draft: CampaignDraft,
    val isNameTaken: Boolean,
    val problem: CampaignFormProblem?,
    val isSaving: Boolean,
    val isDiscardConfirmationPresented: Boolean,
    internal val baseline: CampaignFormBaseline,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param isNewCampaign 是否新增開團
     * @param phase 表單內容是否讀好
     * @param draft 正在輸入的內容
     * @param isNameTaken 名稱是否重複
     * @param problem 儲存遇到的問題
     * @param isSaving 是否正在儲存
     * @param isDiscardConfirmationPresented 是否正在詢問捨棄
     */
    public constructor(
        isNewCampaign: Boolean,
        phase: CampaignFormPhase,
        draft: CampaignDraft,
        isNameTaken: Boolean,
        problem: CampaignFormProblem?,
        isSaving: Boolean,
        isDiscardConfirmationPresented: Boolean,
    ) : this(
        isNewCampaign,
        phase,
        draft,
        isNameTaken,
        problem,
        isSaving,
        isDiscardConfirmationPresented,
        CampaignFormBaseline(initialDraft = draft),
    )

    /** 儲存按鈕能不能按 */
    val canSave: Boolean
        get() = isEditable &&
            (problem == null || problem == CampaignFormProblem.SAVE_FAILED) &&
            draft.name.trimmedWhitespace().isNotEmpty()

    /** 能不能放棄目前的輸入，改載入最新內容 */
    val canLoadLatest: Boolean
        get() = isEditable &&
            (problem == CampaignFormProblem.CHANGED_ELSEWHERE || problem == CampaignFormProblem.RELOAD_FAILED)

    /** 是否有還沒儲存的修改；平台以它阻擋下滑關閉 */
    val isDirty: Boolean
        get() = draft.comparable() != baseline.initialDraft.comparable()

    /** 欄位能不能修改 */
    internal val isEditable: Boolean
        get() = phase == CampaignFormPhase.READY && !isSaving
}

/** 開團表單的讀取進度 */
public enum class CampaignFormPhase {

    /** 讀取要編輯的開團中 */
    LOADING,

    /** 可以輸入 */
    READY,

    /** 讀取失敗，可以重試 */
    LOAD_FAILED,
}

/** 開團表單儲存或重新載入時遇到的問題，文字由平台產生 */
public enum class CampaignFormProblem {

    /** 沒有寫入成功，輸入的內容保留 */
    SAVE_FAILED,

    /** 開團已經在別處改過，可以載入最新內容或關閉 */
    CHANGED_ELSEWHERE,

    /** 開團已經在別處刪除，只能關閉 */
    REMOVED_ELSEWHERE,

    /** 載入最新內容失敗，可以再試一次 */
    RELOAD_FAILED,
}

/**
 * 表單開啟時讀到的內容
 *
 * @property base 編輯前讀到的開團，儲存時用來判斷是否在別處改過；新增時為 `null`
 * @property initialDraft 表單開啟時的內容
 * @property hadReminder 表單開啟時這個開團是否有提醒
 */
internal data class CampaignFormBaseline(
    val base: Campaign? = null,
    val initialDraft: CampaignDraft,
    val hadReminder: Boolean = false,
)
