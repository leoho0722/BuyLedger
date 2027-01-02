## Purpose

定義 iOS 與共用模組計算帳本資料集 checksum 的共同規則：正規化序列化的格式、每個實體的鍵、排序、跳脫、逐筆雜湊、控制總額與照片檔案的兩種檢查，讓匯入與切換之前能以同一個數字判斷兩邊的資料是否相同，不符時能指出是哪幾筆。不涵蓋比對不符時的處置 (見 `legacy-store-import`、`primary-store-switch`)，也不涵蓋資料庫結構 (見 `shared-ledger-database`)。

## RENAMED Requirements

FROM: ### Requirement: Photo hashes are checked against files in a daily mode and recomputed in a verification mode
TO: ### Requirement: Photo files are checked by size or by a recomputed hash

## MODIFIED Requirements

### Requirement: Photo files are checked by size or by a recomputed hash

The computation SHALL offer two checks of the photo files. The size check SHALL use the recorded photo hashes and SHALL confirm that every referenced file exists with the recorded byte count. The content check SHALL read every referenced file and recompute its hash, and every comparison of both stores SHALL use it. In both checks a missing file, a size difference or, in the content check, a hash difference SHALL be reported as data corruption naming every affected order and hash, and neither the overall checksum nor the order checksum SHALL be produced, while the per-record hashes of the unaffected records SHALL still be reported.

#### Scenario: A damaged photo file

- **GIVEN** a referenced photo file whose bytes were changed outside the app while its size stayed the same
- **WHEN** the checksum is computed with the content check
- **THEN** the computation reports data corruption for that order and hash and produces no checksum

#### Scenario: Two missing photo files

- **GIVEN** 10 orders of which two refer to missing photo files
- **WHEN** the checksum is computed with the size check
- **THEN** the computation reports both orders with their hashes, produces no overall checksum, and still reports the hashes of the other eight orders
