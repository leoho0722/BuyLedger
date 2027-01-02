## MODIFIED Requirements

### Requirement: Reserved future directories are documented, not stubbed

The README project structure section SHALL document the full monorepo layout contract: apps/ios as the existing Apple project, apps/android as a reserved future deployable unit, and shared/ as the home of cross-platform content. shared/ exists once it holds real cross-platform content, starting with the formula parity fixtures under shared/fixtures/. Directories that remain reserved SHALL be marked as not yet created, and the repository SHALL NOT contain empty placeholder directories or placeholder-only files for platforms or shared content that have no code or content.

#### Scenario: Reading the layout contract

- **WHEN** a contributor reads the README project structure section
- **THEN** it SHALL show apps/ios and shared/ with their actual contents and SHALL list apps/android as a reserved directory that does not yet exist on disk

#### Scenario: No placeholder directories on disk

- **WHEN** the repository tree is listed
- **THEN** apps/ SHALL contain only ios, shared/ SHALL contain only directories that hold real content, and no empty placeholder directory SHALL exist for platforms or shared content that have no code or content
