package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.platform.replaceContent
import com.leoho.buyledger.platform.syncParentDirectory
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import java.io.File
import java.io.IOException
import java.nio.file.Files

/**
 * 收集紀錄的選擇；和其他設定分開保存，因為要確定寫進檔案才算數
 *
 * 其他設定在背景存檔，存不進去時照常使用新的值。收集紀錄不能這樣，否則使用者關閉之後，下次開啟 App 又會開始收集：
 *
 * - 同意要寫進檔案才生效；寫不進去時丟出例外，這次執行維持原本的選擇
 * - 其他選擇一定生效：先刪除檔案，再寫入新的內容。空間不足時也刪得掉，沒有寫進去的話，下次開啟 App 會再詢問一次
 *
 * 內容很短，直接在呼叫的執行緒讀寫；只有選擇改變時才寫入。共用模組依序寫入，不會同時呼叫 [change]
 *
 * @property file 保存選擇的檔案，內容是 [TelemetryConsent.storedValue]
 * @property logWarning 記下讀取與存檔的失敗
 */
class TelemetryConsentFile(private val file: File, private val logWarning: (String, IOException) -> Unit) {

    /** 保存的字串；還沒選擇過，或讀不到檔案時為 `null` */
    @Volatile
    var value: String? = readFile()
        private set

    /**
     * 更改選擇，返回之後就讀得到；和目前相同時不寫入
     *
     * @param newValue 新的選擇保存的字串
     * @throws IOException 選擇是同意而且寫不進去時
     */
    fun change(newValue: String) {
        if (newValue == value) return
        if (newValue == TelemetryConsent.GRANTED.storedValue) {
            allow(newValue)
        } else {
            withdraw(newValue)
        }
    }

    /**
     * 寫進檔案之後才生效；寫不進去時檔案仍是原本的選擇
     *
     * @param newValue 同意保存的字串
     * @throws IOException 寫不進去時
     */
    private fun allow(newValue: String) {
        file.replaceContent(newValue)
        try {
            file.syncParentDirectory()
        } catch (error: IOException) {
            // 檔案已經是同意，不可以留到下次開啟 App
            file.delete()
            throw error
        }
        value = newValue
    }

    /**
     * 立刻生效，再更改檔案
     *
     * @param newValue 新的選擇保存的字串
     */
    private fun withdraw(newValue: String) {
        value = newValue
        try {
            if (Files.deleteIfExists(file.toPath())) file.syncParentDirectory()
            file.replaceContent(newValue)
        } catch (error: IOException) {
            logWarning("收集紀錄的選擇沒有存檔", error)
        }
    }

    /**
     * 讀取保存的選擇
     *
     * @return 檔案的內容；沒有檔案或讀不到時為 `null`
     */
    private fun readFile(): String? = try {
        if (file.exists()) file.readText() else null
    } catch (error: IOException) {
        logWarning("讀不到收集紀錄的選擇", error)
        null
    }
}
