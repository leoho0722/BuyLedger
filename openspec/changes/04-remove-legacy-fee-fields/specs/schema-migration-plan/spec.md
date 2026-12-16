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
