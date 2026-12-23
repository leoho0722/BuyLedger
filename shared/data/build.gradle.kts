import com.leoho.buyledger.buildlogic.CheckSchemaSnapshots

plugins {
    alias(libs.plugins.shared.module)
    alias(libs.plugins.parity.fixtures)
    alias(libs.plugins.sqldelight)
}

/** `.sq`、遷移檔與每個版本的快照 */
val schemaDirectory: Directory = layout.projectDirectory.dir("src/commonMain/sqldelight")

kotlin {
    sourceSets {
        commonMain.dependencies {
            // repository 的參數與結果使用 `:core-model` 的值型別
            api(projects.coreModel)
            implementation(projects.domain)
            implementation(libs.kotlinx.coroutines.core)
            implementation(libs.kotlinx.io.core)
        }
        androidMain.dependencies {
            implementation(libs.sqldelight.androidDriver)
        }
        iosMain.dependencies {
            implementation(libs.sqldelight.nativeDriver)
        }
        getByName("androidHostTest").dependencies {
            implementation(libs.sqldelight.jdbcDriver)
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
