## Purpose

定義 BuyLedger 儲存庫的頂層佈局契約：每個可部署單元 (平台 App、後端服務或網站) 位於 apps/ 之下，跨平台共享內容位於 shared/ 之下，平台中立內容 (規格、素材、根目錄文件) 留在儲存庫根目錄，且已提交的路徑引用始終反映實際佈局。

## MODIFIED Requirements

### Requirement: Deployable units are rooted under apps/

The repository SHALL place every deployable unit (a platform app, a backend service or a website) in its own directory directly under apps/. The Apple app Xcode project SHALL reside at apps/ios, containing the Xcode project bundle, the app source root, the unit test target directory, and the UI test target directory. The Xcode project's internal structure, scheme name, and bundle identifiers SHALL remain unchanged by the relocation. The backend service SHALL reside at apps/backend, containing its Go module and its own CLAUDE.md and README.md. The website SHALL reside at apps/website, containing the sources of its pages, its deployment definition and its own CLAUDE.md and README.md. A contract between a backend service and the apps SHALL reside under shared/, because more than one deployable unit is tested against it.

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

#### Scenario: Locating the website

- **WHEN** a contributor looks for the page that the apps open as the privacy policy
- **THEN** its sources SHALL exist under apps/website, and no page source SHALL exist under apps/ios or apps/android

### Requirement: Reserved future directories are documented, not stubbed

The README project structure section SHALL document the full monorepo layout contract: apps/ios as the Apple project, apps/android as the Android project, apps/backend as the backend service, apps/website as the website, and shared/ as the home of cross-platform content. A deployable unit or shared directory SHALL exist only once it holds real code or content. Directories that remain reserved SHALL be marked as not yet created, and the repository SHALL NOT contain empty placeholder directories or placeholder-only files for platforms or shared content that have no code or content.

#### Scenario: Reading the layout contract

- **WHEN** a contributor reads the README project structure section
- **THEN** it SHALL show apps/ios, apps/android, apps/backend, apps/website and shared/ with their actual contents

#### Scenario: No placeholder directories on disk

- **WHEN** the repository tree is listed
- **THEN** apps/ SHALL contain only ios, android, backend and website, shared/ SHALL contain only directories that hold real content, and no empty placeholder directory SHALL exist for platforms or shared content that have no code or content
