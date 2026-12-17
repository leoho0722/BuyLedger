## ADDED Requirements

### Requirement: Carried values stay in the store between migration closures and stages

When a migration carries persisted values from one entity or attribute into another, the values SHALL stay in the store at every point of the migration and SHALL NOT be held in process memory, including static or other process-wide storage, between migration closures or between stages. The old and new forms SHALL coexist in at least one version of the plan, and the old form SHALL be removed only by a stage that leaves such a version. The step that writes the carried values SHALL write only what the new form does not yet hold, so that rerunning it after an interruption neither drops nor duplicates values. The requirement that introduces such a migration SHALL state how an incomplete carry is recognised and how a value already held by the new form is identified. A rename that the store performs in place, such as an attribute renamed through its original name, carries no values and is outside this requirement. The fee-rate migration is an instance: V18 holds the fee rates together with the fee entries, the backfill fills only orders and order sources that have none, and the V18 to V19 stage, recognising an incomplete backfill by the absence of any fee item record, completes it from the rates still in the store before it removes them.

#### Scenario: An interrupted carry resumes from the values still in the store

- **WHEN** a store left at the coexisting version with its carry incomplete is opened with the migration plan
- **THEN** the stage leaving that version completes the carry from the values still in the store, with the same result as an uninterrupted migration

##### Example: the fee backfill interrupted at V18

- **GIVEN** an on-disk store at V18 whose orders still hold their fee rates but no fee entries, and which holds no fee item record
- **WHEN** the store is opened with the migration plan targeting V19
- **THEN** every order holds the same fee entries as the same orders migrated from V17 without interruption

## MODIFIED Requirements

### Requirement: Data preservation across retained migrations

Opening a store at any retained version SHALL preserve every persisted record and its field values through migration to the target. No retained migration stage SHALL drop or corrupt existing rows. When a persisted field or master-data entity is renamed, the bridging migration SHALL preserve existing values under the new name rather than dropping them. When a field is replaced by a new representation, the bridging migration SHALL carry its values into that representation, and a later stage SHALL remove the replaced field only after every reader uses the new one; a field SHALL be discarded without being carried only when the requirement introducing that change states why its values no longer have any effect. When an attribute's storage location changes — for example when binary payloads move out of the record row into adjacent external storage — the bridging migration SHALL preserve the stored values byte for byte, and SHALL NOT require existing rows to be rewritten in order to remain readable.

The stage kind bridging a version pair SHALL be chosen on the evidence of an on-disk migration test rather than assumed from the shape of the change.

#### Scenario: Orders survive floor-to-target migration

- **WHEN** a store written at the floor version contains order records and their related master data
- **THEN** after opening with the plan, all order records and their fields remain intact at the target version

##### Example: an order and its master data survive V16 to V19 migration

- **GIVEN** an on-disk store at the floor version (V16) containing 1 order record with a customer, two categories, two campaign names, two merged source IDs, the reconciliation status "對帳成功" and one photo, plus the order sources "蝦皮" and "IG" and the payment methods "無卡" (cardless), "匯款" (bank transfer), "信用卡" (no flags) and "貨到付款" (cash on delivery)
- **WHEN** the store is reopened with the migration plan targeting V19
- **THEN** the order is present with the same customer, categories, campaign names, merged source IDs, reconciliation status and photo bytes, both order sources remain, "無卡", "匯款" and "信用卡" keep their flags, and "貨到付款" remains with both the cardless and bank transfer flags off

#### Scenario: Relocating binary payloads preserves them byte for byte

- **WHEN** a store persisted before an attribute's binary payloads moved to external storage is opened with the plan targeting the version that relocates them
- **THEN** every record retains its payloads with identical bytes, and records written before the change remain readable without being rewritten

#### Scenario: Stage kind is settled by test evidence

- **WHEN** a new version pair is bridged and it is unclear whether a lightweight stage suffices
- **THEN** an on-disk migration test decides it, and a custom stage is adopted only after a lightweight stage is observed to fail, or when the stage must backfill data derived from existing rows

### Requirement: Type-changing migrations preserve values through a custom stage

When a schema version changes the type of an existing attribute, the bridging migration SHALL map every persisted value into the new shape without data loss through a custom stage, carrying the values through the store as required by "Carried values stay in the store between migration closures and stages" rather than through process memory. The V10 → V11 stage SHALL convert each order's single category string into a category list (a non-empty string becomes a one-element list; an empty string becomes an empty list), convert each order's campaign name into a campaign list (a non-empty name becomes a one-element list; the empty unassigned string becomes an empty list), and initialize the new merged-source list to empty for every migrated order. The V10 schema SHALL be frozen as an embedded shadow definition so its attribute fingerprint stays intact.

#### Scenario: Single-select values migrate into lists

- **WHEN** a V10 store is opened with the plan targeting V11
- **THEN** every order's category and campaign values are mapped into lists per the conversion rules and no record is lost

##### Example: V10 to V11 value mapping

| V10 category | V10 campaignName | V11 categories | V11 campaignNames | V11 mergedSourceIDs |
| ------------ | ---------------- | -------------- | ----------------- | ------------------- |
| "beauty"     | "May-JP"         | ["beauty"]     | ["May-JP"]        | []                  |
| "beauty"     | ""               | ["beauty"]     | []                | []                  |
| ""           | ""               | []             | []                | []                  |

#### Scenario: On-disk regression covers the custom stage

- **WHEN** the on-disk migration regression suite runs
- **THEN** it includes a store persisted at V10 that is reopened with the plan, asserting the list conversions above and the survival of every other field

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
| V16 | floor | frozen shadow built from raw values | frozen shadows |
| V17 | retained | frozen shadow built from raw values | frozen shadows |
| V18 | retained | frozen shadow built from raw values | frozen payment method shadow; the order source entity references the top-level type, whose shape is unchanged in V19 |
| V19 | target | top-level type | top-level types |
