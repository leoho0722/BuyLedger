package com.leoho.buyledger.launch

import com.leoho.buyledger.platform.replaceContent
import com.leoho.buyledger.platform.syncParentDirectory
import java.io.File
import java.io.IOException
import java.nio.file.Files

/**
 * 保存連續幾次在開啟帳本的途中結束的檔案；開啟之前加一，回報可不可以使用之後刪除
 *
 * @property file 紀錄檔，放在系統不會備份的目錄：新裝置上的帳本沒有在那裡中斷過
 */
class LaunchInterruptionCounter(private val file: File) {

    /**
     * 讀取目前的次數
     *
     * @return 連續的次數；沒有紀錄或讀不懂時為 0，不因為這項保護擋住可以使用的帳本
     */
    fun read(): Int = try {
        file
            .readText()
            .trim()
            .toIntOrNull()
            ?.coerceAtLeast(0) ?: 0
    } catch (_: IOException) {
        0
    }

    /**
     * 次數加一並寫進儲存裝置
     *
     * @throws IOException 寫不進去時，次數不變
     */
    fun increment() = file.replaceContent("${read() + 1}\n")

    /**
     * 次數歸零
     *
     * @return 紀錄已經不在時為 `true`，包括原本就沒有；刪不掉，或刪除沒有寫進儲存裝置時為 `false`
     */
    fun reset(): Boolean = try {
        if (Files.deleteIfExists(file.toPath())) file.syncParentDirectory()
        true
    } catch (_: IOException) {
        false
    }
}
