## Purpose

規定訂單與開團從資料庫讀出的順序，以及 App 內把同一份資料重新依日期排序時使用的同一條規則，讓日期相同的項目在每次載入、每個資料庫與每個平台都有固定順序。不涵蓋開團清單畫面依名稱排列同日期開團的規則 (見 `campaign-management`)，也不涵蓋客戶列與分析類別依金額的排序 (見 `customer-summary`、`order-category-assignment`)。

## ADDED Requirements

### Requirement: Orders and campaigns with equal dates are read in identifier order

Every read that returns the orders of the ledger SHALL order them by date from newest to oldest, and every read that returns the campaigns SHALL order them by open date from newest to oldest. Items whose dates are equal SHALL be ordered by identifier in ascending order, comparing the UTF-8 bytes of the identifiers; the comparison SHALL NOT depend on the language or region of the device and SHALL NOT compare digits by numeric value. Code that sorts already loaded orders or campaigns by date again, such as the orders within one day of the order list, the recent orders of the overview and the campaigns after one of them is saved, SHALL apply the same rule. A screen MAY apply a further order that its own specification defines, such as the campaign list, which orders campaigns with the same open date by name.

#### Scenario: Orders with the same date

- **GIVEN** four stored orders with the same date and the identifiers `b`, `A`, `a10` and `a2`, and one order with a later date
- **WHEN** the orders are read
- **THEN** the later order comes first, followed by `A`, `a10`, `a2` and `b`

#### Scenario: Campaigns opened on the same date

- **GIVEN** two stored campaigns with the same open date and the identifiers `campaign-2` and `campaign-10`
- **WHEN** the campaigns are read
- **THEN** `campaign-10` comes before `campaign-2`, because the digits are not compared by numeric value as a language-dependent ordering would do

#### Scenario: Saving an order does not leave it in a temporary position

- **GIVEN** a loaded order with the identifier `A` and a new order with the identifier `B` and the same date
- **WHEN** the new order is saved and the order list shows that day
- **THEN** `A` comes before `B`, the same as after the orders are loaded again
