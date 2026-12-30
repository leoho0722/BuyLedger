package com.leoho.buyledger.ui.navigation

import androidx.activity.OnBackPressedDispatcher
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.compose.foundation.text.input.rememberTextFieldState
import androidx.compose.material3.OutlinedTextField
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.test.junit4.ComposeTestRule
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.testing.ScreenDriver
import com.leoho.buyledger.testing.TestContentHost
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKTextField

/** 測試畫面的 Store */
typealias TestScreenStore = Store<TestScreenState, TestScreenIntent, TestScreenOutput>

/**
 * 測試專用的一個畫面
 *
 * @property name 畫面的名稱，也是按鈕的文字
 * @property presentation 顯示的方式
 * @property body 畫面的內容
 * @property dismissal 怎麼回應使用者的關閉要求
 */
data class TestScreenKey(
    val name: String,
    override val presentation: ScreenPresentation = ScreenPresentation.Screen,
    val body: TestScreenBody = TestScreenBody.BUTTON,
    val dismissal: TestDismissal = TestDismissal.DEFAULT,
) : ScreenKey

/** 測試畫面的內容 */
enum class TestScreenBody {

    /** 一個按鈕，點擊時送出 [TestScreenIntent.Tapped] */
    BUTTON,

    /** 文字輸入中沒有採用的寫法：送出意圖之後，立刻從 Store 讀回文字 */
    TEXT_FIELD_READING_BACK,

    /** 文字輸入中沒有採用的另一種寫法：文字由輸入欄位自己持有，改變之後再送給 Store */
    TEXT_FIELD_OWNING_TEXT,
}

/** 測試畫面怎麼回應使用者的關閉要求；使用 [OnDismissRequest] 時記錄在 [TestNavigationHost.dismissRequests] */
enum class TestDismissal {

    /** 不使用 [OnDismissRequest] */
    DEFAULT,

    /** 只記錄，不關閉；代表表單要先詢問是否捨棄。sheet 會先收起，不能使用 */
    CONFIRMING,

    /** 記錄之後關閉自己 */
    CLOSING,
}

/**
 * 建立過的一個測試畫面
 *
 * @property key 建立它的 key
 * @param index 是第幾個建立的
 * @param runtime Store 的執行環境
 */
class TestScreen(
    val key: TestScreenKey,
    index: Int,
    runtime: StoreRuntime,
) {

    /** Store 關閉的次數 */
    var closedCount = 0
        private set

    /** 這個畫面的 Store，離開後仍可以檢查 */
    val store: TestScreenStore = Store(TestScreenReducer(index) { closedCount += 1 }, runtime)
}

/**
 * 處理過的輸出
 *
 * @property value 輸出的內容
 * @property isStoreClosed 處理的當下，送出它的 Store 是否已經關閉
 */
data class HandledOutput(val value: String, val isStoreClosed: Boolean)

/**
 * 以正式的導覽元件顯示測試畫面；返回堆疊由這個物件持有，旋轉後沿用，和正式的 Coordinator 相同
 *
 * 屬性與函式都在主執行緒使用，[launch]、[push] 與 [close] 除外
 *
 * @property runtime Store 的執行環境
 * @param roots 每個分頁的識別碼與第一個畫面
 * @property onOutput 另外處理每一個輸出，傳入內容；不可以使用畫面裡的物件
 */
class TestNavigationHost(
    private val runtime: StoreRuntime,
    roots: Map<String, TestScreenKey>,
    private val onOutput: (String) -> Unit = {},
) : AutoCloseable {

    /** 分頁與返回堆疊 */
    val navigation = TabNavigation(roots, restored = null)

    /** 建立過的每一個畫面，依建立的順序；離開後仍留著 */
    val screens = mutableListOf<TestScreen>()

    /** 處理過的每一個輸出，依處理的順序 */
    val handledOutputs = mutableListOf<HandledOutput>()

    /** 每個畫面所在的視窗處理返回的物件，以畫面的名稱對應；sheet 與對話框各有自己的視窗 */
    private val backDispatchers = mutableMapOf<String, OnBackPressedDispatcher>()

    /** 每一次收到關閉要求的畫面名稱 */
    val dismissRequests = mutableListOf<String>()

    /** 每一次出現的畫面名稱 */
    val appearances = mutableListOf<String>()

    /** 是否顯示內容，`false` 和正式的 App 鎖定時相同 */
    var isContentVisible by mutableStateOf(true)

    /** 顯示導覽的 Activity */
    private val contentHost = TestContentHost { Content() }

    /** 套用主題的導覽；需要在同一個 Activity 放其他物件的測試自己呼叫，其他測試使用 [launch] */
    @Composable
    fun Content() {
        LKTheme { TabbedNavDisplay(navigation, isContentVisible) { TestScreenContent(it) } }
    }

    /**
     * 開啟 Activity 並顯示目前的分頁
     *
     * @param composeRule 讀取畫面內容的規則
     * @return 操作畫面的物件，用完要關閉
     */
    fun launch(composeRule: ComposeTestRule): ScreenDriver = contentHost.launch(composeRule)

    /**
     * 等第一個畫面顯示，再依序開啟每一個畫面，每次都等到顯示；內容都要是 [TestScreenBody.BUTTON]
     *
     * @param screen 剛開啟的畫面
     * @param keys 第一個畫面之上，由下而上的畫面
     */
    fun push(screen: ScreenDriver, vararg keys: TestScreenKey) {
        screen.waitForText(
            screen.onMain {
                navigation.selectedBackStack.entries
                    .first()
                    .key.name
            },
        )
        keys.forEach { key ->
            screen.onMain { navigation.selectedBackStack.push(key) }
            screen.waitForText(key.name)
        }
    }

    /**
     * 在一個畫面的視窗按一次返回，不等關閉的動畫；連續呼叫可以重現動畫期間又按一次
     *
     * @param name 正在顯示的畫面的名稱
     * @throws NoSuchElementException 沒有顯示過這個畫面時
     */
    fun pressBack(name: String) {
        backDispatchers.getValue(name).onBackPressed()
    }

    /** 之後開啟的 Activity 不再顯示測試畫面 */
    override fun close() {
        contentHost.close()
    }

    /**
     * 一個測試畫面，取得 Store 與收集狀態的方式和正式的畫面相同
     *
     * @param entry 要顯示的那一層
     */
    @Composable
    private fun TestScreenContent(entry: BackStackEntry<TestScreenKey>) {
        val key = entry.key
        val model = storeViewModel(makeStore = { open(key) }, handleOutput = ::handle)
        val state by model.collectStateAndOutputs()
        val backDispatcher = LocalOnBackPressedDispatcherOwner.current?.onBackPressedDispatcher
        SideEffect { if (backDispatcher != null) backDispatchers[key.name] = backDispatcher }
        OnScreenAppeared { appearances += key.name }
        if (key.dismissal != TestDismissal.DEFAULT) {
            OnDismissRequest {
                dismissRequests += key.name
                if (key.dismissal == TestDismissal.CLOSING) navigation.remove(entry)
            }
        }
        when (key.body) {
            TestScreenBody.BUTTON ->
                LKButton(label = key.name, onClick = { model.store.send(TestScreenIntent.Tapped) })

            TestScreenBody.TEXT_FIELD_READING_BACK ->
                ReadingBackTextField(state.text, readText = { model.store.state.value.text }) {
                    model.store.send(TestScreenIntent.TextChanged(it))
                }

            TestScreenBody.TEXT_FIELD_OWNING_TEXT ->
                OwningTextField(initialText = state.text) { model.store.send(TestScreenIntent.TextChanged(it)) }
        }
    }

    /**
     * 建立一個畫面的 Store 並記錄下來
     *
     * @param key 要顯示的畫面
     * @return 已經開始觀察關閉的 Store
     */
    private fun open(key: TestScreenKey): TestScreenStore {
        val screen = TestScreen(key, index = screens.size, runtime)
        screens += screen
        screen.store.send(TestScreenIntent.Opened)
        return screen.store
    }

    /**
     * 記錄一個輸出，並以送出意圖有沒有作用確認 Store 是否已經關閉
     *
     * @param output 畫面送出的輸出
     */
    private fun handle(output: TestScreenOutput) {
        val store = screens[output.screenIndex].store
        val tapCount = store.state.value.tapCount
        store.send(TestScreenIntent.Tapped)
        handledOutputs += HandledOutput(output.value, isStoreClosed = store.state.value.tapCount == tapCount)
        onOutput(output.value)
    }
}

/**
 * 送出意圖之後立刻讀回文字的輸入欄位
 *
 * 只靠收集到的狀態時，重組可能早於狀態送達，欄位會短暫換回舊的文字，組字中的內容因此遺失
 *
 * @param text 收集到的文字，Store 自己改變文字時由它更新
 * @param readText 讀取 Store 目前的文字
 * @param onTextChange 送出修改後的文字
 */
@Composable
private fun ReadingBackTextField(
    text: String,
    readText: () -> String,
    onTextChange: (String) -> Unit,
) {
    var shownText by remember { mutableStateOf(text) }
    // 收集到的可能是舊的文字，所以只當作通知，內容仍從 Store 讀取
    LaunchedEffect(text) { shownText = readText() }
    LKTextField(
        value = shownText,
        onValueChange = {
            onTextChange(it)
            shownText = readText()
        },
    )
}

/**
 * 自己持有文字的輸入欄位；Store 改變文字時不會反映到欄位
 *
 * @param initialText 一開始的文字
 * @param onTextChange 送出修改後的文字，比輸入晚一次派送
 */
@Composable
private fun OwningTextField(initialText: String, onTextChange: (String) -> Unit) {
    val field = rememberTextFieldState(initialText)
    LaunchedEffect(field) { snapshotFlow { field.text.toString() }.collect(onTextChange) }
    OutlinedTextField(state = field)
}
