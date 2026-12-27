## MODIFIED Requirements

### Requirement: Android checks run when the Android app or the shared modules change

Continuous integration SHALL run the Android unit tests, compile the instrumented tests of the Android app, run Android lint, build a debug APK, an unsigned release APK and an unsigned release app bundle of the Android app, and check that the Gradle wrapper versions of `apps/android/` and `shared/` are equal, for every pull request and push that changes files other than Markdown under `apps/android/`, `shared/` or `.github/`, except the backend deployment workflow `.github/workflows/backend-deploy.yml`, or that changes the iOS string catalog `apps/ios/BuyLedger/Resources/Localizable.xcstrings`, whose texts the Android unit tests compare with the Android resources, and on every manual dispatch. When the base commit cannot be resolved, the Android checks SHALL run. For every other pull request or push the Android job SHALL be skipped. The Android checks SHALL NOT require a repository secret and SHALL NOT sign the app. Android tests that need an emulator SHALL be compiled but SHALL NOT run in this job. A release build SHALL fail when its runtime dependencies contain, directly or indirectly, a shared module that is only for debug builds and tests.

#### Scenario: A change to the shared modules only

- **WHEN** a pull request changes only files under `shared/`, and at least one of them is not a Markdown file
- **THEN** the Android job runs its unit tests, compiles its instrumented tests, and runs lint, the debug build and the release builds, and its result is reported on the pull request

#### Scenario: A change to the iOS app only

- **WHEN** a pull request changes only files under `apps/ios/` other than the string catalog `apps/ios/BuyLedger/Resources/Localizable.xcstrings`
- **THEN** the Android job is skipped

#### Scenario: A change to the iOS string catalog only

- **WHEN** a pull request changes only `apps/ios/BuyLedger/Resources/Localizable.xcstrings`, and one of the changed texts differs from the Android text with the same key
- **THEN** the Android job runs and its unit tests name the key whose texts differ

#### Scenario: A change to documents only

- **WHEN** a pull request changes only Markdown files, such as `apps/android/README.md` and `shared/README.md`
- **THEN** the Android job is skipped

#### Scenario: Different Gradle wrapper versions

- **WHEN** a pull request changes the Gradle version in only one of the two wrapper properties files
- **THEN** the Android job fails and names both versions

#### Scenario: A debug-only module reaches the release build

- **WHEN** the Android app depends on the debug support module with a configuration that is part of the release build
- **THEN** the release build fails and names the module

## ADDED Requirements

### Requirement: Android screen references are compared in continuous integration

The Android job SHALL compare the rendered screens with the committed reference images in light and dark appearance on the JVM, without an emulator, and SHALL fail when a rendering differs from its reference beyond the tolerance stated in the tool configuration. Reference images recorded on a developer machine SHALL compare equal in continuous integration, and Traditional Chinese text SHALL render with its glyphs. Updating a reference image SHALL be part of the pull request that changes the screen.

#### Scenario: An unintended visual change

- **WHEN** a pull request changes a LeoKit token used by the order list without updating its reference images
- **THEN** the Android job fails and reports the differing references

#### Scenario: A reference recorded on a developer machine

- **GIVEN** a reference image with Traditional Chinese text recorded on a developer machine
- **WHEN** the Android job compares the same screen
- **THEN** the comparison passes
