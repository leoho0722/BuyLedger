## MODIFIED Requirements

### Requirement: Platform implementations are supplied when a container is created

The entry functions that create the app-wide container and an isolated environment SHALL take the platform implementations that do not depend on the storage of the app, such as the reporter for faults of shared stores. No implementation SHALL be attached after the container was created: a ledger write depends only on the shared database.

#### Scenario: Two environments with their own reporter

- **GIVEN** two isolated environments that were created with different fault reporters
- **WHEN** a store of the first environment reports a fault
- **THEN** only the reporter of the first environment receives it
