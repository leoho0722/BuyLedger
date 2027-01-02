## Purpose

確保遷移期間同一個財務公式的 Swift 實作與 Kotlin 實作，對同一份輸入算出逐位相同的結果：以 Swift 現行實作錄製的 JSON fixture 為共同基準，兩端各自以它驗證。不涵蓋公式本身的業務定義 (見 `order-financial-formula`、`quote-pricing-formula`)，也不涵蓋資料庫內金額的存放 (見 `shared-ledger-database`)。

## ADDED Requirements

### Requirement: The Kotlin implementation is verified against the committed fixtures on every target

For every fixture subject, a Kotlin test in the module that implements the subject SHALL recompute every case from the committed `input` and SHALL compare every field with the committed `expected`, on both the Android host target and the `iosSimulatorArm64` target. `Decimal` fields, including the ratios that the formulas round to ten decimal places, SHALL be compared by exact equality of their canonical decimal strings, and the monthly goal percentage SHALL be compared as an exact integer. Display ratios recorded as JSON numbers SHALL be compared with a relative tolerance of at most `1e-12`. A failure SHALL name the subject, the case and the path of the first differing field. A formula that throws SHALL be reported with the subject, the case and the exception, and SHALL NOT stop the remaining cases of the subject. A subject whose fixture file contains no case SHALL fail. A fixture value that the Kotlin model cannot parse, such as an unknown enumeration value, SHALL fail the test instead of skipping the case.

#### Scenario: Every case is executed on both targets

- **GIVEN** the committed fixtures of the subjects assigned to a module contain a known total number of cases
- **WHEN** that module's Kotlin parity tests run on the Android host target and on the `iosSimulatorArm64` target
- **THEN** each target reports that same number of executed cases with zero failures

#### Scenario: A Kotlin formula diverges

- **GIVEN** the Kotlin order summary omits one cost component
- **WHEN** the Kotlin parity tests run
- **THEN** the `order-summary` test fails and names the first differing case and the `totalCost` field

#### Scenario: A display ratio differs in the last binary digit

- **GIVEN** a campaign summary case whose expected `receivedRatio` is `0.3333333333333333`
- **WHEN** the Kotlin implementation computes `0.33333333333333337`
- **THEN** the case passes because the relative difference is below `1e-12`

#### Scenario: An unknown enumeration value

- **GIVEN** a fixture case whose order status is a value that the Kotlin `OrderStatus` does not define
- **WHEN** the Kotlin parity tests run
- **THEN** the test for that subject fails and reports the subject, the case and the value

#### Scenario: A Kotlin formula throws

- **GIVEN** a Kotlin formula throws an exception for the first of two fixture cases, and its result for the second case differs from the fixture
- **WHEN** the Kotlin parity tests run
- **THEN** the test for that subject fails, names the first case with the exception, and also names the second case with its first differing field

#### Scenario: A fixture file without cases

- **WHEN** the Kotlin parity tests run against a fixture file whose list of cases is empty
- **THEN** the test for that subject fails and names the subject

### Requirement: Fixtures are embedded into the Kotlin test sources at build time

The shared Gradle build SHALL generate the Kotlin parity test data of each module from the fixture files in `shared/fixtures/parity/` that are assigned to that module, during the build, so that tests on every target read the same content without accessing repository paths at run time. The assignment of subjects to modules SHALL be declared in one place, every fixture file in that directory SHALL be assigned for verification to exactly one module, and a check in the shared build SHALL fail on a file that is assigned to no module or to more than one. The generation task SHALL declare the assigned fixture files as its input and SHALL run again whenever one of them changes. A generated source SHALL split the content of a fixture file into string constants that each stay below the limit of the JVM class file format, 65,535 bytes, and the text that the tests read SHALL equal the committed file.

#### Scenario: A fixture file changes

- **GIVEN** the parity tests have run once
- **WHEN** one fixture file is edited and the tests run again
- **THEN** the generation task of the module that owns the file runs again instead of being reported as up to date

#### Scenario: A fixture file larger than one string constant

- **GIVEN** `insights-stats.json` is larger than 65,535 bytes
- **WHEN** the module that owns it is compiled and its tests run on the Android host target
- **THEN** the compilation succeeds and the text that the tests read equals the committed file

#### Scenario: Nothing changed

- **WHEN** the parity tests run twice without any change under `shared/`
- **THEN** the generation task is reported as up to date on the second run

#### Scenario: A fixture file without a module

- **WHEN** a JSON file is added to `shared/fixtures/parity/` without an entry in the assignment
- **THEN** the shared build check fails and names the file

### Requirement: Kotlin decimal arithmetic follows one mode aligned with Swift Decimal

Shared Kotlin formulas SHALL add, subtract and multiply decimal values exactly, and SHALL divide only through the shared decimal arithmetic object in `:core-model`, whose functions state the scale and rounding that the formula layer defines: a margin or growth ratio SHALL be rounded to ten decimal places with halves rounded away from zero; a percentage SHALL be rounded to two decimal places with halves rounded away from zero before it becomes a rate; the monthly goal percentage SHALL be the profit multiplied by 100 and divided by the goal, truncated to a whole number; and a quotient that a formula rounds afterwards, such as the quoted price or an amount converted with an exchange rate, SHALL be computed to at least 50 significant digits truncated toward zero before that rounding. A quoted foreign amount SHALL be converted with one division by the exchange rate, or with one multiplication when the exchange rate snapshot is based on the source currency, SHALL NOT be multiplied by an inverse that was computed beforehand, and SHALL be the sum of the item price and the foreign domestic shipping where a fee uses that sum. A merged proportional fee whose two rates are equal, or of which only one side has a base amount other than zero, SHALL keep that rate unchanged. Every other weighted rate SHALL be such a truncated quotient, converted to a percentage and rounded once, and SHALL NOT pass through the ratio that is rounded to ten decimal places. Every value that the shared decimal arithmetic object returns SHALL carry no decimal mode, so that later additions and multiplications stay exact. A fee amount that is rounded to a whole number SHALL first be rounded to ten decimal places with halves rounded away from zero, as in the Swift implementation; an unrounded fee amount SHALL be kept as it is. Amounts SHALL be rounded to integers only through the shared rounding functions that correspond to the Swift `FeeRounding` cases and the quote price rounding, and the direction of each rounding for negative amounts SHALL be taken from the recorded `decimal-arithmetic` and `fee-entry-editing` cases. Formula code SHALL NOT construct its own decimal mode. Amounts, ratios and every value that is stored SHALL equal the recorded Swift results digit for digit.

#### Scenario: Searching for ad hoc decimal modes

- **WHEN** the `commonMain` sources of the `:domain` module are searched for `DecimalMode(`
- **THEN** no match is found outside the shared decimal arithmetic object in `:core-model`

#### Scenario: Rounding a negative amount

- **GIVEN** the `fee-entry-editing` fixture records the Swift result of rounding `-12.5` with each of the round up, round half up and round down options
- **WHEN** the Kotlin rounding functions round `-12.5` with the same options
- **THEN** each result equals the recorded Swift result

#### Scenario: A quotient that distinguishes truncation from rounding

- **GIVEN** the `decimal-arithmetic` case that divides `2` by `3` records `0.6666666667`
- **WHEN** the Kotlin ratio function divides `2` by `3`
- **THEN** the result is `0.6666666667`

#### Scenario: Merging two proportional fee entries

- **GIVEN** order A has a proportional fee of 5% on a base of 1000 and order B has the same fee at 3% on a base of 2000
- **WHEN** the Kotlin merge combines the two orders
- **THEN** the merged fee rate is `0.0367`, the value that the recorded Swift merge returns

#### Scenario: Merging two orders with the same rate

- **GIVEN** order A has a proportional fee of 3.666% on a base of 12,000 and order B has the same fee at 3.666% on a base of 8,000
- **WHEN** the Kotlin merge combines the two orders
- **THEN** the merged fee rate is `0.03666`, the value that the recorded Swift merge returns

#### Scenario: A quoted amount that is whole after the conversion

- **GIVEN** a quote of 475 JPY at a rate of 4.75 JPY per TWD, with a fee of 1% on the foreign card payment that is rounded down
- **WHEN** the Kotlin quote formula computes the fee
- **THEN** the fee is `1`, the value that the recorded Swift quote returns

#### Scenario: A quoted fee that is whole although the conversion does not terminate

- **GIVEN** a quote of 15708 JPY at a rate of 4.7124 JPY per TWD, with a fee of 1.5% on the foreign card payment that is rounded down
- **WHEN** the Kotlin quote formula computes the fee
- **THEN** the fee is `50`, the value that the recorded Swift quote returns

#### Scenario: A weighted rate that rounding twice would change

- **GIVEN** order A has a proportional fee of 3.66% on a base of 10,000,001 and order B has the same fee at 3.67% on a base of 9,999,999
- **WHEN** the Kotlin merge combines the two orders
- **THEN** the merged fee rate is `0.0366`, the value that the recorded Swift merge returns

#### Scenario: A quotient is used in a later multiplication

- **GIVEN** the Kotlin ratio function has divided `2` by `3`
- **WHEN** its result is multiplied by `123456789012.3456`
- **THEN** the product is `82304526012.34562630041152`

#### Scenario: Quotients that distinguish the scale and the tie rule

- **WHEN** the Kotlin ratio function computes the recorded `decimal-arithmetic` divisions `7 / 3`, `1 / 30`, `-1 / 20000000000` and `12345678905 / 100000000000`
- **THEN** the results are `2.3333333333`, `0.0333333333`, `-0.0000000001` and `0.1234567891`

### Requirement: Name ordering in shared formulas is supplied by the platform

Shared formulas that order items by name SHALL receive the ordering as an injected `NameCollator` and SHALL NOT embed a fixed ordering rule. The Kotlin tests on the Android host SHALL use a natural ordering for ASCII names that reproduces the order recorded in the fixtures: runs of digits compare by numeric value, letters compare without regard to case, and of two names that differ only in case the lowercase one comes first. The customer rows and the insights category breakdown SHALL order items by amount in descending order and SHALL order items with equal amounts by name through the injected `NameCollator`, falling back to the Unicode scalar values of the names when the collator returns zero, matching the Swift order recorded in the fixtures. The campaign profit ranking SHALL order campaigns with equal profit by name in the same way, falling back to the UTF-8 bytes of their identifiers. The scalar values SHALL be compared one code point at a time and SHALL NOT be compared as UTF-16 code units. Production implementations SHALL be provided by the platform source sets of the shared code: the iOS implementation SHALL call the same localized standard comparison as the current Swift implementation, SHALL NOT be written in Swift, and SHALL be the ordering that the parity tests use on the `iosSimulatorArm64` target.

#### Scenario: Ordering names with numbers

- **GIVEN** the customer names `Item 10` and `Item 2` in a campaign's customer distribution
- **WHEN** a shared formula orders them with the test collator
- **THEN** `Item 2` comes before `Item 10`, matching the recorded fixture

#### Scenario: Two names that differ only in case

- **WHEN** the test collator compares `item` with `Item`
- **THEN** `item` comes first

#### Scenario: Two customers with equal totals

- **GIVEN** the customers `Bob` and `Amy` with the same total spent
- **WHEN** the shared customer rows formula orders them with the test collator
- **THEN** `Amy` comes before `Bob`, matching the recorded `customer-rows` fixture

#### Scenario: Two campaigns with equal profit

- **GIVEN** the campaigns `Item 10` and `Item 2` with the same realized gross profit
- **WHEN** the shared campaign profit ranking orders them with the test collator
- **THEN** `Item 2` comes before `Item 10`, matching the recorded `insights-stats` fixture

#### Scenario: The production ordering on iOS

- **WHEN** the parity tests of `campaign-summary`, `customer-rows` and `insights-stats` run on the `iosSimulatorArm64` target with the iOS production collator
- **THEN** every name order equals the recorded fixture

#### Scenario: Names that only their code points distinguish

- **GIVEN** a collator that returns zero for the names U+FF21 and U+1F600
- **WHEN** a shared formula orders two items with equal amounts and these names
- **THEN** U+FF21 comes first, because its code point is smaller, although its UTF-16 code unit is larger than the first code unit of U+1F600

#### Scenario: Searching for a fixed ordering rule

- **WHEN** the `commonMain` sources of the `:domain` module are searched for calls that sort by name
- **THEN** every such call takes its comparison from a `NameCollator` parameter

### Requirement: Shared formulas compare names by canonical equivalence

Shared formulas and value transformations SHALL treat two names as the same name exactly when they are canonically equivalent in Unicode, as the Swift implementation does when it compares strings or uses them as dictionary keys. Equivalence SHALL be decided by the normalization function of the platform, so a character that the platform's own Unicode data does not decompose is compared as it is. Grouping by customer or category, aligning fee entries by name, matching payment methods and reconciliation statuses, renaming and campaign removal SHALL all use this comparison through one shared function. The names in the results SHALL keep the form in which they were given, and a group SHALL take the form of its first member.

#### Scenario: A customer name in composed and decomposed form

- **GIVEN** two orders whose customer names are the same character, written as U+304C in one and as U+304B followed by U+3099 in the other
- **WHEN** the shared customer rows formula aggregates them on either target
- **THEN** it returns one row that counts both orders and shows the name in the form of the first order

#### Scenario: A Korean syllable in three forms

- **WHEN** the shared function compares the names U+AC01, U+AC00 followed by U+11A8, and U+1100 followed by U+1161 and U+11A8 on either target
- **THEN** all three are the same name

#### Scenario: Merging fee entries whose names differ only in form

- **GIVEN** two orders that each have a fee entry with the same name, one in composed and one in decomposed form
- **WHEN** the orders are merged
- **THEN** the result has one entry for that name

### Requirement: Order mutation and fee editing rules have recorded fixtures

The repository SHALL keep two further fixture subjects, `order-mutation` and `fee-entry-editing`, recorded from and verified against the current Swift implementation under the same rules as the other subjects. `order-mutation` SHALL cover order merging with the same payment method, with one cardless side and with two cardless sides; fee entries with the same and with different names; a merged proportional fee whose weighted rate is rounded, including one whose rate would change if the quotient were first rounded to ten decimal places; a merged proportional fee that keeps its rate because both rates are equal or only one side has a base amount; the union of campaigns and categories; the four ways of merging notes, where after trimming both notes, only the primary note, only the secondary note or neither is non-empty; the order of the merged photos; partial rebuilding; every renaming operation; campaign removal; and payment method flags, including a reconciliation status with leading and trailing spaces. Notes in its cases SHALL include leading and trailing spaces, tabs, line feeds and the ideographic space U+3000, and a note made only of such characters. `fee-entry-editing` SHALL cover combining fee entries, replacing a value from a percentage whose third decimal digit is 5 for both signs, clamping to the valid range, and rounding a negative amount with every rounding option. Inputs that the Swift implementation receives as a clock value or a closure SHALL be expressed as data in the fixture input. Shared Kotlin code SHALL remove leading and trailing whitespace only through one shared function whose character set equals the members of `CharacterSet.whitespacesAndNewlines` on iOS, and a test on the iOS target SHALL compare the two sets for every UTF-16 code unit.

#### Scenario: Recording the merge of two cardless orders

- **GIVEN** two orders whose payment methods are both listed in the case's `cardlessPaymentMethods`
- **WHEN** the `order-mutation` subject is recorded from the Swift implementation
- **THEN** the case input carries `nowEpochMillis` and `cardlessPaymentMethods`, and the expected output is the merged order that the Swift merge returns

#### Scenario: Merging notes from both orders

- **GIVEN** the primary order's note is a space, `first` and a tab, and the secondary order's note is a line feed, `second` and a space
- **WHEN** the orders are merged
- **THEN** the merged note is `first`, a line feed, `----------`, a line feed and `second`

#### Scenario: The Swift merge rule changes without re-recording

- **GIVEN** the Swift merge rule for fee entries with the same name is altered
- **WHEN** the Swift parity tests run in comparison mode
- **THEN** the `order-mutation` test fails
