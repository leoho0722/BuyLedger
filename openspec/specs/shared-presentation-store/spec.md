# shared-presentation-store Specification

## Purpose

定義共用表現層 Store 的行為規則、給 Swift 的外觀類別與宿主、Store 的壽命、輸入文字與焦點的分界、平台能力的介面、寫入失敗的告知、測試方式，以及導覽與啟動畫面的歸屬。不涵蓋 Swift 與 Kotlin 之間的型別互通細節 (見 `swift-export-interop`)、資料變更序號、共用查詢與過期內容的判斷 (見 `shared-ledger-database`)，也不涵蓋畫面的設計系統 (見 `leokit-adoption`)。

## Requirements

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

---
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

---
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

---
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

---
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
- **WHEN** the coordinator that owns the element removes it from its navigation path or its presentation
- **THEN** the output is taken and the store is closed once, and the coordinator then handles the output once, in the same way as an output that was taken while the screen was shown

#### Scenario: The first output removes the element

- **GIVEN** two waiting outputs, the first of which makes the parent remove the element
- **WHEN** the outputs are delivered
- **THEN** the parent receives both in that order, each exactly once, and nothing is sent to the removed element

---
### Requirement: Swift reaches a shared store only through a non-generic facade

For each feature the shared module SHALL offer Swift one facade without generic parameters, which provides a stream of states, a signal for waiting outputs, the current state, sending an intent, taking the outputs and closing. Swift SHALL obtain a facade from a member of the shared environment. The state SHALL contain only values that Swift Export carries, with amounts as canonical decimal strings and dates as milliseconds. An intent that only side effects report, or that starts the store, SHALL NOT be visible to Swift. The store SHALL be created with its dependencies and receive its first intent in shared code that every platform uses, and the facade SHALL only wrap it.

On iOS one host per store SHALL turn the current state into a Swift value type of that feature. It SHALL treat an element of the state stream only as a signal and SHALL read the current state before it maps, because the element can be older than a state that was mapped after a send call. It SHALL NOT map the same state object twice and SHALL NOT assign a mapped value that equals the current one. A send call on the host SHALL return with the mapped value already updated, and an input binding SHALL read the current value of the host rather than a copy from the last time the view was built. Views SHALL reach a shared store only through that value type and a send closure; a view that needs bindings to the store MAY take the host instead, and a view that binds text or number input fields to the store SHALL do so, because those bindings read the current value of the host. Previews and snapshot tests SHALL use a fixed value of that type, passed directly or through a host built from it.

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

---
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

---
### Requirement: A shared store lives as long as the element that presents it

A shared store SHALL be created only when the element that presents its screen, which is a navigation element, a resident tab or a presented item, is actually placed in its coordinator, and that element SHALL hold it; the only exception is the session store, which the app session creates at launch and holds until the process ends. When an update of the coordinator removes or replaces the element, the store SHALL be closed exactly once because of that update, whichever coordinator requested it, and SHALL NOT depend on when views are released. Observing its state and outputs SHALL start and stop with the visibility of the screen without closing the store, with two exceptions: the session store SHALL be observed for as long as the app session exists, and the overview SHALL stay observed while the root tabs are shown and another tab is on screen, so that the badge of the orders tab follows the number of orders in progress. A screen that is still shown during its exit animation SHALL keep its last content. Two views of one element SHALL use the same host, and the parent SHALL receive each output once.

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
- **WHEN** the coordinator replaces it with another item with store B in one update
- **THEN** store A is closed exactly once, and store B is open

#### Scenario: An ancestor removes the element before its screen appears

- **GIVEN** an element with a shared store on the navigation stack of a tab, whose screen has not appeared
- **WHEN** the app coordinator clears that stack
- **THEN** the store is closed exactly once

#### Scenario: Two views of one element

- **GIVEN** two views that show the same element
- **WHEN** the store emits one output
- **THEN** the parent receives it once, and both views show the same state

---
### Requirement: Resident shared stores exist only while the ledger is ready

The shared stores of the resident tabs of a window SHALL be created when the shared session reports that the ledger is ready, or when the window opens after that, and SHALL NOT exist in any other launch phase, because the shared database is not open before that. Receiving ready again SHALL NOT replace the stores, and when the session leaves ready or the window is closed, each store SHALL be closed exactly once. Once the ledger is ready, no migration request SHALL make the launch gate of the migration engine, or the launch phase that the session derives from it, leave ready during the same launch, so that no open screen loses its database.

#### Scenario: The gate is not ready yet

- **GIVEN** a launch that is still preparing the ledger
- **WHEN** the app coordinator of a window is created
- **THEN** no resident store exists

#### Scenario: The gate becomes ready twice

- **WHEN** the launch gate becomes ready and ready is received a second time
- **THEN** each resident store has been created once and is still open

#### Scenario: Migration requests after the launch

- **GIVEN** a launch whose gate is ready
- **WHEN** a clean-up after the launch, a refresh of the report, a second preparation and an action of a blocking screen are requested one after the other
- **THEN** the gate stays ready

---
### Requirement: A shared store covers one screen

Each shared store SHALL correspond to one screen. Logic without a screen of its own, such as loading, SHALL belong to the store of the screen that shows its result. Navigation paths and presented items SHALL be owned by the platform coordinators, and a store SHALL NOT exist only to hold presentation or navigation state. A shared store that needs an argument, such as an order identifier, SHALL receive it when it is created.

#### Scenario: Loading belongs to the screen

- **WHEN** the shared store of a screen that loads its data is inspected
- **THEN** the loading logic is part of that store, and no separate loading store exists

---
### Requirement: A shared store and its parent communicate through defined channels

A shared store and the element that presents it SHALL communicate only through these channels: outputs of the store that the presenting element turns into navigation or into the actions of its parent; arguments given to the factory that creates the store; requests that the coordinator which owns the store sends once each as an intent through the host of the store, so that they also reach a store whose screen is not visible; data that the store observes through the shared queries; and environment signals, such as returning to the foreground or a significant time change, that platform capabilities deliver to the store directly. After an element was removed from a navigation path or a presentation, the coordinator that owned it SHALL take the remaining outputs of its store, SHALL close the store once, and SHALL then handle those outputs.

#### Scenario: Selecting a customer

- **WHEN** the user taps a customer on the customers screen backed by a shared store
- **THEN** the store emits the selected customer output, the presenting element turns it into navigation to the order list, and the order list opens with the customer name as its search text

#### Scenario: A parent request is handled once

- **GIVEN** the campaign detail screen covers the campaign list, so the list is not visible
- **WHEN** the user saves the campaign form with a reminder
- **THEN** the store of the campaign list receives the reminder request exactly once, and one calendar reminder exists for the campaign

#### Scenario: Leaving a screen that still has an output

- **GIVEN** a pushed screen whose store has emitted an output that was not taken yet
- **WHEN** the user leaves the screen with the system back gesture
- **THEN** the coordinator handles the output once, and the store is closed once

---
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

---
### Requirement: A shared list state reuses its rows

A shared store whose list computes formulas or can hold hundreds of rows SHALL build a row, including its formula results, amounts and search text, only when the underlying data changes, and SHALL build it outside the main thread. Its reducer SHALL only filter, order and group existing rows.

#### Scenario: Typing in a search field

- **GIVEN** a list state with its rows
- **WHEN** the search text changes and the underlying data does not
- **THEN** every row of the new state is the same object as in the previous state

#### Scenario: The data changes

- **WHEN** the underlying data changes while a list is shown
- **THEN** the rows are built outside the main thread, and the list keeps its previous rows until the new ones are ready

---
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

---
### Requirement: Platform capabilities reach shared stores through platform interfaces

Shared stores SHALL obtain exchange rates, the currency catalog, AI summary text, the credentials and the model menu that the backend provides, stored preferences, biometric authentication, the ledger calendar and app environment events only through capability interfaces that are declared in a shared capability module, which does not depend on the presentation module, and that each platform supplies. A capability whose result requires waiting SHALL be a `suspend` member that returns the result. A capability that delivers several values, such as AI summary text or environment events, SHALL be a `suspend` member that receives a push object provided by the shared code, and a platform implementation SHALL NOT construct or return a Kotlin `Flow`. A platform implementation SHALL return promptly after its call is cancelled, because the shared code waits for it, and the shared code SHALL discard a value that arrives after the cancellation. Every failure SHALL be delivered as a value with the existing error categories.

#### Scenario: Cancelling an AI summary

- **GIVEN** an AI summary is streaming into the summary screen
- **WHEN** the user closes the screen
- **THEN** the store cancels its side effect, the platform implementation is cancelled and stops its request, and no further chunk updates the state

#### Scenario: A network failure while loading rates

- **WHEN** the exchange rate provider reports a network failure
- **THEN** the store shows the same failure state that the screen showed before the migration

#### Scenario: The network module implements a capability

- **WHEN** the Android network module implements the exchange rate capability
- **THEN** it depends on the capability module and not on the presentation module

---
### Requirement: User preferences keep their keys and formats

The preference rules (key names, default values, the stored form of a model that equals the provider default, and the handling of a missing provider) SHALL be implemented once in shared code over a key-value platform storage. The iOS storage SHALL read and write the same seven user defaults keys with the same value formats as the existing settings service, so that a build from before the migration reads preferences written after it. The case table recorded from the settings service of the earlier builds SHALL be verified against the shared rules. The monthly profit goal SHALL round-trip between the shared decimal value and the stored value without change for `0`, `12345.67` and `10000000`. A preference written on one screen SHALL reach the other screens that read it without a relaunch.

#### Scenario: Changing the default currency

- **WHEN** the user changes the default currency on the migrated settings screen
- **THEN** the stored user defaults value equals the value the previous settings screen would have written

#### Scenario: Changing the monthly goal on the settings screen

- **GIVEN** the dashboard shows the monthly profit goal
- **WHEN** the user changes the goal on the settings screen
- **THEN** the dashboard shows the new goal without a relaunch

---
### Requirement: Date-dependent shared stores follow the device calendar and environment events

A shared store that computes values from the current date SHALL read the current time from an injected clock and the ledger calendar from the calendar capability at each computation, and SHALL recompute when the app returns to the foreground or the platform reports a significant time change, except while its tab is off screen, as the requirement "A resident tab does not recalculate while it is off screen" defines. The ledger calendar SHALL use the Gregorian calendar with the device time zone and first weekday.

#### Scenario: Returning to the app on a new day

- **GIVEN** the dashboard is on screen and was last computed on the last day of a month
- **WHEN** the app returns to the foreground on the first day of the next month
- **THEN** the dashboard recomputes and shows the figures of the new month

#### Scenario: Changing the time zone

- **WHEN** the insights screen is on screen, the user changes the device time zone, and the platform reports a significant time change
- **THEN** the insights screen recomputes with the new time zone at once

---
### Requirement: Rules behind platform capabilities live in shared code or in a shared case table

A rule that decides a stored value or a shown result SHALL be implemented in shared code, and the capability interface SHALL expose only the raw platform capability; this covers the preference rules of `app-settings`, the time limits, truncation and model selection of `ai-order-summary`, and the lifetime, sharing and replacement of an issued credential in `api-key-handling`. A rule that stays inside a platform implementation, such as the exchange rate and currency catalog caching of `currency-metadata-cache`, the attempts of a backend request in `backend-client-access` and the error categories of `network-error-handling`, including the failures of the AI provider, SHALL be listed in the shared documentation and recorded as a case table that every platform implementation is tested against. The test SHALL run the implementation that the platform supplies to the shared code, so that the conversion into the shared failure categories is part of what the table checks. An exchange rate SHALL cross the capability interface as the decimal text of the response and SHALL NOT pass through a binary floating-point value, and the case table SHALL contain a rate for which such a conversion gives a different value. A credential SHALL reach a platform capability only inside a request built in a side effect and SHALL NOT appear in store state or outputs. A credential SHALL enter a store only as the masking value type inside the single intent that saves a key the user typed, and SHALL print as a masked value.

#### Scenario: An AI summary times out with partial text

- **GIVEN** the generator has delivered part of a summary
- **WHEN** the time limit passes before the generator completes
- **THEN** the shared store keeps the text, shows the truncation message and cancels the generation, and the platform implementation only delivered chunks

#### Scenario: Testing an Android currency catalog implementation

- **WHEN** the Android currency catalog implementation is tested
- **THEN** it passes the case table recorded from the Swift service, including the case in which an empty response keeps the cached list

#### Scenario: A wrong conversion into the shared categories

- **GIVEN** a platform reports a decoding failure of the exchange rate service to the shared code as a transport failure
- **WHEN** the exchange rate case table is run against the capability that the platform supplies
- **THEN** the test fails

#### Scenario: Both platforms classify an answer of the AI provider

- **WHEN** the iOS and the Android implementation of the AI summary capability receive the same recorded answer of the AI provider, such as status 403 with a permission error
- **THEN** both report the failure category that the case table states

#### Scenario: Testing an Android backend client

- **WHEN** the Android client for backend requests is tested
- **THEN** it passes the case table that the Swift client passes, including the case in which status 401 is answered by one more request with a renewed token

#### Scenario: An issued credential that is about to end

- **GIVEN** the shared code holds a credential that ends in 59 seconds
- **WHEN** a summary is requested
- **THEN** the shared code decides to request a new one, and the platform implementation only sends the request and opens the answer

#### Scenario: An issued credential in a test failure

- **WHEN** a shared store test fails while an AI summary request carries an issued credential
- **THEN** the failure output shows the masked value and not the credential

---
### Requirement: A form backed by a shared store closes only after its write has succeeded

A form backed by a shared store SHALL stay open with the user's input until its write has succeeded, and SHALL show the reason when the write fails. When a campaign or lookup form receives a conflict, it SHALL state that the record was updated elsewhere and that this change was not saved, and SHALL let the user load the current content, which discards the input, or close the form; it SHALL NOT offer to overwrite the stored content. When the record no longer exists, the form SHALL state that and SHALL offer only to close.

#### Scenario: A failed write on an open form

- **WHEN** the write of a fee item form fails while the form is open
- **THEN** the form shows the reason and keeps the input

#### Scenario: Loading the current content after a conflict

- **GIVEN** a fee item form whose save returned a conflict because its rate changed elsewhere
- **WHEN** the user loads the current content and saves again after changing the name
- **THEN** the fee item has the new name and the rate that was changed elsewhere

#### Scenario: The record was removed

- **GIVEN** a fee item form whose fee item was removed by another path
- **WHEN** the user saves the form
- **THEN** the form states that the fee item no longer exists and offers only to close

---
### Requirement: A write that fails after its screen closed is reported to the user

When the user leaves a screen while its write is running and that write then fails, or the ledger is written but the calendar event that belongs to it cannot be removed, the app SHALL show one message that says an action of that screen did not finish and names both possibilities: the change was not saved, or the reminder is still in the calendar. The message SHALL wait until no sheet is presented, several failures that arrive before it is shown SHALL produce one message, and neither the message nor the log SHALL contain names, notes or amounts. A failure that the open screen shows itself SHALL NOT produce this message.

#### Scenario: Leaving a form while the save is running

- **GIVEN** the user has saved a fee item form and closed it before the write finished
- **WHEN** the write fails
- **THEN** the app shows a message that an action of the closed screen did not finish, and the fee item list shows the stored content

#### Scenario: Leaving the campaign detail while its deletion is running

- **GIVEN** the user has confirmed the deletion of a campaign with a reminder and closed its detail before the deletion finished
- **WHEN** the campaign is deleted and the removal of its calendar event fails
- **THEN** the campaign remains deleted and the app shows the message that an action of the closed screen did not finish

#### Scenario: Two late failures while a sheet is open

- **GIVEN** a sheet is presented, and two writes of closed screens fail one after the other
- **WHEN** the user closes the sheet
- **THEN** the app shows one message

---
### Requirement: The platform coordinators own navigation and launch presentation

On iOS, each window SHALL have its own observable app coordinator that owns the selected tab and one coordinator per tab, and one app session per process SHALL own the single session store, which covers the launch, the app lock and a database that cannot be opened, and SHALL be shared by every window; opening another window SHALL NOT run the launch preparation again and SHALL NOT ask for another authentication. Each app coordinator SHALL present the phase of the shared session, and each tab coordinator SHALL own the navigation path and the presentation queue of its tab and the store handles of the elements it presents. Shared stores SHALL express navigation only as outputs that name a destination from a destination vocabulary declared in shared code, and the coordinators SHALL decide how to present it; the only exception is the AI summary, which the order list asks for with an output that carries the prepared prompt, provider and model, because it is a sheet over the same tab and its content does not belong in the vocabulary. Selecting a row of a list whose selection the platform shows, such as the order list, SHALL go to the coordinator directly and SHALL use the same function as every other source of that destination. The session store SHALL map the result of a platform launch preparation capability, which reports a platform-neutral legacy data state of absent, pending import or imported, to the launch phase; the settings screen SHALL offer the data migration entry only when the legacy data state is not absent. Accessibility identifiers used by UI tests SHALL stay unchanged.

#### Scenario: Opening an order from the list

- **WHEN** the user taps an order in the order list
- **THEN** the orders coordinator shows the detail of that order through the function that it also uses for an order opened from another tab

#### Scenario: Opening the settings from the order list

- **GIVEN** the AI summary is turned off, and another tool is open in the More tab
- **WHEN** the user asks for a summary and chooses to go to the settings
- **THEN** the store emits the settings destination, and the app coordinator shows the settings screen in the More tab through the operation that every destination uses

#### Scenario: Launching with app lock enabled

- **GIVEN** app lock is enabled
- **WHEN** the app launches
- **THEN** the session store reports that the content is locked and the app coordinator shows the app lock screen before the normal interface

#### Scenario: A second window opens after launch

- **WHEN** a second window opens while the first window shows the normal interface
- **THEN** the second window shows the normal interface without running the launch preparation again and without another authentication

#### Scenario: One unlock serves every window

- **WHEN** the app returns to the foreground with two windows while the app lock is on, and the user authenticates once
- **THEN** both windows return to the normal interface

#### Scenario: A platform without legacy data

- **WHEN** the launch preparation reports that legacy data is absent
- **THEN** the session store goes to the normal interface without a preparing phase, and the settings screen shows no data migration entry

#### Scenario: Two windows on iPad

- **WHEN** the user opens the order edit form in two windows
- **THEN** each window's coordinators hold their own edit store, and closing one form closes only that store

---
### Requirement: A resident tab does not recalculate while it is off screen

The stores of the overview, the order list, the campaign list and the analytics stay open while the user is on another tab. The platform coordinator SHALL tell each of them when its tab goes on or off screen. While its tab is off screen, a store that already shows content SHALL keep receiving the ledger, the lookups, the settings and the environment events, and SHALL NOT recalculate the content; when the tab comes back it SHALL recalculate once from the latest data and the current time if anything was received in the meantime, and SHALL NOT recalculate otherwise. The appearance of the screen SHALL count as the tab being on screen. A store that has no calculated content yet SHALL calculate it even when its tab is off screen, and a ledger without orders SHALL change the overview and the analytics at once. When the user goes to the orders tab to see the orders of one customer or one category while its list still has to recalculate, the order list SHALL apply the filter to the latest orders before the platform coordinator decides whether the open order detail is still listed. Work that does not only serve the screen SHALL continue while the tab is off screen: writes, calendar reminders, the automatic close of campaigns, and the number of orders in progress that the badge of the orders tab shows.

#### Scenario: An order changes while another tab is on screen

- **GIVEN** the overview, the order list, the campaign list and the analytics have shown their content, and the orders tab is on screen
- **WHEN** the user saves an order
- **THEN** the order list shows the change, and the overview, the campaign list and the analytics keep their content without a calculation

#### Scenario: The tab returns after a change

- **GIVEN** two orders were added while the overview was off screen
- **WHEN** the user goes back to the overview
- **THEN** the overview calculates once and shows figures that include both orders

#### Scenario: The tab returns without a change

- **WHEN** the user leaves the overview and comes back before anything changed
- **THEN** going back does not start a calculation by itself; only the appearance of the screen refreshes the figures with the current time

#### Scenario: The orders of a customer are opened after a change

- **GIVEN** the detail of an order is open on the orders tab, and while another tab was on screen that order was given to a customer
- **WHEN** the user opens the orders of that customer from another tab
- **THEN** the list shows the order and its detail stays open

#### Scenario: The first content is computed off screen

- **GIVEN** the app just opened on the overview
- **WHEN** the ledger is read for the first time
- **THEN** the order list, the campaign list and the analytics calculate their content although their tabs are off screen, so the first switch to them shows content

#### Scenario: The order count badge follows a change

- **GIVEN** the badge of the orders tab shows 1 and the overview is off screen
- **WHEN** a second order in progress is saved
- **THEN** the badge shows 2, and the overview does not calculate

#### Scenario: Campaigns close automatically while the tab is off screen

- **GIVEN** the campaigns tab is off screen and a campaign that is still open has a close date of yesterday
- **WHEN** the app returns to the foreground
- **THEN** the campaign is closed, and the campaign list calculates only when its tab comes back

---
### Requirement: A form brings the reason of a failed save into view

When a form that is still open shows a new reason why its save did not finish, the form SHALL scroll until the reason is on screen and SHALL announce it to assistive technology in the language chosen in the app. This applies to every text size the app supports. A form SHALL NOT scroll when the reason disappears or stays the same.

#### Scenario: The save of a campaign form fails at a large text size

- **GIVEN** a new campaign form at an accessibility text size, where the place of the reason is below the visible area
- **WHEN** the save fails
- **THEN** the form scrolls and the reason is on screen

#### Scenario: The save of a lookup form fails at a large text size

- **GIVEN** a fee item form at an accessibility text size, where the place of the reason is below the visible area
- **WHEN** the save fails
- **THEN** the form scrolls and the reason is on screen
