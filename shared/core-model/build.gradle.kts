plugins {
    alias(libs.plugins.shared.module)
}

kotlin {
    sourceSets {
        commonMain.dependencies {
            // `CanonicalDecimal` 的公開介面使用 `BigDecimal`
            api(libs.bignum)
        }
    }
}
