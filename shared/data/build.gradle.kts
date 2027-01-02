import com.android.build.api.dsl.KotlinMultiplatformAndroidLibraryTarget
import com.leoho.buyledger.buildlogic.CheckSchemaSnapshots

plugins {
    alias(libs.plugins.shared.module)
    alias(libs.plugins.parity.fixtures)
    alias(libs.plugins.sqldelight)
}

/** `.sq`、遷移檔與每個版本的快照 */
val schemaDirectory: Directory = layout.projectDirectory.dir("src/commonMain/sqldelight")

kotlin {
    targets.withType<KotlinMultiplatformAndroidLibraryTarget>().configureEach {
        // `commonTest` 也在裝置上執行：正式的資料庫驅動與系統的 SQLite 只有那裡才有
        withDeviceTestBuilder { sourceSetTreeName = "test" }
    }

    sourceSets {
        commonMain.dependencies {
            // repository 的參數與結果使用這兩個模組的型別
            api(projects.coreModel)
            api(projects.domain)
            implementation(libs.kotlinx.coroutines.core)
            implementation(libs.kotlinx.io.core)
        }
        androidMain.dependencies {
            implementation(libs.androidx.sqlite.framework)
            implementation(libs.sqldelight.androidDriver)
        }
        iosMain.dependencies {
            implementation(libs.sqldelight.nativeDriver)
        }
        getByName("androidHostTest").dependencies {
            implementation(libs.sqldelight.jdbcDriver)
        }
        getByName("androidDeviceTest").dependencies {
            // Kotlin 外掛依 Gradle 的測試任務選擇測試框架，裝置上的測試沒有這個任務
            implementation(kotlin("test-junit"))
            implementation(libs.androidx.test.runner)
        }
    }
}

sqldelight {
    databases {
        create("LedgerDatabase") {
            packageName = "com.leoho.buyledger.shared.data.schema"
            dialect(libs.sqldelight.dialect)
            // 每次 `check` 把各版本的快照升到現行版本，再和 `.sq` 的結構比對
            verifyMigrations = true
            schemaOutputDirectory = schemaDirectory.dir("databases")
        }
    }
}

val checkSchemaSnapshots = tasks.register<CheckSchemaSnapshots>("checkSchemaSnapshots") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查資料庫的每個版本都提交了結構快照"
    migrations.from(fileTree(schemaDirectory) { include("**/*.sqm") })
    snapshots.from(fileTree(schemaDirectory) { include("**/*.db") })
}

tasks.check {
    dependsOn(checkSchemaSnapshots)
}
