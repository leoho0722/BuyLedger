## MODIFIED Requirements

### Requirement: Duplicate-name rejection stays ahead of any write

The campaign name uniqueness check SHALL run inside the transaction that saves the campaign, against the campaigns stored at that moment, and SHALL come before any row is changed. A duplicate name SHALL end that transaction without a change and SHALL be reported as an outcome of its own rather than as a storage failure, and no calendar reconciliation SHALL follow. A check before the transaction SHALL NOT replace it, because another write can take the name in between.

#### Scenario: Duplicate name never reaches persistence

- **WHEN** a save is attempted with a name that belongs to another campaign
- **THEN** the save reports that the name is taken, no stored campaign changes, and no calendar call is made
