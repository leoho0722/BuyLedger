## Purpose

定義 iOS 與共用模組計算帳本資料集 checksum 的共同規則：正規化序列化的格式、每個實體的鍵、排序、跳脫、逐筆雜湊、控制總額與照片的兩種模式，讓匯入驗證、影子期比對與切換後的反向寫回都能以同一個數字判斷兩邊的資料是否相同，不符時能指出是哪幾筆。不涵蓋比對不符時的處置 (見 `shadow-dual-write`、`legacy-store-import`)，也不涵蓋資料庫結構 (見 `shared-ledger-database`)。

## ADDED Requirements

### Requirement: The dataset checksum is the SHA-256 of a canonical serialization

The dataset checksum SHALL be the lowercase hexadecimal SHA-256 of a UTF-8 JSON Lines serialization in which every line is one record whose keys are exactly those listed for its entity in the entity key table, in that order, with no insignificant whitespace, and every line, including the last one, ends with U+000A. Records SHALL be emitted by entity in a fixed order: categories, payment methods, order sources, reconciliation statuses, fee items, campaigns, campaign reminder links, orders. Within an entity, orders and campaigns SHALL be ordered by identifier, reference data by the UTF-8 bytes of the name, and campaign reminder links by campaign identifier, then event identifier, then reminder timestamp. Lists inside a record SHALL keep their stored order. Monetary values SHALL be canonical decimal strings, instants integer epoch milliseconds rounded down to a whole millisecond, absent optional values `null`, and photos their SHA-256 hashes. Strings SHALL escape only `"`, `\` and the characters U+0000 to U+001F, the latter as `\u` followed by four lowercase hexadecimal digits, and SHALL write every other character, including `/` and non-ASCII characters, as UTF-8. Cached currency metadata SHALL NOT be part of the dataset, and neither SHALL the identifiers of order items, because the SwiftData store does not keep them and generates new ones on every read.

#### Scenario: A field value changes

- **GIVEN** a dataset and its checksum
- **WHEN** the charged amount of one order changes from `100` to `100.5`
- **THEN** the overall checksum and the order entity checksum change, and every other entity checksum stays the same

#### Scenario: Records are stored in a different physical order

- **WHEN** the same records are inserted in a different order
- **THEN** the serialization and the checksum are identical

#### Scenario: A note with a tab and a slash

- **GIVEN** an order whose notes are `a/b` followed by a tab character and `c`
- **WHEN** the order line is serialized
- **THEN** the notes value is written as `"a/b\u0009c"`

##### Example: entity key table

| Entity | Keys in order |
| ------ | ------------- |
| category | `name` |
| paymentMethod | `name`, `isCardless`, `isBankTransfer` |
| orderSource | `name`, `fees` (each `feeItemName`, `value`), `acceptedPaymentMethods` (each `paymentMethodName`, `fees`) |
| reconciliationStatus | `name` |
| feeItem | `name`, `calculation`, `rateBase`, `rounding`, `defaultValue`, `appliesToNewOrders` |
| campaign | `id`, `name`, `openDate`, `closeDate`, `status`, `settledDate`, `notes` |
| campaignReminderLink | `campaignId`, `eventIdentifier`, `reminderTimestamp` |
| order | `id`, `customerName`, `customerInitials`, `customerTier`, `status`, `currency`, `date`, `items` (each `name`, `quantity`, `unitPrice`), `itemCost`, `domesticShipping`, `internationalShipping`, `foreignDomesticShipping`, `chargedAmount`, `cardlessDeductionAmount`, `cardlessSupplementAmount`, `orderSource`, `categories`, `paymentMethod`, `notes`, `reconciliationStatus`, `campaignNames`, `paymentReceiptStatus`, `photos`, `mergedSourceIds`, `feeEntries` (each `name`, `calculation`, `rateBase`, `rounding`, `value`, `origin`) |

### Requirement: The checksum computation reports per-record hashes and control totals

Besides the overall checksum, the computation SHALL report the record count and checksum of each entity, the SHA-256 of every serialized line without its line terminator together with its entity and key, and for each currency the number of orders and the sums of the charged amount and the item cost. Control totals SHALL NOT be part of the checksum.

#### Scenario: Locating a differing order

- **GIVEN** two datasets that differ only in the notes of order `A0002`
- **WHEN** both computations are compared line by line
- **THEN** only the line hash of order `A0002` differs, and the control totals are equal

### Requirement: Photo hashes are checked against files in a daily mode and recomputed in a verification mode

In the daily mode, the computation SHALL use the recorded photo hashes and SHALL confirm that every referenced file exists with the recorded byte count. In the verification mode, it SHALL read every referenced file and recompute its hash. In both modes a missing file, a size difference or, in the verification mode, a hash difference SHALL be reported as data corruption naming every affected order and hash, and neither the overall checksum nor the order checksum SHALL be produced, while the per-record hashes of the unaffected records SHALL still be reported.

#### Scenario: A damaged photo file

- **GIVEN** a referenced photo file whose bytes were changed outside the app while its size stayed the same
- **WHEN** the checksum is computed in the verification mode
- **THEN** the computation reports data corruption for that order and hash and produces no checksum

#### Scenario: Two missing photo files

- **GIVEN** 10 orders of which two refer to missing photo files
- **WHEN** the checksum is computed in the daily mode
- **THEN** the computation reports both orders with their hashes, produces no overall checksum, and still reports the hashes of the other eight orders

### Requirement: Serialized keys match the stored attributes

Each implementation SHALL have a guard test that fails when the set of keys it serializes for an entity differs from the stored attributes of that entity, including the attributes of embedded values, so that an attribute added to the store without being added to the serialization fails the build. Attributes left out on purpose SHALL be listed in the guard test with the reason.

#### Scenario: An attribute is added to the order record

- **WHEN** a stored attribute is added to the SwiftData order record without a matching key in the serialization
- **THEN** the Swift guard test fails and names the attribute

### Requirement: Every implementation reproduces the golden vectors

The repository SHALL keep golden vectors under `shared/fixtures/dataset/`, each with an input dataset, its full serialization, its checksum, its line hashes and its control totals. Every implementation of the dataset checksum, in Kotlin and in Swift, SHALL produce exactly the recorded output for every vector, and a change to the serialization rules SHALL update the vectors and all implementations in the same pull request.

#### Scenario: The Kotlin implementation on both targets

- **WHEN** the Kotlin checksum tests run on the Android host target and on the `iosSimulatorArm64` target
- **THEN** every golden vector produces the recorded serialization byte for byte and the recorded checksum

#### Scenario: The Swift implementation

- **WHEN** the Swift checksum tests run on the iOS simulator
- **THEN** every golden vector produces the recorded serialization byte for byte, the recorded checksum and the recorded line hashes

#### Scenario: A vector containing non-ASCII text

- **GIVEN** a vector with a customer name and a category name in Traditional Chinese
- **WHEN** the checksum is computed
- **THEN** the serialization encodes the names as UTF-8 without escaping and the checksum matches the recorded value
