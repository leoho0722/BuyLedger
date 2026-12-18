## MODIFIED Requirements

### Requirement: Data preservation across retained migrations

Opening a store at any retained version SHALL preserve every persisted record and its field values through migration to the target. No retained migration stage SHALL drop or corrupt existing rows. When a field is replaced by a new representation, the bridging migration SHALL carry its values into that representation, and a later stage SHALL remove the replaced field only after every reader uses the new one; a field SHALL be discarded without being carried only when the requirement introducing that change states why its values no longer have any effect.

#### Scenario: Orders survive floor-to-target migration

- **WHEN** a store written at the floor version contains order records and their related master data
- **THEN** after opening with the plan, all order records and their fields remain intact at the target version

##### Example: an order and its master data survive V16 to V19 migration

- **GIVEN** an on-disk store at the floor version (V16) containing 1 order record with a customer, two categories, two campaign names, two merged source IDs, the reconciliation status "對帳成功" and one photo, plus the order sources "蝦皮" and "IG" and the payment methods "無卡" (cardless), "匯款" (bank transfer), "信用卡" (no flags) and "貨到付款" (cash on delivery)
- **WHEN** the store is reopened with the migration plan targeting V19
- **THEN** the order is present with the same customer, categories, campaign names, merged source IDs, reconciliation status and photo bytes, both order sources remain, "無卡", "匯款" and "信用卡" keep their flags, and "貨到付款" remains with both the cardless and bank transfer flags off

## REMOVED Requirements

### Requirement: Type-changing migrations preserve values through a custom stage

**Reason**: Its first sentence states a general rule for type changes. Keeping every value is already required by "Data preservation across retained migrations" and "Carried values stay in the store between migration closures and stages"; requiring a custom stage is a choice of stage kind, which the procedure named under **Migration** settles for each kind of change. Its remaining clauses and both of its scenarios describe the V10 to V11 stage, which left the migration plan when the floor rose to V13; with the floor at V16 no test can build a V10 store and migrate it with the plan, so neither scenario can be verified.

**Migration**: A future change that alters how a field is represented follows "Data preservation across retained migrations" (a replaced field's values are carried into the new representation before a later stage removes it) and "Carried values stay in the store between migration closures and stages". The procedure for changing a field's type, including which stage kind each step uses and why a same-name type change takes more than one step, is kept in `.claude/rules/ios-data-layer.md` under 「Schema 與遷移」.
