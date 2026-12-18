## MODIFIED Requirements

### Requirement: Removing pre-floor schema versions is a one-way operation

Removing the oldest versioned schemas and their stages SHALL raise the floor to the lowest retained version. After removal, a store persisted at a version below the new floor SHALL have no migration path, and ModelContainer initialization SHALL fail for such a store. Schema-version removal SHALL only be performed when no installed store can be at or below the removed versions. A store that cannot be migrated SHALL be preserved in place rather than reset, so that a later release which restores the missing migration path can still open it.

#### Scenario: Store below the floor has no migration path

- **WHEN** an on-disk store at a version below the floor is opened with the collapsed plan
- **THEN** ModelContainer initialization throws because no migration path exists

#### Scenario: Persistence fallback preserves an unmigratable store

- **WHEN** ModelContainer initialization throws because the store predates the floor
- **THEN** the app-level persistence bootstrap leaves every store file untouched, falls back to an in-memory container, and reports a degraded launch outcome that the app surfaces to the user

## REMOVED Requirements

### Requirement: CloudKit sync invalidates per-device removal safety

**Reason**: It states a rule for the developers who remove schema versions rather than a behavior of the app, and CloudKit sync is not enabled, so no test can verify it. The same rule is kept in `.claude/rules/ios-data-layer.md` under 「Schema 與遷移」, in the entry on removing old versions raising the floor.

**Migration**: The change that enables CloudKit sync re-evaluates schema-version removal before sync is turned on, as `.claude/rules/ios-data-layer.md` requires: the per-device "already at target is safe" reasoning holds only while sync is disabled.
