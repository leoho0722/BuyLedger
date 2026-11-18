## ADDED Requirements

### Requirement: Retained schema version shapes are locked by a test

When a later schema version changes a top-level model type, every retained version that referenced it SHALL keep declaring the shape it originally persisted by referencing a frozen shadow type instead. A shadow of a retained version SHALL be built from raw values rather than from a domain type, so that changing a domain type never changes how a retained version reads or writes its rows.

A test SHALL lock the shape of every retained version. For each entity of a version it SHALL compare the attribute names, types, optionality and attribute options (including the original name and uniqueness), the indices, the uniqueness constraints, and the entity version hashes against literal values, and SHALL fail on any difference, naming the version and the entity. The literal values of a version SHALL be captured while that version still references the top-level types, and the work that later freezes that version SHALL NOT edit them, so that a shadow copied with a missing index or attribute option fails the test instead of being compared with itself. An on-disk migration test alone SHALL NOT be taken as evidence that a frozen shape is unchanged, because a store opens even when a shadow omits an index.

#### Scenario: A frozen shadow that omits an index fails the test

- **WHEN** the frozen V16 order source shadow is declared without the index on its name
- **THEN** the shape test fails, naming V16 and the order source entity, while the on-disk migration tests still pass

#### Scenario: Changing an attribute of a retained version fails the test

- **WHEN** the type of one attribute of the V16 order shadow is changed
- **THEN** the shape test fails, naming V16 and the order entity

#### Scenario: Retained shadows do not read a domain type

- **WHEN** the shadows of the retained versions are inspected
- **THEN** none of them is constructed from an order domain value, and the migration tests build their older stores from raw values

##### Example: versions locked after this change

| Version | Role | Order entity | Order source and payment method entities |
| --- | --- | --- | --- |
| V15 | floor | frozen shadow built from raw values | frozen shadows |
| V16 | retained | frozen shadow built from raw values | frozen shadows |
| V17 | target | top-level type | top-level types |
