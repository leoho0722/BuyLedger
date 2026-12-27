package com.leoho.buyledger.testing

import android.os.ParcelFileDescriptor
import androidx.test.platform.app.InstrumentationRegistry

/**
 * 以 adb 的權限執行 shell 指令並等它結束
 *
 * @param command 要執行的指令；以空白分隔參數，引號與分號沒有特殊意義
 * @return 指令的輸出
 */
internal fun runShellCommand(command: String): String =
    ParcelFileDescriptor
        .AutoCloseInputStream(InstrumentationRegistry.getInstrumentation().uiAutomation.executeShellCommand(command))
        .bufferedReader()
        .use { it.readText() }
