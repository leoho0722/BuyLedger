## REMOVED Requirements

### Requirement: The dataset checksum is the SHA-256 of a canonical serialization

**Reason**: The checksum only proved that an import kept the content of the SwiftData store, and the import is removed.
**Migration**: Tests compare the tables of the ledger directly.

---
### Requirement: The checksum computation reports per-record hashes and control totals

**Reason**: The checksum only proved that an import kept the content of the SwiftData store, and the import is removed.
**Migration**: Tests compare the tables of the ledger directly.

---
### Requirement: Photo files are checked by size or by a recomputed hash

**Reason**: The checksum only proved that an import kept the content of the SwiftData store, and the import is removed.
**Migration**: Tests compare the tables of the ledger directly.

---
### Requirement: Serialized keys match the stored attributes

**Reason**: The checksum only proved that an import kept the content of the SwiftData store, and the import is removed.
**Migration**: The snapshot of `repository-scenarios` keeps this rule, as `shared-ledger-database` "Repository writes match the Swift services" requires.

---
### Requirement: Every implementation reproduces the golden vectors

**Reason**: The checksum only proved that an import kept the content of the SwiftData store, and the import is removed.
**Migration**: Tests compare the tables of the ledger directly.
