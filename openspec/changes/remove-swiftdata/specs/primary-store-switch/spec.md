## REMOVED Requirements

### Requirement: The primary store is decided by the migration state

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: None. The shared database is the only store of the ledger.

---
### Requirement: The switch happens only when both stores match

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: None. The shared database is the only store of the ledger.

---
### Requirement: A shared database that cannot be opened blocks the normal interface

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: The behavior is defined by `persistence-failure-recovery` "A ledger that cannot be used blocks the normal interface" and "A ledger is moved aside only after confirmation and is kept".

---
### Requirement: Every ledger write passes through one ledger writer

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: The requirement moves to `shared-ledger-database` "Every ledger write passes through one ledger writer".

---
### Requirement: A build from 3.0.0 on never shows the ledger from SwiftData

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: None. The shared database is the only store of the ledger.

---
### Requirement: SwiftData is opened only for a pending legacy import

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: None. The shared database is the only store of the ledger.

---
### Requirement: A retired legacy store is imported again only at the user's request

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: None. The shared database is the only store of the ledger.

---
### Requirement: A launch that cannot read its migration records still has an exit

**Reason**: The shared database is the only store, so there is no switch between stores.
**Migration**: None. The shared database is the only store of the ledger.
