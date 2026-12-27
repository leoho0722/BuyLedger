package com.leoho.buyledger.backup

import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.content.res.XmlResourceParser
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.LedgerPaths
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import org.xmlpull.v1.XmlPullParser

/**
 * 測試系統怎麼找到 [LedgerBackupAgent]，以及備份規則的內容
 *
 * `onFullBackup` 的參數只有系統能建立，所以以 [LedgerBackupOperation] 測試，再以 `bmgr` 實際備份確認
 */
class LedgerBackupAgentTest {

    /** 受測 App 的 context */
    private val context: Context = InstrumentationRegistry.getInstrumentation().targetContext

    /** 驗證 App 宣告使用自己的 agent、只備份檔案，而且備份時不建立 `BuyLedgerApplication` */
    @Test
    fun manifest_備份的宣告_使用自己的agent與受限模式() {
        // When
        val info = context.applicationInfo
        val restrictedMode = context.packageManager
            .getProperty(PackageManager.PROPERTY_USE_RESTRICTED_BACKUP_MODE, context.packageName)

        // Then
        assertEquals(LedgerBackupAgent::class.java.name, info.backupAgentName)
        assertTrue((info.flags and ApplicationInfo.FLAG_ALLOW_BACKUP) != 0, "沒有開啟備份")
        assertTrue((info.flags and ApplicationInfo.FLAG_FULL_BACKUP_ONLY) != 0, "不是只備份檔案")
        assertTrue(restrictedMode.isBoolean && restrictedMode.boolean, "沒有要求受限模式")
    }

    // spectra-scenario: android-backup-and-transfer / Reading the declared rules
    /** 驗證雲端備份要求加密並排除照片、移開的帳本與 Firebase 的紀錄，而且沒有限制裝置之間轉移的內容 */
    @Test
    fun dataExtractionRules_宣告的規則_雲端排除照片與紀錄而且轉移沒有限制() {
        // Given
        val paths = LedgerPaths(context.filesDir)
        val photosPath = paths.photosDirectory.relativeTo(context.filesDir).path

        // When
        val elements = context.resources.getXml(R.xml.data_extraction_rules).use(::readElements)

        // Then
        val excludedFiles = listOf("$photosPath/", "LedgerMovedAside/", ".crashlytics.v3/", "profiling/")
        val excludedDatabases = listOf(
            "com.google.android.datatransport.events",
            "google_app_measurement.db",
            "google_app_measurement_local.db",
        )
        val expected = listOf(
            "data-extraction-rules" to emptyMap<String, String>(),
            "cloud-backup" to mapOf("disableIfNoEncryptionCapabilities" to "true"),
        ) + excludedFiles.map { "exclude" to mapOf("domain" to "file", "path" to it) } +
            excludedDatabases.map { "exclude" to mapOf("domain" to "database", "path" to it) }
        assertEquals(expected, elements)
    }

    /**
     * 依序讀取 XML 的每個元素
     *
     * @param parser 還沒有開始讀取的 XML
     * @return 元素的名稱與屬性
     */
    private fun readElements(parser: XmlResourceParser): List<Pair<String, Map<String, String>>> = buildList {
        while (parser.next() != XmlPullParser.END_DOCUMENT) {
            if (parser.eventType != XmlPullParser.START_TAG) continue
            val attributes = (0..<parser.attributeCount)
                .associate { parser.getAttributeName(it) to parser.getAttributeValue(it) }
            add(parser.name to attributes)
        }
    }
}
