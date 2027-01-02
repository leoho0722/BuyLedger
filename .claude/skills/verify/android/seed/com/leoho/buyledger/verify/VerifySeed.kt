package com.leoho.buyledger.verify

import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.shared.debugsupport.SeedProfile
import com.leoho.buyledger.testing.TestInstallation
import com.leoho.buyledger.testing.withMockPlatform
import org.junit.Test
import java.time.ZoneId
import kotlin.time.Clock
import kotlin.time.Instant

/**
 * 產生一份種子帳本，由驗證流程的 `android.py seed` 執行，再複製成 App 的帳本
 *
 * 帳本留在快取目錄的 `verify-seed/files/`，所以這裡只結束行程，不刪除檔案
 */
class VerifySeed {

    /** 寫入參數 `profile` 指定的種子；`now` 是種子的今天，沒有時使用裝置的時間 */
    @Test
    fun seed() {
        val arguments = InstrumentationRegistry.getArguments()
        val profile = SeedProfile.valueOf(checkNotNull(arguments.getString("profile")) { "沒有指定種子的組合" })
        val installation = TestInstallation("verify-seed")
        val process = installation.start(
            overrides = { withMockPlatform() },
            now = arguments.getString("now")?.let(Instant::parse) ?: Clock.System.now(),
            timeZone = ZoneId.systemDefault(),
        )
        process.seed(profile)
        installation.stop()
    }
}
