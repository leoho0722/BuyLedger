## MODIFIED Requirements

### Requirement: A fixture subject without a Swift comparison keeps its cases

When a fixture subject is no longer compared with a Swift implementation, the shared build SHALL record the number of its cases and SHALL fail when the fixture file contains a different number, so that a case cannot disappear unnoticed. The Kotlin comparison of the subject SHALL stay. When the expected order depends on the name ordering of the platform, the Kotlin comparison on the `iosSimulatorArm64` target SHALL use the production ordering of iOS, as the requirement "Name ordering in shared formulas is supplied by the platform" states; for `customer-rows` and `insights-stats`, a Swift test SHALL in addition verify through the shared store that iOS produces the recorded order.

#### Scenario: A case is deleted

- **GIVEN** the `customer-rows` subject, whose Swift comparison has been removed
- **WHEN** one case is deleted from its fixture file
- **THEN** the shared build fails and names `customer-rows` with the expected and the actual number of cases

#### Scenario: Two customers with equal totals on iOS

- **GIVEN** the orders of the `customer-rows` case in which `Bob` and `Amy` have the same total spent
- **WHEN** they are stored in a shared database and the customers store reads them on iOS
- **THEN** the rows have the recorded order, with `Amy` before `Bob`

### Requirement: Fixture cases cover the boundaries of every subject

The committed fixtures SHALL include cases for: orders in more than one currency; an order with zero revenue; a margin and a growth ratio whose quotients do not terminate; a cardless deduction that would exceed the charged amount; every combination of fee calculation, rate base and rounding that the fee entry model allows; a merged proportional fee entry whose order summary is then computed under each rounding mode; two orders merged with the same fee rate of three percentage decimals; a quote whose converted amount is a whole number and one whose item price and shipping add up to a whole number only together, each with a fee that rounds down; the sum and the product of an amount with four decimal places and an amount with twelve integer digits, which verify that no digit is dropped; a merged result together with its source orders; a cancelled merged result; month boundaries evaluated in two different time zones; stepping back whole months from the last day of a month; a thirty-day window that crosses a daylight saving change in `America/Los_Angeles`; a previous month with zero revenue; a monthly goal percentage that a floating-point calculation would report one lower, a percentage just below 100 and a loss against a goal; two orders with the same date among the recent orders; heatmap inputs that differ only in `firstWeekday`, which the heatmap ignores because it always starts weeks on Monday; customer and category names with leading or trailing spaces and names made only of spaces; a campaign that is ongoing on its close date and closed the day after, in the `campaign-auto-close` subject; a customer whose orders are all cancelled; and two customers and two categories with equal amounts whose names sort differently under natural number ordering and plain character ordering. The `decimal-arithmetic` subject SHALL record the Swift results of the decimal operations that the formulas use: a division followed by rounding to ten decimal places for quotients such as `2 / 3`, `1 / 6` and `137 / 1290` and their negatives, for a quotient greater than one, a quotient below one tenth and quotients that lie exactly halfway between two values of ten decimal places, so that rounding to ten significant digits or rounding halves to even fails at least one case; the rounding of a percentage to two decimal places, and the rounding of positive and negative amounts to whole numbers with each rounding mode.

#### Scenario: Reviewing fixture coverage

- **WHEN** the fixture files are reviewed against the coverage list
- **THEN** each listed boundary is represented by at least one named case

#### Scenario: A quotient that distinguishes truncation from rounding

- **GIVEN** the `decimal-arithmetic` case that divides `2` by `3`
- **WHEN** the case is recorded from the Swift implementation
- **THEN** its expected value is `0.6666666667`, the quotient rounded to ten decimal places with halves rounded away from zero

#### Scenario: Quotients that distinguish the scale and the tie rule

- **WHEN** the `decimal-arithmetic` divisions are recorded from the Swift implementation
- **THEN** the expected values are those of the example

##### Example: quotients rounded to ten decimal places

| Dividend | Divisor | Expected | A wrong rule that this case catches |
| -------- | ------- | -------- | ----------------------------------- |
| 7 | 3 | 2.3333333333 | ten significant digits |
| 1 | 30 | 0.0333333333 | ten significant digits |
| 1 | 20000000000 | 0.0000000001 | halves to even |
| -1 | 20000000000 | -0.0000000001 | halves rounded up |
| 12345678905 | 100000000000 | 0.1234567891 | halves to even |

#### Scenario: Adding a small fraction to a large amount

- **GIVEN** the `decimal-arithmetic` case that adds `0.0001` to `999999999999`
- **WHEN** the case is recorded from the Swift implementation
- **THEN** its expected value is `999999999999.0001`



---

### Requirement: Fixtures express decimal values as canonical decimal strings

Every amount, rate and `Decimal` ratio in a fixture SHALL be a canonical decimal string, and every `Decimal` ratio SHALL be the value that the formula returns after its rounding to ten decimal places: plain notation with `.` as the decimal separator, a leading `-` for negative values, no exponent, no grouping separators, no trailing fractional zeros and no trailing decimal point, with zero and negative zero both written as `0`. Amounts that a quote derives from a foreign amount divided by an exchange rate, whose quotient may not terminate, SHALL be recorded rounded to four decimal places with halves rounded away from zero, and every implementation that is compared with them SHALL apply the same rounding before the comparison; the quoted price and the ratios SHALL be recorded as the formulas return them. A value that does not exist SHALL be JSON `null`. Display ratios that the formulas compute as floating-point numbers, including the length of the monthly goal bar, SHALL be recorded as JSON numbers and compared with a relative tolerance of `1e-12`; the monthly goal percentage that the overview shows SHALL be recorded as an integer. A canonical decimal string SHALL be read only by a parser that accepts an optional leading `-`, digits, and an optional `.` followed by digits over the whole string with at most 38 significant digits, and that reports a failure for any other input instead of returning the value of a leading part or a shortened value. Instants SHALL be integer milliseconds since the Unix epoch, converted from a `Date` by multiplying its seconds since the Unix epoch by 1000 and rounding down to the whole millisecond, so that converting a millisecond value to a `Date` and back returns the same value, and subjects that depend on the current time or a calendar SHALL carry `nowEpochMillis`, an IANA `timeZone` and the calendar `firstWeekday` in their input. The conversion SHALL produce identical output regardless of the process locale.

#### Scenario: Converting decimal values

- **WHEN** decimal values are converted to canonical strings
- **THEN** the output follows the canonical form

##### Example: canonical decimal strings

| Decimal value | Canonical string |
| ------------- | ---------------- |
| 100.00 | 100 |
| -0.50 | -0.5 |
| 0.000 | 0 |
| -0 | 0 |
| 1234567.891 | 1234567.891 |
| 0.0001 | 0.0001 |

#### Scenario: Locale does not affect the conversion

- **WHEN** the same decimal values are converted under the `en_US_POSIX`, `zh_Hant_TW` and `de_DE` locales
- **THEN** all three conversions produce byte-identical strings

#### Scenario: Reading a string that is not a canonical decimal

- **WHEN** the fixture reader parses `1,5`, `12abc`, `-`, `1e3`, ` 1`, an empty string or `123456789012345678901234567890.123456789`
- **THEN** each parse fails, and none of them returns a decimal value

#### Scenario: A millisecond value survives a round trip

- **GIVEN** 10,000 consecutive millisecond values starting at `1700000000000`
- **WHEN** each value is converted to a `Date` and back
- **THEN** every result equals the original value

#### Scenario: An amount converted with an exchange rate

- **GIVEN** a `quote-pricing` case whose exchange rate snapshot has the base `TWD` and a `JPY` rate of `4.75`
- **WHEN** the item price `1200` in `JPY` is converted to `TWD` and recorded
- **THEN** the expected item amount in `TWD` is `252.6316`

#### Scenario: A growth rate without a previous value

- **WHEN** a dashboard stats case has zero revenue in the previous month
- **THEN** its expected revenue delta is JSON `null`, while an order summary case with zero revenue keeps the margin `0` that the Swift implementation returns




---

### Requirement: Parity fixtures are recorded from the current Swift implementation

The repository SHALL keep one JSON fixture file per formula subject under `shared/fixtures/parity/`: `order-summary`, `fee-entry-resolution`, `quote-pricing`, `dashboard-stats`, `insights-stats`, `campaign-summary`, `customer-rows`, `revenue-attribution`, `campaign-auto-close` and `decimal-arithmetic`. Each file SHALL contain `formatVersion`, `subject` and a list of cases, each with a `name`, an `input` and an `expected` object. While a subject has a Swift implementation, its `expected` objects SHALL be produced by running that implementation in an explicitly enabled recording mode, and its inputs SHALL be built by literal constructors in the test code. The fixture file of a subject whose Swift implementation has been removed SHALL NOT be recorded again: its existing expected values SHALL change only as the requirement "A fixture outlives the Swift implementation of its subject" allows, and a case that is added to it or removed from it SHALL be edited directly in the file together with the recorded number of its cases. Names in fixture cases SHALL use ASCII letters, digits and spaces only, and no two names in a case SHALL differ only in letter case, so that the expected name order is the same under every locale. In `customer-rows` and in the category breakdown and the campaign profit ranking of `insights-stats`, items with equal amounts SHALL be ordered by name with the lookup name ordering, and by the Unicode scalar values of the names when that ordering finds them equal; each of these three results SHALL be covered by at least one case with equal amounts. Every amount, fee rate and exchange rate in the input of a case SHALL have at most five decimal places and at most twelve integer digits, so that the sums and products of such values stay far below 38 significant digits and exact arithmetic gives the same digits as Swift `Decimal`. Continuous integration SHALL never run in recording mode.

#### Scenario: Recording the fixtures

- **WHEN** the parity tests run with recording mode explicitly enabled
- **THEN** the fixture file of every subject that still has a Swift implementation is rewritten with the inputs from the test constructors and the outputs of that implementation, and the other fixture files stay unchanged

#### Scenario: Continuous integration runs the parity tests

- **WHEN** the parity tests run without recording mode enabled
- **THEN** no fixture file is written

#### Scenario: Name order in a fixture

- **WHEN** a `campaign-summary` case contains orders from the customers named `Item 10` and `Item 2`
- **THEN** its expected customer distribution places `Item 2` before `Item 10`, and the case contains no name outside ASCII letters, digits and spaces

#### Scenario: Two customers with the same total

- **GIVEN** a `customer-rows` case in which the customers `Bob` and `Amy` have the same total spent
- **WHEN** the case is compared
- **THEN** its expected rows place `Amy` before `Bob`, and every implementation that is compared with it returns the same order




---
