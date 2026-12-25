## MODIFIED Requirements

### Requirement: Deployable units are rooted under apps/

The repository SHALL place every deployable unit (a platform app or a backend service) in its own directory directly under apps/. The Apple app Xcode project SHALL reside at apps/ios, containing the Xcode project bundle, the app source root, the unit test target directory, and the UI test target directory. The Xcode project's internal structure, scheme name, and bundle identifiers SHALL remain unchanged by the relocation. The backend service SHALL reside at apps/backend, containing its Go module and its own CLAUDE.md and README.md. A contract between a backend service and the apps SHALL reside under shared/, because more than one deployable unit is tested against it.

#### Scenario: Locating the Apple project after restructure

- **WHEN** a developer or build tool resolves the Xcode project path
- **THEN** the project SHALL exist at apps/ios/BuyLedger.xcodeproj and no Xcode project SHALL exist under a repository-root BuyLedger/ directory

##### Example: directory relocation mapping

| Before | After |
| ------ | ----- |
| BuyLedger/BuyLedger.xcodeproj | apps/ios/BuyLedger.xcodeproj |
| BuyLedger/BuyLedger | apps/ios/BuyLedger |
| BuyLedger/BuyLedgerTests | apps/ios/BuyLedgerTests |
| BuyLedger/BuyLedgerUITests | apps/ios/BuyLedgerUITests |

#### Scenario: iOS and iPadOS both build after relocation

- **WHEN** the iOS simulator and iPadOS simulator builds are run serially against apps/ios/BuyLedger.xcodeproj with the BuyLedger scheme
- **THEN** both builds SHALL succeed without any source, resource, or build-setting change inside the Xcode project, and no macOS build SHALL be attempted (the app supports iphoneos/iphonesimulator only)

#### Scenario: Locating the backend service

- **WHEN** a developer or the continuous integration resolves the backend service
- **THEN** its Go module SHALL exist at apps/backend/go.mod, and the request and response samples that the apps are tested against SHALL exist under shared/backend-contract/

### Requirement: Reserved future directories are documented, not stubbed

The README project structure section SHALL document the full monorepo layout contract: apps/ios as the existing Apple project, apps/backend as the backend service, apps/android as a reserved future deployable unit, and shared/ as the home of cross-platform content. shared/ exists once it holds real cross-platform content, starting with the formula parity fixtures under shared/fixtures/. Directories that remain reserved SHALL be marked as not yet created, and the repository SHALL NOT contain empty placeholder directories or placeholder-only files for platforms or shared content that have no code or content.

#### Scenario: Reading the layout contract

- **WHEN** a contributor reads the README project structure section
- **THEN** it SHALL show apps/ios, apps/backend and shared/ with their actual contents and SHALL list apps/android as a reserved directory that does not yet exist on disk

#### Scenario: No placeholder directories on disk

- **WHEN** the repository tree is listed
- **THEN** apps/ SHALL contain only ios and backend, shared/ SHALL contain only directories that hold real content, and no empty placeholder directory SHALL exist for platforms or shared content that have no code or content
