plugins {
    alias(libs.plugins.shared.module)
    alias(libs.plugins.parity.fixtures)
}

kotlin {
    sourceSets {
        commonMain.dependencies {
            // `CanonicalDecimal` 的公開介面使用 `BigDecimal`
            api(libs.bignum)
            // `LedgerCalendar` 的公開介面使用 `TimeZone`
            api(libs.kotlinx.datetime)
            implementation(libs.kotlinx.coroutines.core)
        }
    }
}
