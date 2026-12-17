## ADDED Requirements

### Requirement: Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries

A V18 to V19 stage SHALL remove the card, platform and payment fee rate fields of orders, and the cash-on-delivery field of orders and payment methods, once every reader uses fee entries, without changing the carried fee entries. The cash-on-delivery flag SHALL be discarded rather than carried, because shipping is always included in the cost and the flag no longer affects any calculation.

Because the V17 to V18 backfill is saved separately from the V17 to V18 schema change, a store can reach V18 with the backfill unfinished. The V18 to V19 stage SHALL therefore be a custom stage that, while the old fields are still readable, runs the same backfill again when the store holds no fee item record, and only then removes the fields, so that rates are never lost. This rerun SHALL only fill what is empty, as the V17 to V18 backfill does: fee entries of orders that have none, the configuration of order sources that have none, and missing lookup records. A store that holds any fee item record SHALL NOT be backfilled again.

#### Scenario: The carried entries survive the removal of the old fields

- **GIVEN** a V17 store with order A (蝦皮, 信用卡, 2026-05-01, card 0.015, platform 0.05, payment 0.02)
- **WHEN** the store is migrated to the target
- **THEN** order A still has the entries 刷卡手續費 0.015, 平台手續費 0.05 and 金流手續費 0.02, and no fee rate or cash-on-delivery field remains in the target schema

#### Scenario: An interrupted backfill is completed before the old fields are removed

- **WHEN** a store in the V18 shape has orders with fee rates, no fee entries, and no fee item record, and it is migrated to the target
- **THEN** the result equals that of migrating the same data from V17, including when every order's rates are 0

#### Scenario: A store that already has fee items is not backfilled again

- **WHEN** a store in the V18 shape holds a fee item record and is migrated to the target
- **THEN** the backfill does not run again, and the fee items, order source configurations and fee entries are unchanged apart from the removed fields

## MODIFIED Requirements

### Requirement: Data preservation across retained migrations

Opening a store at any retained version SHALL preserve every persisted record and its field values through migration to the target. No retained migration stage SHALL drop or corrupt existing rows. When a persisted field or master-data entity is renamed, the bridging migration SHALL preserve existing values under the new name rather than dropping them. When a field is replaced by a new representation, the bridging migration SHALL carry its values into that representation, and a later stage SHALL remove the replaced field only after every reader uses the new one; a field SHALL be discarded without being carried only when the requirement introducing that change states why its values no longer have any effect. When an attribute's storage location changes — for example when binary payloads move out of the record row into adjacent external storage — the bridging migration SHALL preserve the stored values byte for byte, and SHALL NOT require existing rows to be rewritten in order to remain readable.

The stage kind bridging a version pair SHALL be chosen on the evidence of an on-disk migration test rather than assumed from the shape of the change.

#### Scenario: Orders survive floor-to-target migration

- **WHEN** a store written at the floor version contains order records and their related master data
- **THEN** after opening with the plan, all order records and their fields remain intact at the target version

##### Example: an order and its master data survive V15 to V19 migration

- **GIVEN** an on-disk store at the floor version (V15) containing 1 order record with a customer, two categories, two campaign names, two merged source IDs, the reconciliation status "對帳成功" and one photo, plus the order sources "蝦皮" and "IG" and the payment methods "無卡" (cardless), "匯款" (bank transfer), "信用卡" (no flags) and "貨到付款" (cash on delivery)
- **WHEN** the store is reopened with the migration plan targeting V19
- **THEN** the order is present with the same customer, categories, campaign names, merged source IDs, reconciliation status and photo bytes, both order sources remain, "無卡", "匯款" and "信用卡" keep their flags, and "貨到付款" remains with both the cardless and bank transfer flags off

#### Scenario: Reconciliation-status rename migration preserves values

- **WHEN** a store persisted before the reconciliation-status rename (the order field and master table previously named with the "verification" identifier) is opened with the migration plan
- **THEN** every order's reconciliation-status value and every reconciliation-status master entry is preserved under the renamed field and table, with no rows dropped

#### Scenario: Relocating binary payloads preserves them byte for byte

- **WHEN** a store persisted before an attribute's binary payloads moved to external storage is opened with the plan targeting the version that relocates them
- **THEN** every record retains its payloads with identical bytes, and records written before the change remain readable without being rewritten

#### Scenario: Stage kind is settled by test evidence

- **WHEN** a new version pair is bridged and it is unclear whether a lightweight stage suffices
- **THEN** an on-disk migration test decides it, and a custom stage is adopted only after a lightweight stage is observed to fail, or when the stage must backfill data derived from existing rows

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
| V17 | retained | frozen shadow built from raw values | frozen shadows |
| V18 | retained | frozen shadow built from raw values | frozen payment method shadow; the order source entity references the top-level type, whose shape is unchanged in V19 |
| V19 | target | top-level type | top-level types |
