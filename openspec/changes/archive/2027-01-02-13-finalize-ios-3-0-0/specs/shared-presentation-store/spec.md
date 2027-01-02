## MODIFIED Requirements

### Requirement: Resident shared stores exist only while the ledger is ready

The shared stores of the resident tabs of a window SHALL be created when the shared session reports that the ledger is ready, or when the window opens after that, and SHALL NOT exist in any other launch phase, because the shared database is not open before that. Receiving ready again SHALL NOT replace the stores, and when the session leaves ready or the window is closed, each store SHALL be closed exactly once. Once the ledger is ready, no migration request SHALL make the launch gate of the migration engine, or the launch phase that the session derives from it, leave ready during the same launch, so that no open screen loses its database.

#### Scenario: The gate is not ready yet

- **GIVEN** a launch that is still preparing the ledger
- **WHEN** the app coordinator of a window is created
- **THEN** no resident store exists

#### Scenario: The gate becomes ready twice

- **WHEN** the launch gate becomes ready and ready is received a second time
- **THEN** each resident store has been created once and is still open

#### Scenario: Migration requests after the launch

- **GIVEN** a launch whose gate is ready
- **WHEN** a clean-up after the launch, a refresh of the report, a second preparation and an action of a blocking screen are requested one after the other
- **THEN** the gate stays ready
