package com.leoho.buyledger.platform

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.nio.channels.FileChannel
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.nio.file.StandardOpenOption

/**
 * 以新的內容取代檔案；先寫進暫存檔再改名，所以檔案不會是不完整的內容
 *
 * 行程在途中結束時可能留下暫存檔，下次寫入時覆蓋
 *
 * @receiver 要取代的檔案，目錄還沒建立時一起建立
 * @param content 新的內容
 * @throws IOException 寫不進去時，檔案不變
 */
internal fun File.replaceContent(content: String) {
    parentFile?.mkdirs()
    val temporaryFile = File(parentFile, "$name.tmp")
    try {
        FileOutputStream(temporaryFile).use { output ->
            output.write(content.toByteArray())
            output.fd.sync()
        }
        Files.move(temporaryFile.toPath(), toPath(), StandardCopyOption.ATOMIC_MOVE)
    } catch (error: IOException) {
        // 刪不掉時也要丟出原本的原因，所以不使用 `Files.delete`，它會丟出自己的例外
        temporaryFile.delete()
        throw error
    }
}

/**
 * 把這個檔案的建立或刪除寫進儲存裝置，之後斷電也不會還原
 *
 * @receiver 剛建立或刪除的檔案
 * @throws IOException 沒有寫進儲存裝置時
 */
internal fun File.syncParentDirectory() {
    val directory = absoluteFile.parentFile ?: return
    // 以唯讀開啟，目錄才打得開
    FileChannel.open(directory.toPath(), StandardOpenOption.READ).use { it.force(true) }
}

/**
 * 刪除檔案並寫進儲存裝置，斷電後也不會再出現
 *
 * @receiver 要刪除的檔案
 * @return 檔案已經不在時為 `true`，包括原本就沒有；刪不掉，或刪除沒有寫進儲存裝置時為 `false`
 */
internal fun File.deleteDurably(): Boolean = try {
    if (Files.deleteIfExists(toPath())) syncParentDirectory()
    true
} catch (_: IOException) {
    false
}
