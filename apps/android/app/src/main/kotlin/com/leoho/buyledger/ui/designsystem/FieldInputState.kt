package com.leoho.buyledger.ui.designsystem

import android.view.View
import android.view.WindowInsets
import androidx.activity.compose.LocalActivity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import kotlinx.coroutines.flow.first

/** 焦點改變後，系統的輸入元件以舊的內容回報游標的期間，以畫面更新的次數計算 */
private const val SETTLING_FRAME_COUNT = 2

/**
 * 輸入欄位持有的文字、游標與組字，不等值讀回來就更新，注音組字才不會中斷
 *
 * 取得焦點時的游標與內容由子類別決定。點選欄位時，系統會在取得焦點之後才以舊的內容回報點選的位置；
 * 這段期間由 [isSettling] 表示，子類別要略過這種回報
 *
 * @param initialText 一開始顯示的文字，游標在最後
 */
@Stable
internal abstract class FieldInputState(initialText: String) {

    /** 欄位顯示的內容 */
    var fieldValue: TextFieldValue by mutableStateOf(initialText.withCursorAtEnd())
        protected set

    /** 是否有焦點；旋轉後還沒取回焦點時也是 `true` */
    var isFocused: Boolean by mutableStateOf(false)
        private set

    /** 焦點改變的次數 */
    var focusChangeCount: Int by mutableIntStateOf(0)
        private set

    /** 焦點剛改變，還可能收到以舊的內容回報的游標 */
    protected var isSettling: Boolean = false
        private set

    /** 旋轉前的鍵盤是否顯示；不必取回焦點時是 `null` */
    private var restoredKeyboardVisibility: Boolean? = null

    /**
     * 欄位的焦點通知
     *
     * @param isFocused 是否有焦點
     */
    fun focusChanged(isFocused: Boolean) {
        // 旋轉後的第一次通知是還沒有焦點
        if (isFocused == this.isFocused || restoredKeyboardVisibility != null) return
        this.isFocused = isFocused
        isSettling = true
        onFocusChanged(isFocused)
        focusChangeCount++
    }

    /** 之後回報的游標都是使用者移動的 */
    fun focusSettled() {
        isSettling = false
    }

    /**
     * 旋轉後保留輸入中的樣子，等待取回焦點
     *
     * @param isKeyboardVisible 旋轉前鍵盤是否顯示
     */
    protected fun awaitFocus(isKeyboardVisible: Boolean) {
        isFocused = true
        restoredKeyboardVisibility = isKeyboardVisible
    }

    /**
     * 旋轉後取回焦點
     *
     * @param requestFocus 要求焦點，回傳是否成功
     * @return 鍵盤是否要顯示；不是旋轉或沒有取回焦點時是 `null`
     */
    fun restoreFocus(requestFocus: () -> Boolean): Boolean? {
        val isKeyboardVisible = restoredKeyboardVisibility ?: return null
        val isRestored = requestFocus()
        restoredKeyboardVisibility = null
        if (!isRestored) focusChanged(false)
        return isKeyboardVisible.takeIf { isRestored }
    }

    /**
     * 使用者輸入或移動了游標
     *
     * @param newValue 新的內容
     * @return 要送出的值；不必送出時是 `null`
     */
    abstract fun edit(newValue: TextFieldValue): String?

    /**
     * 欄位的值更新
     *
     * @param value 目前的值
     */
    abstract fun receive(value: String)

    /**
     * 焦點真的改變時調整內容
     *
     * @param isFocused 是否有焦點
     */
    protected abstract fun onFocusChanged(isFocused: Boolean)

    /**
     * 保存旋轉後要還原的內容
     *
     * @param isKeyboardVisible 鍵盤是否顯示
     * @return 可以放進 `Bundle` 的內容
     */
    abstract fun save(isKeyboardVisible: Boolean): List<Any>
}

/**
 * 文字欄位的輸入狀態：取得焦點時游標移到最後
 *
 * @param initialText 欄位的值
 * @property isSecret 內容是否要保密；保密時不保存文字，旋轉後改用欄位的值
 */
@Stable
internal class TextInputState(initialText: String, private val isSecret: Boolean = false) :
    FieldInputState(initialText) {

    /** 送出與讀回的文字 */
    private val sentValues = SentValues(initialText)

    /**
     * 採用使用者輸入的文字與游標；取得焦點時以舊的內容回報的游標不採用
     *
     * @param newValue 新的內容
     * @return 改完後的整段文字；只移動游標時是 `null`
     */
    override fun edit(newValue: TextFieldValue): String? {
        val isSameText = newValue.text == fieldValue.text
        if (isSettling && isSameText && newValue.selection.collapsed) return null
        fieldValue = newValue
        if (isSameText) return null
        sentValues.send(newValue.text)
        return newValue.text
    }

    /**
     * 其他地方改變了值時取代文字，讀回自己送出的文字時不更新
     *
     * @param value 目前的值
     */
    override fun receive(value: String) {
        val replacesText = when (sentValues.receive(value)) {
            ReadBackResult.UNCHANGED, ReadBackResult.SENT -> false
            ReadBackResult.ADJUSTED, ReadBackResult.EXTERNAL -> value != fieldValue.text
        }
        if (replacesText) fieldValue = value.withCursorAtEnd()
    }

    /**
     * 取得焦點時把游標移到最後
     *
     * @param isFocused 是否有焦點
     */
    override fun onFocusChanged(isFocused: Boolean) {
        if (isFocused) fieldValue = fieldValue.copy(selection = TextRange(fieldValue.text.length))
    }

    /**
     * 保存選取範圍，不需要保密時也保存文字
     *
     * @param isKeyboardVisible 鍵盤是否顯示
     * @return 可以放進 `Bundle` 的內容
     */
    override fun save(isKeyboardVisible: Boolean): List<Any> {
        val focusedField = listOf<Any>(isKeyboardVisible, fieldValue.selection.start, fieldValue.selection.end)
        return if (isSecret) focusedField else focusedField + fieldValue.text
    }

    /** 還原旋轉前的內容 */
    companion object {

        /**
         * 還原成輸入中的樣子
         *
         * @param saved [save] 保存的內容
         * @param value 欄位目前的值，需要保密時用它還原文字
         * @param isSecret 內容是否要保密，和保存時相同
         * @return 等待取回焦點的狀態
         */
        fun restore(
            saved: List<Any>,
            value: String,
            isSecret: Boolean,
        ): TextInputState {
            val (isKeyboardVisible, start, end) = saved
            val text = if (isSecret) value else saved.last() as String
            return TextInputState(text, isSecret).apply {
                // 選取範圍超出文字的長度時，由 `TextFieldValue` 縮到範圍內
                fieldValue = TextFieldValue(text, TextRange(start as Int, end as Int))
                awaitFocus(isKeyboardVisible as Boolean)
            }
        }
    }
}

/**
 * 數字欄位的輸入狀態：規則由 [NumberFieldDraft] 決定
 *
 * @param initialValue 正規化的十進位字串
 * @param fractionDigits 顯示的小數位數
 */
@Stable
internal class NumberInputState(initialValue: String, fractionDigits: IntRange) : FieldInputState(initialText = "") {

    /** 輸入中的文字與要送出的值 */
    private val draft = NumberFieldDraft(initialValue, fractionDigits)

    /** 焦點改變之前顯示的文字，用來分辨以舊的內容回報的游標 */
    private var textBeforeFocusChange = ""

    init {
        fieldValue = draft.text.withCursorAtEnd()
    }

    /**
     * 採用使用者輸入的文字；焦點剛改變時以舊的內容回報的游標不採用
     *
     * @param newValue 新的內容
     * @return 要送出的十進位字串；還不是數字或沒有改變時是 `null`
     */
    override fun edit(newValue: TextFieldValue): String? {
        val isStale = newValue.text == textBeforeFocusChange && newValue.text != fieldValue.text
        if (isSettling && isStale) return null
        fieldValue = newValue
        return draft.edit(newValue.text)
    }

    /**
     * 欄位的值更新，由 [NumberFieldDraft] 決定要不要取代輸入中的文字
     *
     * @param value 目前的值
     */
    override fun receive(value: String) {
        draft.valueChanged(value)
        showDraft()
    }

    /**
     * 小數位數改變
     *
     * @param fractionDigits 新的小數位數
     */
    fun fractionDigitsChanged(fractionDigits: IntRange) {
        draft.fractionDigitsChanged(fractionDigits)
        showDraft()
    }

    /**
     * 取得焦點時顯示空白或輸入中的文字，失去焦點時依格式顯示
     *
     * @param isFocused 是否有焦點
     */
    override fun onFocusChanged(isFocused: Boolean) {
        textBeforeFocusChange = fieldValue.text
        if (isFocused) draft.focus() else draft.blur()
        showDraft()
    }

    /**
     * 保存輸入中的文字與還原時要比對的值
     *
     * @param isKeyboardVisible 鍵盤是否顯示
     * @return 可以放進 `Bundle` 的內容
     */
    override fun save(isKeyboardVisible: Boolean): List<Any> {
        val snapshot = draft.snapshot()
        return listOf(
            isKeyboardVisible,
            snapshot.value,
            snapshot.focusedValue,
            snapshot.hasSentValue,
            snapshot.text,
        )
    }

    /** 顯示 [draft] 的文字；文字相同時不移動游標 */
    private fun showDraft() {
        if (draft.text != fieldValue.text) fieldValue = draft.text.withCursorAtEnd()
    }

    /** 還原旋轉前的內容 */
    companion object {

        /**
         * 還原成輸入中的樣子
         *
         * @param saved [save] 保存的內容
         * @param fractionDigits 顯示的小數位數
         * @return 等待取回焦點的狀態
         */
        fun restore(saved: List<Any>, fractionDigits: IntRange): NumberInputState {
            val (isKeyboardVisible, value, focusedValue, hasSentValue, text) = saved
            return NumberInputState(value as String, fractionDigits).apply {
                draft.restore(
                    NumberFieldDraft.Snapshot(value, focusedValue as String, hasSentValue as Boolean, text as String),
                )
                showDraft()
                awaitFocus(isKeyboardVisible as Boolean)
            }
        }
    }
}

/**
 * 記住文字欄位的輸入狀態
 *
 * @param value 欄位的值，只用來建立狀態；需要保密時旋轉後的文字也來自它，所以它要在旋轉後仍保留
 * @param isSecret 內容是否要保密；保密時文字不寫進保存的畫面狀態
 * @return 旋轉後會保留文字、游標與焦點的狀態
 */
@Composable
internal fun rememberTextInputState(value: String, isSecret: Boolean): TextInputState =
    rememberInputState(restore = { TextInputState.restore(it, value, isSecret) }) { TextInputState(value, isSecret) }

/**
 * 記住數字欄位的輸入狀態
 *
 * @param value 欄位的值，只用來建立狀態
 * @param fractionDigits 顯示的小數位數
 * @return 旋轉後會保留輸入中的文字與焦點的狀態
 */
@Composable
internal fun rememberNumberInputState(value: String, fractionDigits: IntRange): NumberInputState =
    rememberInputState(restore = { NumberInputState.restore(it, fractionDigits) }) {
        NumberInputState(value, fractionDigits)
    }

/**
 * 記住輸入狀態；只有旋轉等重建 Activity 的情況才保存，離開畫面再回來時不取回焦點
 *
 * @param S 輸入狀態的型別
 * @param restore 由保存的內容還原
 * @param init 第一次建立狀態
 * @return 輸入狀態
 */
@Composable
private fun <S : FieldInputState> rememberInputState(restore: (List<Any>) -> S, init: () -> S): S {
    val activity = LocalActivity.current
    val view = LocalView.current
    val saver = Saver<S, List<Any>>(
        save = { state ->
            if (state.isFocused && activity?.isChangingConfigurations == true) {
                state.save(view.isKeyboardVisible)
            } else {
                null
            }
        },
        restore = restore,
    )
    return rememberSaveable(saver = saver, init = init)
}

/**
 * 把焦點的改變交給輸入狀態，並在旋轉後取回焦點與鍵盤
 *
 * @param state 欄位的輸入狀態
 * @param focusRequester 要求焦點的物件
 * @return 套用在輸入元件的 modifier
 */
@Composable
internal fun Modifier.inputFocus(state: FieldInputState, focusRequester: FocusRequester): Modifier {
    val activity = LocalActivity.current
    val keyboard = LocalSoftwareKeyboardController.current
    val windowInfo = LocalWindowInfo.current
    LaunchedEffect(state) {
        val isKeyboardVisible = state.restoreFocus { focusRequester.requestFocus() }
        when (isKeyboardVisible) {
            null -> Unit

            false -> keyboard?.hide()

            true -> {
                // 視窗取得焦點之前，系統不會顯示鍵盤
                snapshotFlow { windowInfo.isWindowFocused }.first { it }
                if (state.isFocused) keyboard?.show()
            }
        }
    }
    LaunchedEffect(state, state.focusChangeCount) {
        if (state.focusChangeCount == 0) return@LaunchedEffect
        repeat(SETTLING_FRAME_COUNT) { withFrameNanos {} }
        state.focusSettled()
    }
    return focusRequester(focusRequester).onFocusChanged {
        // 重建 Activity 時拆除畫面也會失去焦點，之後還會再保存一次；略過才不會蓋掉輸入中的樣子
        if (activity?.isChangingConfigurations != true) state.focusChanged(it.isFocused)
    }
}

/** 鍵盤是否顯示在畫面上 */
private val View.isKeyboardVisible: Boolean
    get() = rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true

/**
 * 游標在最後的內容
 *
 * @receiver 完整的文字
 * @return 沒有選取也沒有組字的內容
 */
private fun String.withCursorAtEnd(): TextFieldValue = TextFieldValue(this, TextRange(length))
