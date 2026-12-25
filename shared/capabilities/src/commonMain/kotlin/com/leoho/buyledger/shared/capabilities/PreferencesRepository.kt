package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * 偏好設定目前的值；建立時讀取一次，之後跟著寫入與外部變更更新
 *
 * @property storage 平台的鍵值儲存
 * @param scope 觀察外部變更的範圍，存活時間和 App 相同
 */
public class PreferencesRepository(private val storage: PreferenceStorage, scope: CoroutineScope) {

    /** 目前的偏好 */
    private val state = MutableStateFlow(PreferencesCodec.read(storage))

    /** 讓各次 [update] 的讀取、轉換與寫入不交錯 */
    private val writeLock = Mutex()

    /** 目前的偏好與之後的變更；值相同時不重複送出 */
    public val preferences: StateFlow<Preferences> = state.asStateFlow()

    init {
        scope.launch {
            storage.externalChanges().collect {
                // 讀取途中值被 `update` 換掉時 `MutableStateFlow.update` 會重讀，不以讀到一半的內容蓋掉新值
                state.update { PreferencesCodec.read(storage) }
            }
        }
    }

    /**
     * 讀取目前的偏好
     *
     * @return 目前的偏好
     */
    public fun current(): Preferences = state.value

    /**
     * 以保存的偏好為底修改並同步寫入，返回時 [current] 已經是保存後的內容；結果和保存的值相同時不寫入
     *
     * 可以從任何執行緒呼叫，同時呼叫時依序執行，後一次以前一次保存的內容為底
     *
     * @param transform 由保存的偏好算出新的偏好，只改要改的欄位；裡面不可再呼叫 [update]，否則永遠等不到自己結束
     * @return 保存後的偏好
     * @throws Exception [transform] 或平台儲存丟出的例外，此時 [current] 仍和儲存的內容一致
     */
    public fun update(transform: (Preferences) -> Preferences): Preferences =
        // 寫入要在返回前完成，共用程式碼又沒有執行緒鎖，所以阻塞等待 `Mutex`；持有期間不暫停
        runBlocking {
            writeLock.withLock {
                val stored = PreferencesCodec.read(storage)
                val changed = transform(stored)
                try {
                    if (changed != stored) PreferencesCodec.write(changed, storage)
                } finally {
                    // 以儲存的內容為準，寫到一半失敗時也一樣
                    state.value = PreferencesCodec.read(storage)
                }
                state.value
            }
        }
}
