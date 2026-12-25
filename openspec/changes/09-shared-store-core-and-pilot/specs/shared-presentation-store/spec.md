## Purpose

定義共用表現層 Store 的行為規則、給 Swift 的外觀類別與宿主、Store 的壽命、輸入文字與焦點的分界、測試方式，以及 Phase 4 期間 Kotlin Store 與 TCA 共存的方式。不涵蓋 Swift 與 Kotlin 之間的型別互通細節 (見 `swift-export-interop`)、資料變更序號與共用查詢 (見 `shared-ledger-database`)，也不涵蓋畫面的設計系統 (見 `leokit-adoption`)。

## ADDED Requirements

### Requirement: A shared store processes intents in order and owns its side effects

A shared store SHALL hold the state of one screen and SHALL process intents one at a time, in the order received, on the main thread. Sending an intent from the main thread SHALL run the reducer synchronously, so that the current state reflects the intent when the outermost send call returns. An intent that is sent while another one is processed SHALL be queued and SHALL be processed before the outermost send call returns. The reducer SHALL be a pure function that returns the new state, the side effects to start or cancel and the outputs to emit; it SHALL receive its dependencies through injection and SHALL NOT read global state. The initial state SHALL be computed synchronously when the store is created.

For each intent the store SHALL publish the new state first, then the outputs, and SHALL then cancel and start side effects. A side effect SHALL NOT begin before the send call that started it has returned, even when it has nothing to wait for, and SHALL report its results as intents. A side effect started with a key that cancels in-flight work SHALL cancel every running effect with the same key without waiting for it to end. An intent that a cancelled effect reports SHALL be discarded.

#### Scenario: Reading the state right after sending

- **WHEN** an intent that changes the search text is sent from the main thread
- **THEN** reading the current state immediately after the send call returns the new search text

#### Scenario: An intent sent while another is processed

- **GIVEN** a state observer that sends a second intent when it sees the result of the first
- **WHEN** the first intent is sent
- **THEN** the reducer handles the second intent after the first has been completed, and the state reflects both when the first send call returns

#### Scenario: A side effect without anything to wait for

- **WHEN** an intent starts a side effect that reports a result immediately
- **THEN** the state after the send call reflects only the sent intent, and the reported intent is processed afterwards

#### Scenario: Restarting a keyed effect

- **GIVEN** a running effect with the key `load`
- **WHEN** a new effect with the key `load` is started that cancels in-flight work
- **THEN** the first effect is cancelled, and only the second one reports an intent

#### Scenario: A cancelled effect still receives a value

- **GIVEN** an effect that was cancelled while it waited for a read that cannot be cancelled
- **WHEN** the read returns a value and the effect reports it
- **THEN** the reducer does not receive the intent

### Requirement: A side effect that writes data finishes after its store is closed

A side effect that writes data SHALL be marked as such, and the intent that requests the write SHALL start it directly. It SHALL run to its end when its store is closed, when effects with the same key are cancelled or started, and when the store is closed immediately after the send call; it SHALL NOT be possible to cancel it. It SHALL report whether it succeeded or failed, and an unexpected exception SHALL count as a failure. While the store is open, the store SHALL process the intent that the effect reports. After the store was closed, a success SHALL reach other screens through the changed data only, and a failure SHALL be handed to the fault reporter with its kind and without user data. The app SHALL be able to wait until all of these effects have ended, including the ones that their results start. A host SHALL close a store that is writing only after it has taken the output of the finished write, unless the user leaves the screen earlier.

#### Scenario: Leaving immediately after saving

- **WHEN** an intent that saves an order is sent and the store is closed before control returns to the main loop
- **THEN** the order is stored, and the closed store processes no further intent

#### Scenario: The write fails after the store was closed

- **GIVEN** a closed store whose write is still running
- **WHEN** the write fails
- **THEN** the fault reporter receives one late write failure that contains the kind of the failure and no name, note or amount

#### Scenario: An effect with the same key is started

- **GIVEN** a running write with the key `save`
- **WHEN** another effect with the key `save` is started that cancels in-flight work
- **THEN** the write still finishes and reports its result

#### Scenario: Waiting for pending writes

- **GIVEN** a running write whose result starts a second write
- **WHEN** the app waits for the pending writes
- **THEN** the wait ends after the second write has finished

### Requirement: A closed shared store keeps its last state and does no further work

Closing a store SHALL cancel its side effects, except the ones that write data, and SHALL discard the outputs that have not been taken. After closing, sending an intent SHALL have no effect and SHALL NOT count as an error, the current state SHALL stay the last state, taking outputs SHALL return none, and the streams of the store SHALL NOT emit a new value and SHALL NOT be expected to end. Closing a store again SHALL have no effect. When a store is closed while an intent is processed, that intent and the ones that were queued before closing SHALL still be processed before the outermost send call returns; their outputs SHALL be discarded and their side effects SHALL NOT start, except the ones that write data.

#### Scenario: Closing a store with a running effect

- **WHEN** a store with a running load effect is closed
- **THEN** the effect is cancelled and no further state or output is emitted

#### Scenario: Sending after closing

- **GIVEN** a closed store
- **WHEN** an intent is sent
- **THEN** the reducer does not run, no fault is reported, and the current state is still the last state before closing

#### Scenario: Closing while an intent is processed

- **GIVEN** a state observer that closes the store when it sees a new state
- **WHEN** an intent is sent that emits an output, starts a load effect and starts a write
- **THEN** the output is discarded, the load effect does not start, and the write finishes

#### Scenario: A save is queued when the store is closed

- **GIVEN** a state observer that sends an intent that saves an order and then closes the store when it sees a new state
- **WHEN** an intent is sent that changes the state
- **THEN** the order is stored, and an intent that is sent afterwards has no effect

### Requirement: A shared store reports programming errors and keeps the screen usable

A store SHALL report a fault through an injected reporter when it is called from another thread than the main thread, when its reducer raises an exception, when a side effect ends with an exception that it did not handle, when a write fails after the store was closed, and when reading data for the screen fails. The app SHALL record every fault without exception messages, names, notes or amounts, and SHALL stop in Debug builds, except for a write that failed after its store was closed and for a failed read, because neither is a programming error.

After a fault, the screen SHALL stay usable. A send or close call from another thread SHALL be carried out on the main thread, and a take call from another thread SHALL return no outputs and SHALL keep them. A reducer exception SHALL leave the state unchanged, and the store SHALL process the next intent. A side effect that fails unexpectedly SHALL make the store process the failure intent that the effect declares, if any, and SHALL NOT affect other effects. A cancellation exception SHALL end an effect silently only when the effect itself was cancelled; otherwise it SHALL count as a failure.

#### Scenario: Sending from another thread

- **GIVEN** a reporter that only records
- **WHEN** an intent is sent from a background thread
- **THEN** one fault is recorded, and the intent is processed on the main thread

#### Scenario: Taking outputs from another thread

- **GIVEN** a reporter that only records and one waiting output
- **WHEN** outputs are taken from a background thread and then from the main thread
- **THEN** the first call returns none and records one fault, and the second call returns the output

#### Scenario: A reducer raises an exception

- **GIVEN** a reducer that raises an exception for one intent
- **WHEN** that intent and another one are sent
- **THEN** one fault is recorded, and the state reflects only the second intent

#### Scenario: A side effect fails unexpectedly

- **GIVEN** a loading state and a running load effect that declares a load failed intent
- **WHEN** the effect raises an unexpected exception
- **THEN** one fault is recorded, the store processes the load failed intent, and other effects keep running

#### Scenario: A timeout inside a side effect

- **GIVEN** a side effect that is not cancelled
- **WHEN** a time limit inside it raises a cancellation exception that it does not handle
- **THEN** the store treats it as a failure and processes the declared failure intent

### Requirement: Store outputs are kept until they are taken

An output that a shared store emits for its parent SHALL be kept in order until the host takes it, and taking SHALL return each output exactly once. The store SHALL signal waiting outputs through a value that a new observer receives immediately, and several outputs of one intent MAY be signalled once. The host SHALL take the outputs that are waiting before it closes the store, and an output taken at that moment SHALL lead to the same parent action as one that was taken while the screen was shown. When handling one output removes the element, the outputs after it SHALL reach the parent in the same way as outputs that were still waiting.

#### Scenario: An output emitted while the screen is covered

- **GIVEN** a host that has stopped observing because its screen is covered by another one
- **WHEN** the store emits an output and the host observes again
- **THEN** the parent receives the output exactly once

#### Scenario: Two outputs of one intent

- **WHEN** one intent emits a saved output and then a close output
- **THEN** the parent receives both in that order, each exactly once

#### Scenario: An output emitted right before the element is removed

- **GIVEN** an output that the host has not taken yet
- **WHEN** the element of the store is removed from the parent's state
- **THEN** the parent receives the output once as one of its own actions, and the store is closed afterwards

#### Scenario: The first output removes the element

- **GIVEN** two waiting outputs, the first of which makes the parent remove the element
- **WHEN** the outputs are delivered
- **THEN** the parent receives both in that order, each exactly once, and nothing is sent to the removed element

### Requirement: Swift reaches a shared store only through a non-generic facade

For each feature the shared module SHALL offer Swift one facade without generic parameters, which provides a stream of states, a signal for waiting outputs, the current state, sending an intent, taking the outputs and closing. Swift SHALL obtain a facade from a member of the shared environment. The state SHALL contain only values that Swift Export carries, with amounts as canonical decimal strings and dates as milliseconds. An intent that only side effects report, or that starts the store, SHALL NOT be visible to Swift. The store SHALL be created with its dependencies and receive its first intent in shared code that every platform uses, and the facade SHALL only wrap it.

On iOS one host per store SHALL turn the current state into a Swift value type of that feature. It SHALL treat an element of the state stream only as a signal and SHALL read the current state before it maps, because the element can be older than a state that was mapped after a send call. It SHALL NOT map the same state object twice and SHALL NOT assign a mapped value that equals the current one. A send call on the host SHALL return with the mapped value already updated, and an input binding SHALL read the current value of the host rather than a copy from the last time the view was built. Views, previews and snapshot tests SHALL depend only on that value type and a send closure.

#### Scenario: Reading a binding after writing it

- **WHEN** a text field writes `abc` through a binding of the host and reads the binding back immediately
- **THEN** it reads `abc`

#### Scenario: An outdated state element arrives

- **GIVEN** a host that sent two text changes and mapped the state after the second one
- **WHEN** the state element that belongs to the first change arrives
- **THEN** the text of the second change stays

#### Scenario: The same state is delivered again

- **WHEN** the state stream delivers the state that the send call has already mapped
- **THEN** the state is not mapped a second time

#### Scenario: A state that maps to an equal value

- **WHEN** the store emits a new state that maps to a value equal to the current one
- **THEN** the host assigns nothing, and the views are not updated

#### Scenario: Previewing a screen

- **WHEN** the preview or the snapshot test of the customers screen is built
- **THEN** it uses a fixed value and a send closure, and creates neither a shared store nor a database

### Requirement: A malformed amount is never treated as zero

When Swift maps a state that contains an amount, a rate or a ratio that is not a canonical decimal string, it SHALL show the empty value symbol `—` for that value, SHALL make the field that edits it read-only, SHALL prevent the form that contains it from being saved, and SHALL record a fault that names the field without its content.

#### Scenario: A malformed amount in a row

- **GIVEN** a state whose row has the total `1,5`
- **WHEN** the row is shown
- **THEN** it shows `—` instead of an amount, and one recorded fault names the field and does not contain `1,5`

#### Scenario: A malformed amount in a form

- **GIVEN** a form state whose charged amount is `abc`
- **WHEN** the form is shown
- **THEN** the charged amount cannot be edited, and the form cannot be saved

### Requirement: A shared store lives as long as the element that presents it

A shared store SHALL be created only when the element that presents its screen, which is a navigation element, a resident tab or a presented item, is actually placed in the parent's state, and that element SHALL hold it. When a state update removes or replaces the element, the store SHALL be closed exactly once because of that update, whichever feature removed the element, and SHALL NOT depend on when views or retained copies of the state are released. Observing its state and outputs SHALL start and stop with the visibility of the screen without closing the store. A screen that is still shown during its exit animation SHALL keep its last content. Two views of one element SHALL use the same host, and the parent SHALL receive each output once.

#### Scenario: Switching tabs and back

- **GIVEN** the customers screen is open on the More tab
- **WHEN** the user switches to the Orders tab and back to the More tab
- **THEN** the customers screen shows the same store, which has not been closed

#### Scenario: Selecting the tool that is already open

- **GIVEN** the customers screen is open on the More tab
- **WHEN** the user selects the customers tool again
- **THEN** no new store is created, and the existing store has not been closed

#### Scenario: Popping the customers screen

- **WHEN** the customers screen is popped from the More stack
- **THEN** its store is closed exactly once, and the screen keeps its content until the exit animation ends

#### Scenario: Replacing a presented item without dismissing it

- **GIVEN** a presented item with store A
- **WHEN** the parent replaces it with another item with store B in one state update
- **THEN** store A is closed exactly once, and store B is open

#### Scenario: An ancestor removes the element before its screen appears

- **GIVEN** an element with a shared store on the navigation stack of a feature, whose screen has not appeared
- **WHEN** an ancestor of that feature clears the stack
- **THEN** the store is closed exactly once

#### Scenario: Two views of one element

- **GIVEN** two views that show the same element
- **WHEN** the store emits one output
- **THEN** the parent receives it once, and both views show the same state

### Requirement: Resident shared stores exist only while the ledger is ready

A shared store of a resident tab SHALL be created when the launch gate becomes ready and SHALL NOT exist in any other state of the gate, because the shared database is not open before that. Receiving ready again SHALL NOT replace the store, and when the gate leaves ready the store SHALL be closed exactly once. Once the gate is ready, no migration request SHALL make it leave ready during the same launch, so that no open screen loses its database.

#### Scenario: The gate is not ready yet

- **GIVEN** a launch that is still preparing the ledger
- **WHEN** the root state is created
- **THEN** no resident store exists

#### Scenario: The gate becomes ready twice

- **WHEN** the launch gate becomes ready and ready is received a second time
- **THEN** each resident store has been created once and is still open

#### Scenario: Migration requests after the launch

- **GIVEN** a launch whose gate is ready
- **WHEN** a recheck, a comparison, a second preparation and an action of a blocking screen are requested one after the other
- **THEN** the gate stays ready

### Requirement: A shared store covers one screen

Each shared store SHALL correspond to one screen. A TCA child feature without a screen of its own SHALL be merged into the reducer of the screen that owns it. Navigation paths and presented items SHALL be owned by the platform coordinators, whose role the TCA parent has during Phase 4, and a TCA feature whose only role is to hold presentation or navigation state SHALL NOT become a shared store. A shared store that needs an argument, such as an order identifier, SHALL receive it when it is created.

#### Scenario: A loading child feature

- **WHEN** a screen whose TCA feature has a separate loading child feature is migrated
- **THEN** the loading logic is part of that screen's shared store, and no separate loading store exists

### Requirement: A shared store and its parent communicate through defined channels

During Phase 4, a TCA parent and a hosted shared store SHALL communicate only through these channels: outputs of the store that the host turns into parent actions; requests of the parent, which it sends once each as an intent through the host of the store and not through the view of the screen, so that they also reach a store whose screen is not visible; data synchronization through the shared change sequence; and environment signals, such as returning to the foreground or a significant time change, which platform interfaces deliver to the store directly. An output that opens another screen SHALL name its destination with a value that shared code defines for both platforms.

#### Scenario: Selecting a customer

- **WHEN** the user taps a customer on the customers screen
- **THEN** the parent receives the selected customer once, and the order list opens with the customer name as its search text

### Requirement: Shared stores hold text and values while the platform holds focus and selection

A shared store SHALL hold free text exactly as the user entered it and SHALL hold amounts, rates and quantities only as values. It SHALL NOT hold the focused field, the text selection, text that is still being composed or the unparsed text of a numeric field; these SHALL stay on the platform for as long as the element that presents the screen exists. A reducer SHALL NOT rewrite free text in response to a text change; trimming and validation SHALL happen when the user submits. Focusing a numeric field SHALL clear its text without sending the value zero, and leaving it without typing SHALL keep its value.

#### Scenario: Composing Zhuyin text

- **WHEN** the user types a word with the Zhuyin keyboard and chooses its characters in a free text field and in a search field that are backed by a shared store
- **THEN** the composition is not interrupted, the chosen characters are inserted at the caret, and the text before it is kept

#### Scenario: Leading and trailing spaces

- **WHEN** the user types ` abc ` in a free text field
- **THEN** the store holds ` abc ` with both spaces, and the field shows the same text

#### Scenario: Typing a decimal separator

- **WHEN** the user types `12.` and then `5` in an amount field
- **THEN** the store holds the amount 12 and then 12.5, and the field shows `12.` and then `12.5`

#### Scenario: Leaving a focused amount without typing

- **GIVEN** an amount field with the value 300
- **WHEN** the user focuses the field, which clears its text, and leaves it without typing
- **THEN** the store never receives 0, and the field shows 300 again

### Requirement: A shared list state reuses its rows

A shared store whose list computes formulas or can hold hundreds of rows SHALL build a row, including its formula results, amounts and search text, only when the underlying data changes, and SHALL build it outside the main thread. Its reducer SHALL only filter, order and group existing rows.

#### Scenario: Typing in a search field

- **GIVEN** a list state with its rows
- **WHEN** the search text changes and the underlying data does not
- **THEN** every row of the new state is the same object as in the previous state

#### Scenario: The data changes

- **WHEN** the underlying data changes while a list is shown
- **THEN** the rows are built outside the main thread, and the list keeps its previous rows until the new ones are ready

### Requirement: Shared stores are tested with exhaustive state assertions

Tests of a shared store SHALL run the real store through a store tester on a controlled dispatcher. Every sent intent SHALL state the change of the state that it causes, and every intent that a side effect reports, every output and every reported fault SHALL be stated by the test. The test SHALL fail when any of these is left unstated, when a write is still running at the end, when the side effects that are still running at the end differ from the ones that the test declares, and when a side effect does not end after the store was closed. The tester SHALL do the final check by itself. A test that opts out of a check SHALL state the reason at that place.

#### Scenario: An unstated state change

- **GIVEN** a reducer that also changes a field that the test does not mention
- **WHEN** the test sends the intent and states only the expected field
- **THEN** the test fails and names the other field

#### Scenario: An unstated intent or output

- **WHEN** a test ends after a side effect reported an intent, or after the store emitted an output, that the test did not state
- **THEN** the test fails and names the intent or the output

#### Scenario: A subscription is still running

- **GIVEN** a store that observes its data until it is closed
- **WHEN** a test ends without declaring the key of that subscription
- **THEN** the test fails and names the key

#### Scenario: A write is still running

- **WHEN** a test ends while a write that the store started has not finished
- **THEN** the test fails

### Requirement: Shared stores and TCA features see the same data

During Phase 4, shared stores SHALL observe data through the shared queries, and the TCA side SHALL read its orders, its lookup catalog and its campaigns again after every advance of the shared change sequence, whichever path made the change. That refresh SHALL cancel a refresh that is still in flight, SHALL NOT show a loading state and SHALL keep the current content until the new content arrives. Content that has never been loaded and is not being loaded SHALL NOT be read because of a change, and a change that a read has already covered SHALL NOT cause another one.

A change that arrives during the first load SHALL cause one refresh after that load has shown its result or its failure. A result that was read before the latest change SHALL NOT be applied; the content SHALL be read again instead. A refresh that fails SHALL keep the current content without presenting an error, and the next change SHALL start another refresh. While a merge that is already shown waits for its response, or while automatically closed campaigns are being stored, a refresh SHALL wait and SHALL run once afterwards. The result of an order write SHALL be applied together with cancelling an older refresh, so that a refresh that started before the write cannot undo it on the screen.

After a refresh, open details SHALL show the new content, and the details of a record that no longer exists SHALL be closed, whichever path removed it. The response of a write that arrives after a refresh has already shown its change SHALL have the same result as one that arrives before it. When the campaigns are shown for the first time after a launch, those whose closing date has passed SHALL be closed automatically; a refresh SHALL NOT close a campaign.

#### Scenario: A write through the shared module

- **GIVEN** an order list that shows its loaded orders
- **WHEN** an order is created through the shared module
- **THEN** the TCA order list shows the new order without a loading indicator

#### Scenario: A write from a TCA screen

- **GIVEN** the customers screen is open and shows the total spent of the customer `Amy`
- **WHEN** a TCA screen saves another order of 300 for `Amy`
- **THEN** the customers screen shows a total that is higher by 300

#### Scenario: Two changes in quick succession

- **GIVEN** a refresh started by a first change is still reading
- **WHEN** a second change arrives
- **THEN** the first refresh is cancelled, and only the result of the second one is applied

#### Scenario: A change before anything was loaded

- **GIVEN** campaigns that have never been loaded
- **WHEN** a change arrives
- **THEN** no campaign read starts, and the first load later contains the change

#### Scenario: A change during the first load

- **GIVEN** the first load of the orders is in progress
- **WHEN** a change arrives and the load then succeeds or fails
- **THEN** its result or its failure is shown first, and one refresh follows

#### Scenario: A refresh fails

- **GIVEN** a loaded lookup catalog
- **WHEN** a refresh fails and another change arrives later
- **THEN** the catalog stays visible without an error, and the later change starts another refresh

#### Scenario: A change during a merge

- **GIVEN** a merge that is shown and waits for its response
- **WHEN** a change arrives and the merge then succeeds or fails
- **THEN** no refresh is applied before the response, and one refresh runs after it

#### Scenario: A refresh that started before a write

- **GIVEN** a refresh that started before the status of order `A0001` was changed to purchased
- **WHEN** the write returns before that refresh
- **THEN** the order list shows purchased and never shows the earlier status again

#### Scenario: An open record is removed through the shared module

- **GIVEN** the details of order `A0001` are open
- **WHEN** `A0001` is removed through the shared module
- **THEN** the details are closed, and the order list no longer contains `A0001`

#### Scenario: The response of a write arrives after the refresh

- **GIVEN** a refresh that has already shown a deleted order as removed or a new order as added
- **WHEN** the response of that deletion or creation arrives
- **THEN** the details of the deleted order are closed, and the new order appears once in the list

#### Scenario: Closing overdue campaigns after a launch

- **GIVEN** three campaigns whose closing date has passed
- **WHEN** the campaigns are loaded for the first time after a launch
- **THEN** each of them is stored as closed once, and one refresh runs after the last one was stored

#### Scenario: Reopening an overdue campaign

- **GIVEN** a closed campaign whose closing date has passed
- **WHEN** the user sets it back to ongoing and the refresh that follows the save has finished
- **THEN** the campaign is still ongoing
