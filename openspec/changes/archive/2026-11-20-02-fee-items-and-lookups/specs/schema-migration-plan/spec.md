## ADDED Requirements

### Requirement: Fee rates migrate into fee entries and seeded lookups

The migration from V17 to V18 SHALL carry every order's card, platform and payment fee rates into fee entries rather than dropping them, and SHALL seed the lookups those entries come from, so that the app is usable with its existing data immediately after the update. It SHALL:

- create the fee items 刷卡手續費 (rate on the foreign card payment, unrounded, applied to new orders, default value taken from the most recent order's card fee rate, or 0 when there is no order), 平台手續費 (rate on the charged amount, rounded up, default value 0, not applied to new orders) and 金流手續費 (rate on the charged amount, unrounded, default value 0, not applied to new orders);
- create an order source record and a payment method record (with no flags set) for every non-empty order source and payment method that orders reference but the lookups no longer hold, so that every configuration below has a record to belong to;
- give every order source that appears on an order the fee 平台手續費 with the platform fee rate of that source's most recent order;
- make every order source accept every payment method that appears together with it on an order, with the fee 金流手續費 at the payment fee rate of that combination's most recent order;
- give every order the entries 刷卡手續費 (origin other), 平台手續費 (origin order source) and 金流手續費 (origin payment method) with its own rates.

A rate of zero SHALL NOT create a fee or an entry, and an empty order source or payment method SHALL NOT create a combination. The most recent order SHALL be the one with the latest order date, and on equal dates the one with the greater identifier, so that the result is deterministic. The V17 to V18 stage SHALL be a custom stage, because it backfills data derived from existing rows, which a lightweight stage cannot do. The V17 to V18 stage SHALL keep the fee rate fields and the cash-on-delivery fields, so that a later stage removes them only after every reader uses fee entries. The backfill SHALL only fill what is empty: fee entries of orders that have none, the configuration of order sources that have none, and missing lookup records, so that running it again on a partly filled store never overwrites what is there. A store created fresh at the target SHALL start with empty fee item and order source configurations.

#### Scenario: Orders and lookups after the migration

- **GIVEN** a V17 store with order A (蝦皮, 信用卡, 2026-05-01, card 0.015, platform 0.05, payment 0.02), order B (蝦皮, 信用卡, 2026-06-01, card 0.015, platform 0.06, payment 0.025), and order C (IG, 銀行轉帳, 2026-06-02, card 0, platform 0, payment 0)
- **WHEN** the store is migrated to V18
- **THEN** the lookups and orders match the table

##### Example: migrated values

| Item | Result |
| --- | --- |
| 刷卡手續費 default value | 0 (order C is the most recent order) |
| 蝦皮 fees | 平台手續費 0.06 (order B) |
| 蝦皮 accepted payment methods | 信用卡 with 金流手續費 0.025 (order B) |
| IG fees | none (rate 0) |
| IG accepted payment methods | 銀行轉帳 with no fees |
| Order A entries | 刷卡手續費 0.015, 平台手續費 0.05, 金流手續費 0.02 |
| Order C entries | none |

#### Scenario: Names used only by orders get records

- **GIVEN** a V17 store whose order D references the order source IG and the payment method 街口支付, while neither is in the lookups
- **WHEN** the store is migrated to V18
- **THEN** the order source lookup contains IG accepting 街口支付, the payment method lookup contains 街口支付 with no flags set, and order D is unchanged apart from its fee entries

#### Scenario: The old fields are kept at V18

- **WHEN** the V17 store of the first scenario is migrated to V18
- **THEN** order A still holds the card fee rate 0.015, the platform fee rate 0.05 and the payment fee rate 0.02 in its fee rate fields, and its fee entries carry the same values

#### Scenario: A fresh store starts without fee configuration

- **WHEN** the app creates a new store at the target
- **THEN** the fee item lookup is empty and no order source has fees or accepted payment methods

## MODIFIED Requirements

### Requirement: Data preservation across retained migrations

Opening a store at any retained version SHALL preserve every persisted record and its field values through migration to the target. No retained migration stage SHALL drop or corrupt existing rows. When a persisted field or master-data entity is renamed, the bridging migration SHALL preserve existing values under the new name rather than dropping them. When a field is replaced by a new representation, the bridging migration SHALL carry its values into that representation, and a later stage SHALL remove the replaced field only after every reader uses the new one; a field SHALL be discarded without being carried only when the requirement introducing that change states why its values no longer have any effect. When an attribute's storage location changes — for example when binary payloads move out of the record row into adjacent external storage — the bridging migration SHALL preserve the stored values byte for byte, and SHALL NOT require existing rows to be rewritten in order to remain readable.

The stage kind bridging a version pair SHALL be chosen on the evidence of an on-disk migration test rather than assumed from the shape of the change.

#### Scenario: Orders survive floor-to-target migration

- **WHEN** a store written at the floor version contains order records and their related master data
- **THEN** after opening with the plan, all order records and their fields remain intact at the target version

##### Example: an order and its master data survive V15 to V18 migration

- **GIVEN** an on-disk store at the floor version (V15) containing 1 order record with a customer, two categories, two campaign names, two merged source IDs, the reconciliation status "對帳成功" and one photo, plus the order sources "蝦皮" and "IG" and the payment methods "無卡" (cardless), "匯款" (bank transfer) and "信用卡" (no flags)
- **WHEN** the store is reopened with the migration plan targeting V18
- **THEN** the order is present with the same customer, categories, campaign names, merged source IDs, reconciliation status and photo bytes, both order sources remain, and each payment method keeps its flags

#### Scenario: Reconciliation-status rename migration preserves values

- **WHEN** a store persisted before the reconciliation-status rename (the order field and master table previously named with the "verification" identifier) is opened with the migration plan
- **THEN** every order's reconciliation-status value and every reconciliation-status master entry is preserved under the renamed field and table, with no rows dropped

#### Scenario: Relocating binary payloads preserves them byte for byte

- **WHEN** a store persisted before an attribute's binary payloads moved to external storage is opened with the plan targeting the version that relocates them
- **THEN** every record retains its payloads with identical bytes, and records written before the change remain readable without being rewritten

#### Scenario: Stage kind is settled by test evidence

- **WHEN** a new version pair is bridged and it is unclear whether a lightweight stage suffices
- **THEN** an on-disk migration test decides it, and a custom stage is adopted only after a lightweight stage is observed to fail, or when the stage must backfill data derived from existing rows
