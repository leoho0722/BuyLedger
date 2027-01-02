## MODIFIED Requirements

### Requirement: A whole-order save is checked against the content it was based on

Every operation that stores the whole content of an existing order SHALL take the content that the caller read before editing as its base, and SHALL compare that base with the stored order inside the transaction that performs the write. It SHALL write only when both are equal. The comparison SHALL cover every stored field except the photos, and SHALL ignore the letter case of item identifiers. Two dates SHALL be equal only when they are the same instant. An operation that also replaces the photos of the order SHALL take the hashes of the photos that the caller read, in their stored order, and SHALL write only when they equal the hashes stored for the order. An operation that leaves the photos unchanged SHALL NOT compare them.

When the base or the photo hashes differ, or when the order no longer exists, the operation SHALL change no row and no stored photo and SHALL return a conflict that carries the current order, and its current photo references when the operation replaces the photos, or no order when it was deleted. The staged photo files SHALL stay in place for the caller to remove. A merge SHALL first check the identifier of the new order and SHALL then compare every source order with the content that the merge was calculated from; when any source differs or no longer exists, it SHALL write nothing and SHALL return the current content of the sources that still exist. No operation SHALL insert an order through a save, and no operation SHALL store the whole content of an existing order without a base.

#### Scenario: Saving with an outdated base

- **GIVEN** an order `A0001` that was read with the category `Snacks`, after which the category was renamed to `Food`
- **WHEN** `A0001` is saved with new notes and the content read earlier as its base
- **THEN** the save returns a conflict that carries `A0001` with the category `Food`, and the stored order keeps its notes

#### Scenario: Saving an order that was deleted

- **GIVEN** an order `A0001` that was read and then removed
- **WHEN** `A0001` is saved with the content read earlier as its base
- **THEN** the save returns a conflict without a current order, and no order `A0001` exists

#### Scenario: A merge source changed

- **GIVEN** a merge calculated from the orders `A0001` and `A0002`, after which the charged amount of `A0002` changed
- **WHEN** the merge is saved
- **THEN** the merge returns the current `A0001` and `A0002`, no merged order exists, and both sources keep their status

#### Scenario: A rejected save with a new photo

- **GIVEN** an order with one stored photo, an outdated base and a staged photo file
- **WHEN** the order is saved with the staged photo
- **THEN** the save returns a conflict, the stored photo is unchanged, and the staged file still exists

#### Scenario: Only the photos changed elsewhere

- **GIVEN** an order whose photo `P1` was read and then replaced by `P2`, while every other field is unchanged
- **WHEN** the order is saved with a new photo and the hash of `P1` as the photos that the caller read
- **THEN** the save returns a conflict that carries the reference of `P2`, and `P2` is still stored

#### Scenario: Saving without touching the photos

- **GIVEN** the same order after `P1` was replaced by `P2`
- **WHEN** the notes of the order are saved without replacing the photos
- **THEN** the save succeeds, and `P2` is still stored

### Requirement: Every change of the ledger content advances one change sequence

The shared database SHALL provide one change sequence that only increases and that says nothing about what changed. It SHALL advance after a ledger write has changed the database and has been handed to the write-back, after the ledger was imported or cleared, and after the database was opened, created, closed or moved aside. A write that changed nothing, that is, one that inserted, rewrote and deleted no row, SHALL NOT advance it, and neither SHALL statistics, migration records or cached currency metadata; rewriting a row with the same content counts as a change. Every reader of the ledger SHALL use this one sequence to decide whether its content is current.

#### Scenario: A write that changes the ledger

- **GIVEN** a reader that observes the change sequence
- **WHEN** a campaign is renamed
- **THEN** the sequence increases by 1, and the write-back of the rename has been queued when the reader is told

#### Scenario: A write that is rejected

- **WHEN** an order is saved with an outdated base, or a new order uses an existing identifier
- **THEN** the change sequence stays the same

#### Scenario: A write that changes nothing

- **WHEN** a fee item that does not exist is removed, or a category that already exists is added
- **THEN** the write succeeds, the change sequence stays the same, and nothing is written back

#### Scenario: Recording statistics

- **WHEN** the number of write-backs is recorded in the migration state
- **THEN** the change sequence stays the same

#### Scenario: Importing the ledger

- **WHEN** an import commits
- **THEN** the change sequence increases, and a reader that reads afterwards receives the imported orders

### Requirement: Readers of a query share one source that reads again after changes

For every ledger query that a shared store observes, the shared module SHALL provide one source. All subscribers of a source SHALL receive the result of the same read, and a subscriber that joins while others are subscribed SHALL receive the latest result immediately, except that a fetch failure from before it joined SHALL NOT be delivered to it: the source SHALL read again instead, and the subscriber SHALL receive that result. A subscriber that is still handling a result when further reads finish SHALL then receive only the newest of their results, whether it is content or a failure, so that outdated results do not pile up. The source SHALL read again after the change sequence advanced and when a retry is requested; changes that arrive during a read SHALL lead to one further read. Each result SHALL carry the change sequence from before its read. A read that fails, also with an unexpected exception, SHALL deliver a fetch failure and SHALL NOT end the source. When the app returns to the foreground and its data can be used, every source whose latest read failed, completely or for some of the lookup kinds, SHALL read once more; the other sources SHALL NOT read. When the last subscriber leaves, the source SHALL stop reading and SHALL drop its result, so that the next subscriber never receives outdated content.

#### Scenario: Two subscribers

- **GIVEN** two subscribers of the order query
- **WHEN** an order is created
- **THEN** the orders are read once and both subscribers receive the new order

#### Scenario: Several changes during one read

- **GIVEN** a read of the orders in progress
- **WHEN** three orders are created before it returns
- **THEN** one further read runs, and its result contains the three orders

#### Scenario: A read fails unexpectedly

- **GIVEN** a source whose read raises an unexpected exception once
- **WHEN** a subscriber receives the failure and requests a retry
- **THEN** the source reads again and delivers the orders

#### Scenario: Joining after a failed read

- **GIVEN** a source with one subscriber whose latest read failed
- **WHEN** another subscriber joins
- **THEN** the orders are read once more, and the first result of the new subscriber is the result of that read

#### Scenario: Subscribing again later

- **GIVEN** a source whose only subscriber left, after which an order was created
- **WHEN** a new subscriber arrives
- **THEN** its first result contains the new order

#### Scenario: A subscriber that cannot keep up

- **GIVEN** a subscriber that is still handling its first result
- **WHEN** a read delivers the order A1, the following read fails, and the subscriber then continues
- **THEN** it receives only the failure, and a requested retry delivers the current orders

#### Scenario: Returning to the foreground after a failed read

- **GIVEN** a screen that keeps showing its previous orders because the read after a change failed
- **WHEN** the app returns to the foreground
- **THEN** the orders are read once more and the screen shows the changed order, and returning to the foreground again reads nothing

### Requirement: Campaigns and lookup items are written on top of the content the caller saw

Saving or renaming a campaign, and updating a fee item, an order source or a payment method, SHALL take the content that the caller read before the change as its base, and SHALL compare that base with the stored content in the same transaction as the write. It SHALL write only when both are equal. Two dates SHALL be equal only when they are the same instant. When the stored content differs, or when the record no longer exists, the operation SHALL change no row, SHALL NOT create a record, and SHALL return a conflict that carries the current record, or no record when it was deleted. A new campaign SHALL be written without a base, and SHALL be refused with a conflict when its identifier is already used. Renaming a category or a reconciliation status SHALL return a conflict in the same way when the original name no longer exists.

Renaming or removing a campaign SHALL rewrite the orders that hold the name stored in the database, and SHALL NOT use a name supplied by the caller. Removing a campaign that no longer exists SHALL succeed without changing any row. A conflict that meets the automatic closing of a campaign SHALL be skipped without a message, and the campaign SHALL be evaluated again only at the next time that `campaign-management` defines.

#### Scenario: Saving a campaign that was closed automatically

- **GIVEN** a campaign that was read as ongoing and was closed automatically afterwards
- **WHEN** the campaign is saved with new notes and the content read earlier as its base
- **THEN** the save returns a conflict that carries the closed campaign, and the stored campaign keeps its closed status and its notes

#### Scenario: Removing a campaign that was renamed

- **GIVEN** the campaign `Spring` was renamed to `Summer`, and its orders hold the name `Summer`
- **WHEN** a screen that still shows `Spring` removes the campaign
- **THEN** the campaign no longer exists, and no order holds the name `Summer`

#### Scenario: Updating a fee item that was removed

- **GIVEN** a fee item `Shipping` that was read and then removed
- **WHEN** `Shipping` is updated with the content read earlier as its base
- **THEN** the update returns a conflict without a current record, and no fee item is created

#### Scenario: Renaming a category that was renamed elsewhere

- **GIVEN** the category `Snacks` was renamed to `Food` after the caller read it
- **WHEN** the caller renames `Snacks` to `Sweets`
- **THEN** the rename returns a conflict, and the categories contain `Food` and not `Sweets`

#### Scenario: Automatic closing meets a newer change

- **WHEN** a campaign is edited after the campaign list read it and before its automatic closing is written
- **THEN** the closing writes nothing and shows no message, and the edited campaign stays ongoing until the closing is evaluated after the next launch or on the next day
