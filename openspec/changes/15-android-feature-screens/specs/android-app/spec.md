## Purpose

定義 Android App：與共用模組的組合建置、共用模組的啟動方式、資料存放位置、平台綁定、裝置時區的來源、啟動階段與資料庫毀損時的處理、共用 Store 的持有與收集方式、Coordinator 與導覽、App 鎖的畫面、表單的關閉與輸入、畫面關閉後寫入失敗的通知、顯示格式、字串與無障礙，以及偏好設定毀損後的說明。使用、當機與效能紀錄的收集與同意見 `telemetry-transparency`。不涵蓋備份與裝置轉移 (見 `android-backup-and-transfer`)，也不涵蓋 Store 本身的規則 (見 `shared-presentation-store`)。

## ADDED Requirements

### Requirement: The Android coordinators own navigation and launch presentation

On Android, an app coordinator SHALL own the launch presentation, the selected tab, the stores of the tab root screens and one coordinator per tab, and each tab coordinator SHALL own the back stack of its tab, including the forms, sheets and dialogs that have their own store. The root screen SHALL show, in this order, the preparing screen, the database failure screen, the notice about reset settings, the page asking for the consent to collect records and the normal interface. They SHALL follow the shared app session store of the process, except the notice about reset settings, which the app SHALL insert from its own stored record. That notice SHALL come before the consent page, because it explains something that has already happened; both appear in one launch only when no choice has been stored yet. While the app is locked, the lock screen SHALL come before both. Because the Android launch preparation always reports that no legacy data exists, the app coordinator SHALL NOT show an import, switch or retirement phase, and the settings screen SHALL NOT offer the migration status screen. The orders tab SHALL show the number of active orders of the overview as its badge.

Shared stores SHALL express navigation only as outputs that name a destination, and the coordinators SHALL turn them into back stack changes. Selecting a row of the order list SHALL go to the orders coordinator directly and SHALL use the same function as every other source of that destination. An output that was taken from a store when its screen was removed SHALL be handled in the same way as an output that the screen received. A destination that is already on top of its back stack SHALL NOT be added again, and a request to open a detail or another form SHALL be ignored while a form or a sheet is open. Closing a screen SHALL remove the entry that asked for it, and not the entry on top. The app coordinator SHALL tell the stores of the tab root screens when their tab goes on or off screen, the tab that is left before the tab that is entered.

The system back gesture SHALL first go back within the selected tab and SHALL leave the app only from the root of that tab. An ordinary launch SHALL start on the overview; the selected tab and the back stacks SHALL be restored only when the system ended the app process and the user returns to the app.

These rules SHALL be listed in the navigation case table in the shared fixtures. The table SHALL be maintained by hand and SHALL NOT be described as recorded from iOS, and the Android coordinators SHALL pass every case that the table does not limit to iOS.

#### Scenario: Opening an order from the list

- **WHEN** the user taps an order in the order list
- **THEN** the orders coordinator shows the detail of that order through the function that it also uses for an order opened from another tab

#### Scenario: Going back inside a tab

- **GIVEN** the orders tab shows an order detail on top of the list
- **WHEN** the user performs the system back gesture
- **THEN** the order list is shown and the app stays open

#### Scenario: Process restoration

- **GIVEN** the campaigns tab shows a campaign detail and the app process was ended by the system
- **WHEN** the user returns to the app
- **THEN** the campaigns tab is selected again and the same campaign detail is shown

#### Scenario: A launch after the user closed the app

- **GIVEN** the campaigns tab showed a campaign detail when the user removed the app from the recent apps view
- **WHEN** the user launches the app
- **THEN** the overview is shown

#### Scenario: A detail is requested while a form is open

- **GIVEN** the order edit form is open with unsaved input
- **WHEN** another part of the app asks for the detail of a different order
- **THEN** the form stays open with its input, and no detail is added below it

#### Scenario: A screen that is closing asks to close again

- **GIVEN** a sheet is open above an order detail and its closing animation is running
- **WHEN** the user performs the system back gesture again before the animation ends
- **THEN** only the sheet is removed, and the order detail is still shown

#### Scenario: A case of the navigation table

- **GIVEN** a case of the navigation case table with a start tab, back stacks and events, which the table does not limit to iOS
- **WHEN** the Android coordinators receive these events
- **THEN** the selected tab and the back stacks equal the ones that the case states

#### Scenario: Discarding an order form with a new photo

- **GIVEN** the user picked a photo in the order edit form without saving
- **WHEN** the user closes the form and confirms that the changes are discarded
- **THEN** the staged file of that photo no longer exists

#### Scenario: No migration entry on Android

- **WHEN** the settings screen is shown on Android
- **THEN** it has no migration status entry

### Requirement: The Android lock screen replaces the content and keeps its state

The app lock is not a launch phase. While the app session store asks for the lock screen, the Android app SHALL show only the lock screen and SHALL NOT compose the screens, forms, sheets and dialogs of the main interface, because a sheet or a dialog has its own window that the lock screen cannot cover. Their stores, input, scroll positions and back stacks SHALL be kept, and after the user unlocks the app the same screen SHALL be shown again. The first frame after a launch or after the app returns to the foreground SHALL already show the lock screen when it is due. The notice about a write that failed after its screen was closed SHALL NOT be shown while the app is locked.

#### Scenario: Locking the app while a sheet is open

- **GIVEN** the app lock is enabled and the order edit form is open
- **WHEN** the app returns from the background after the lock became due, and the user unlocks it
- **THEN** only the lock screen is shown until then, and the form is shown again with the same input

#### Scenario: A write fails while the app is locked

- **GIVEN** a write of a closed screen fails while the lock screen is shown
- **WHEN** the user unlocks the app
- **THEN** the notice is shown once after the unlock and was not shown before it

### Requirement: Leaving a form with unsaved input asks first on Android

On Android, the back key, the system back gesture, swiping a sheet down and tapping outside a sheet or a dialog SHALL be sent to the shared store of the form as its cancel intent, and only an output or a state of that store SHALL close the form. This applies to the forms for orders, order merges, campaigns, product categories, reconciliation statuses, payment methods, order sources and fee items, and to the filter sheet of the order list. When the form has unsaved changes the app SHALL ask whether to discard them or to continue editing; when it has none it SHALL close at once; while a save is running it SHALL stay open. A sheet with unsaved changes MAY ignore swiping down and tapping outside, as long as it stays open and its close button and the back key ask the question. A full-window form that does not handle a dismissal request SHALL stay open. While several orders are selected in the order list, going back SHALL first end the selection.

#### Scenario: Going back from a changed campaign form

- **GIVEN** the user changed the name in the campaign edit form
- **WHEN** the user performs the system back gesture and chooses to continue editing
- **THEN** the form is still open with the changed name

#### Scenario: Going back from an unchanged form

- **GIVEN** the user opened the campaign edit form and changed nothing
- **WHEN** the user performs the system back gesture
- **THEN** the form closes without a question

#### Scenario: Swiping down a filter sheet with changes that were not applied

- **GIVEN** the user selected a category in the filter sheet of the order list without applying it
- **WHEN** the user swipes the sheet down
- **THEN** the sheet stays open with the selected category, and the order list is unchanged

#### Scenario: A form that does not handle the request

- **GIVEN** a full-window test form that does not handle dismissal requests
- **WHEN** the user presses the back key
- **THEN** the form is still open

#### Scenario: Going back while orders are selected

- **GIVEN** two orders are selected in the order list
- **WHEN** the user performs the system back gesture
- **THEN** the selection ends, the order list is still shown, and no order is changed

### Requirement: Android forms keep the input rules of the shared specs

Android forms SHALL follow the requirements of `keyboard-dismissal-paths` and `text-input-ergonomics`, with the action key of the on-screen keyboard in place of the iOS keyboard toolbar. The action key of every keyboard type, including the number keyboard, and scrolling the form SHALL hide the keyboard and SHALL clear the focus. A number field SHALL show an empty text when it receives the focus, SHALL restore the previous value when the user leaves it without typing, and SHALL then send no intent. A text field SHALL place the cursor at the end when it receives the focus. Text that an input method is still composing SHALL NOT be interrupted by a state update. A new order SHALL start with the focus in the customer name, and only that field SHALL declare a content type for autofill; the other fields SHALL turn autofill off. Rotating the device SHALL keep the focus and the text, and SHALL NOT show a keyboard that the user has hidden.

#### Scenario: Leaving a number field without typing

- **GIVEN** the charged amount of an order is 3,200
- **WHEN** the user taps the amount field and then hides the keyboard with its action key
- **THEN** the field was empty while it had the focus, shows 3,200 again, no longer has the focus, and the store received no intent

#### Scenario: Composing Zhuyin text

- **GIVEN** the user is composing a word with a Zhuyin input method in the note field
- **WHEN** the store publishes a new state before the word is chosen
- **THEN** the composing text stays, and the chosen word is inserted once

#### Scenario: Rotating after hiding the keyboard

- **GIVEN** the user typed a monthly goal and hid the keyboard
- **WHEN** the device is rotated
- **THEN** the typed goal is kept and the keyboard stays hidden

### Requirement: Android strings follow the localization rules

The Android app SHALL provide every user-facing text as a string resource with a complete Traditional Chinese and English version. A text that contains a count SHALL use a plural resource, a text with two or more variables SHALL use positional parameters, a sentence SHALL NOT be assembled from separate strings, and a percentage SHALL be passed in as formatted text instead of being written in the resource. Text that the user entered, such as a customer name or a product category, SHALL be shown unchanged and SHALL NOT be looked up as a resource. The build SHALL fail when a translation is missing, and a JVM test SHALL scan both resource files for the rules that can be checked in the text of a resource. When the app language changes, the titles of the tabs and the texts of the open screen SHALL change with it, and the back stacks SHALL be kept.

#### Scenario: A percentage written in a resource

- **WHEN** a string resource contains a number followed by a percent sign
- **THEN** the JVM test fails and names the resource

#### Scenario: Two variables without positions

- **WHEN** a string resource has two variables and one of them has no position
- **THEN** the JVM test fails and names the resource

#### Scenario: One order in English

- **GIVEN** the app language is English
- **WHEN** a customer with one order is shown
- **THEN** the count is shown in the singular form

#### Scenario: Changing the language while a detail is open

- **GIVEN** an order detail is open in Traditional Chinese
- **WHEN** the app language changes to English
- **THEN** the same order detail is shown in English, and going back shows the order list

### Requirement: Android preferences use the documented keys and defaults

The Android preferences binding SHALL store the user preferences under the same key names and with the same conversion rules as iOS, taken from the shared preferences codec, and SHALL pass every case of the recorded preference case table, except for the language of the case in which nothing was stored. A preference that was never written SHALL read as its documented default. The first read after the process starts SHALL return the stored value and not a default that is corrected later, except when the preferences file is damaged or cannot be read, as "Damaged preferences are reset to the defaults and explained" defines.

The in-app language preference SHALL be read from and written to the system per-app language setting only, and SHALL NOT be stored in a second place. Reading it SHALL report the language that the app applies, and writing the language that is already applied SHALL NOT change the system setting. When the user has not chosen a language, the app SHALL use the language that the system selects for it from the languages of the device, and SHALL use Traditional Chinese when the device uses none of the supported languages. A language that the user chose SHALL be kept after a restart on every supported Android version.

#### Scenario: A preference that was never written

- **GIVEN** a new installation
- **WHEN** the default currency is read
- **THEN** it equals the documented default

#### Scenario: Changing the app language

- **GIVEN** the device language is Traditional Chinese
- **WHEN** the user selects English in the app settings
- **THEN** the app texts change to English, the system per-app language of the app is English, and the selection is kept after a restart

#### Scenario: Changing the language in the system settings

- **GIVEN** the app language is English
- **WHEN** the user sets the app language to Traditional Chinese in the system settings and returns to the app
- **THEN** the app settings show Traditional Chinese

#### Scenario: The first launch on an English device

- **GIVEN** a new installation on a device whose language is English
- **WHEN** the user opens the settings screen
- **THEN** the app texts are English and the settings show English as the app language

#### Scenario: Writing another preference keeps the language unset

- **GIVEN** the user has never chosen an app language
- **WHEN** the user changes only the default currency
- **THEN** the system per-app language of the app is still not set

#### Scenario: Restarting after choosing a language

- **GIVEN** a device whose language is Traditional Chinese
- **WHEN** the user selects English in the app settings and the app is started again
- **THEN** the app texts are English

#### Scenario: A cold start with the app lock enabled

- **GIVEN** the user has enabled the app lock and the app process does not exist
- **WHEN** the app is launched
- **THEN** the first state of the app session is locked, and no ledger content is shown before the lock screen

### Requirement: Damaged preferences are reset to the defaults and explained

When the content of the user preferences file cannot be decoded, the Android app SHALL replace it with the defaults, which turns the app lock off, and SHALL NOT change the ledger, the photos, the app language or the stored choice about collecting records. Before it replaces the content, the app SHALL store a record of the reset; when that record cannot be stored, the app SHALL keep the damaged content, SHALL treat the file as one that cannot be read during this run, and SHALL try again on the next launch.

After such a reset and before the consent page and any ledger screen, the app SHALL show a notice that names the settings that were reset and states that the ledger is not affected. While the app lock is off, the notice SHALL also state that it is off and where to turn it on again; when the notice appears in a later launch, the user may have turned the lock on in the meantime, and then the notice SHALL NOT mention it. The notice SHALL NOT state that the language was reset. It SHALL be shown on every launch until the user acknowledges it, and SHALL NOT be shown again afterwards.

When the file cannot be read for another reason, its content SHALL be kept, and the notice SHALL NOT be shown unless a reset is already recorded. During that run the app SHALL use the defaults, except that the app lock SHALL be on when the device can authenticate the user and off when it cannot; only the preferences that the user changes SHALL be stored, so the stored app lock setting stays as it was. When a reset is already recorded, the app lock SHALL be off during that run, so that the notice states it. An empty file is read as preferences that were never written and is not damaged.

#### Scenario: Launching with a damaged preferences file

- **GIVEN** the app lock is on, the user has declined the collection of records, the ledger has an order, and the content of the preferences file was overwritten
- **WHEN** the app is launched, the user acknowledges the notice, and the app is launched again later
- **THEN** the notice is shown on the first launch before any ledger screen, the app lock is off, the choice about records and the order are unchanged, and the later launch does not show the notice

#### Scenario: The process ends before the settings reset notice is acknowledged

- **GIVEN** the notice about reset settings is shown
- **WHEN** the process ends without an answer and the app is launched again
- **THEN** the notice is shown again

#### Scenario: The app lock is on again before the notice appears

- **GIVEN** a reset is recorded, the notice has not been acknowledged, and the user has turned the app lock on again
- **WHEN** the app is launched and the user unlocks it
- **THEN** the notice appears after the unlock and does not state that the app lock is off

#### Scenario: The preferences file cannot be read this time

- **GIVEN** the content of the preferences file is intact and the system cannot read the file
- **WHEN** the app reads the preferences
- **THEN** the content of the file is unchanged, and no reset is recorded

#### Scenario: The app lock when the preferences file cannot be read

- **GIVEN** the system cannot read the preferences file
- **WHEN** the app is launched on a device that can authenticate the user, and on a device that cannot
- **THEN** the app lock is on in the first case and off in the second, and in both cases the app lock setting in the file is unchanged after the user changes another preference

#### Scenario: The settings are reset but the empty content cannot be stored

- **GIVEN** the app lock was on, the content of the preferences file is damaged, the reset is recorded, and the empty content cannot be stored
- **WHEN** the app is launched on a device that can authenticate the user
- **THEN** the app lock is off, and the notice states that it is off

#### Scenario: The reset cannot be recorded

- **GIVEN** the content of the preferences file is damaged and the record of the reset cannot be stored
- **WHEN** the app reads the preferences, and reads them again in a later run in which the record can be stored
- **THEN** the damaged content is kept in the first run, in which the app lock is on when the device can authenticate the user, and the later run replaces it and records the reset

### Requirement: Photos are normalized before they reach a shared store

Photos SHALL be picked with the system photo picker without requesting media permissions. Before a photo is passed to a shared store, the Android binding SHALL apply its orientation, scale and encode it with the values of the shared photo normalization rule, write it to the staging directory of the photo store, and pass only its path to the store. The picker SHALL let the user choose at most as many photos as the order can still take, and a selection SHALL reach the form when the device was rotated or the app process was ended while the picker was open. When the form was closed before an import finished, the binding SHALL delete the files that it wrote for that import.

#### Scenario: Adding a large photo

- **GIVEN** a 4000 by 3000 pixel photo
- **WHEN** it is added to an order and the order is saved
- **THEN** the stored photo is a JPEG whose longer side is 1600 pixels

#### Scenario: Four photos are already attached

- **GIVEN** an order with four photos
- **WHEN** the user adds photos
- **THEN** the picker lets the user choose one photo

#### Scenario: The form closes while a photo is imported

- **GIVEN** the user picked a photo and the import has not finished
- **WHEN** the user closes the form and the import then finishes
- **THEN** the staging directory contains no file of that import

### Requirement: Campaign reminders are written to the device calendar

The Android calendar binding SHALL write a campaign reminder as an all-day event with a reminder in a writable calendar of the device, marked so that the app can tell that it created the event for that campaign. It SHALL request calendar permission only when the user first saves a reminder, and SHALL report a denied permission separately from a failed write. When a reminder has to be removed while the permission is not granted, the binding SHALL NOT ask for it and SHALL report that the event was not removed; the ledger change SHALL be kept, and the app SHALL tell the user to delete the event in the calendar. The binding SHALL NOT change an existing event: when the name of the campaign or the time of the reminder changes, a new event SHALL be created and its identifier stored before the previous event is removed. Before removing an event, the binding SHALL confirm that the stored event identifier still refers to an event the app created for the same campaign. When it does not, or when no such event exists, the binding SHALL NOT remove any event and SHALL report success, so that only the stored link is removed or replaced.

#### Scenario: Denied permission

- **WHEN** the user saves a campaign with a reminder and denies calendar permission
- **THEN** the campaign is saved without a reminder and the screen shows the permission denied message, not the write failure message

#### Scenario: A stored identifier that refers to another event

- **GIVEN** a campaign whose stored event identifier refers to an event that the app did not create for it, as after restoring the ledger on another device
- **WHEN** the user deletes the campaign
- **THEN** that event is still in the calendar and the campaign is deleted

#### Scenario: Changing the date after a restore

- **GIVEN** the same campaign
- **WHEN** the user changes its date
- **THEN** a new event is created for the campaign, its identifier is stored, and the other event is unchanged

#### Scenario: Changing the date on the same device

- **GIVEN** a campaign whose reminder event was created by the app on this device
- **WHEN** the user changes its date
- **THEN** the calendar has one event of the app for that campaign, on the new date

#### Scenario: Deleting a campaign without calendar permission

- **GIVEN** a campaign with a stored reminder and an app without calendar permission, as after restoring the ledger on another device
- **WHEN** the user deletes the campaign
- **THEN** the campaign is deleted, no permission is requested, and one message says that the reminder was not removed and can be deleted in the calendar

#### Scenario: Turning off a reminder without calendar permission

- **GIVEN** the same campaign and app
- **WHEN** the user turns the reminder of the campaign off and saves it
- **THEN** the reminder of the campaign is off, no permission is requested, and one message says that the event was not removed and can be deleted in the calendar

### Requirement: A missing photo is shown as a placeholder

On Android, a photo whose file is missing, does not match its recorded hash or cannot be decoded SHALL be shown as defined by the order photo attachments placeholder requirement in the thumbnails of the order edit form and its conflict screen, in the photo selection of an order merge and in the photo viewer, and SHALL NOT fail the screen or remove the photo record.

#### Scenario: Opening an order whose photo files are missing

- **GIVEN** an order whose two photo files are missing
- **WHEN** the user opens the edit form of the order, changes the note and saves
- **THEN** the form shows two placeholders, the note is saved, and the order still has two photo records

### Requirement: Android screens support TalkBack and large text

Every interactive element on the Android screens SHALL expose a description that TalkBack reads and SHALL have a touch target of at least 48 dp, and the main screens SHALL keep their key texts readable without truncation at a font scale of 200 percent. An order row, a campaign row and a key figure tile SHALL each be one traversal stop that merges its own texts, without a separately written description. A row that can be selected SHALL expose whether it is selected. Check marks, avatars beside a name and other decorative images SHALL NOT be read. When saving a lookup item fails, TalkBack SHALL read the reason without a move of the focus.

Every chart SHALL have a summary that TalkBack reads, and every data point SHALL be readable with its name and value. A chart without data SHALL state that there is no data. In the heatmap, a cell SHALL state its weekday and week, a cell without data SHALL NOT be a traversal stop, and the summary of a period without orders SHALL state that there are no orders.

#### Scenario: Reading the order list with TalkBack

- **WHEN** the semantics of an order row are inspected
- **THEN** the row is one traversal stop that contains the customer name, the status and the amount

#### Scenario: Font scale 200 percent

- **GIVEN** the system font scale is 200 percent
- **WHEN** the order detail is shown
- **THEN** the amounts and the status are displayed without truncation

#### Scenario: A selected filter option

- **GIVEN** a category is selected in the filter sheet of the order list
- **WHEN** the semantics of its cell are inspected
- **THEN** the cell is exposed as checked, and its check mark is not a separate element

#### Scenario: Reading the heatmap with TalkBack

- **GIVEN** a heatmap in which one day has orders and another day has none
- **WHEN** its semantics are inspected
- **THEN** the heatmap has a summary, the cell with orders states its weekday, week and number of orders, and the other cell is not a traversal stop

#### Scenario: Saving a payment method fails

- **WHEN** the user saves a payment method and the write fails
- **THEN** the reason is shown in the form and exposed as a live region

### Requirement: The AI summary on Android behaves as on iOS

The Android app SHALL offer the AI order summary through an AI summary generator binding built on the LKAIKit Android library at one exact version, resolved without any credential. The summary sheet SHALL be driven by the shared AI summary store, so the prompt, provider, model menu, source of the credential, incremental display, time limit, disclosure before sending and failure categories SHALL be the same as the AI summary on iOS. Closing the sheet while a summary is streaming SHALL cancel the network request without showing an error. The prompt of an open summary contains order items, so it SHALL be kept only in memory and SHALL NOT be written to the saved state of the app; after the system ended the app process the sheet SHALL NOT be restored, and no summary SHALL be requested again by itself.

#### Scenario: Streaming a summary

- **GIVEN** the user saved their own key, or the backend issues a credential
- **WHEN** the user opens the AI summary from the Orders tab
- **THEN** the summary text appears incrementally, and the request is sent to the provider with the credential in a request header

#### Scenario: Choosing a model on Android

- **GIVEN** the menu of the backend contains `claude-haiku-5-5`, `claude-sonnet-5-6` and `claude-opus-5-6`, and its default model is `claude-sonnet-5-6`
- **WHEN** the user chooses the entry for `claude-haiku-5-5` on the settings screen of a release build and opens the AI summary
- **THEN** the control lists exactly these three models with the display names of the menu, and the summary request uses `claude-haiku-5-5`

#### Scenario: A failure maps to the shared categories

- **WHEN** the provider rejects the user's own key, or an issued credential and the one that replaced it
- **THEN** the sheet shows the same authentication failure state that iOS shows for a rejected credential

#### Scenario: Closing the sheet cancels the request

- **WHEN** the user closes the sheet while the summary is streaming
- **THEN** the network request is cancelled and no failure is shown

#### Scenario: The backend cannot be reached and no credential is available

- **WHEN** the user opens the AI summary, the user saved no key, no usable credential is in memory, and the backend does not answer
- **THEN** the sheet shows the same connection failure that iOS shows, offers retry, and sends no request to the AI provider

#### Scenario: The process ended while a summary was open

- **GIVEN** the AI summary sheet is open
- **WHEN** the app process is ended by the system and the user returns to the app
- **THEN** the order list is shown without the sheet, no summary request is sent, and the saved state contains no text of the prompt

### Requirement: An order edit draft survives the end of the app process

On Android, the order edit form SHALL be restored from the draft of the shared order edit store when the app process was ended by the system while the form was shown. The draft SHALL contain the input, the photo references and the content that the edit started from: the order and its photo hashes when an order is edited, both source orders when two orders are merged, and the order number when an order is created. The draft SHALL also record whether the form was being edited, was being saved or had already been saved. A restored form SHALL NOT start in a saving or loading state that has no work behind it. Other forms SHALL NOT keep unsaved input after the process ended. A restored draft whose staged photo file no longer exists SHALL drop that photo and SHALL tell the user once. When the stored draft cannot be read or has an unsupported version, the app SHALL open the form with the arguments of its navigation entry and SHALL tell the user once that the unsaved changes were not restored. When a new or merged order was already written before the process ended, restoring its draft SHALL close the form with the same result as a successful save and SHALL NOT write again. When an edited order was being saved and the stored order now has exactly the content that was being saved, restoring its draft SHALL close the form with the same result as a successful save and SHALL NOT write again; any other stored content SHALL be handled as a change made after the draft was stored. When the draft records that the order had already been saved, restoring it SHALL close the form with the same result as a successful save, whatever the ledger contains, and SHALL NOT write again. When the order was not written, the restored form SHALL be ready to save and SHALL NOT save by itself.

#### Scenario: Returning to an order being edited

- **GIVEN** the user typed a note and picked a photo in the order edit form without saving
- **WHEN** the app process is ended by the system and the user returns to the app
- **THEN** the order edit form shows the note and the photo

#### Scenario: The order was changed after the draft was stored

- **GIVEN** a restored draft of an existing order whose charged amount was 3,200 when the edit started, and the stored order now has a charged amount of 3,500
- **WHEN** the user saves the form
- **THEN** the order is not overwritten and the conflict screen shows the charged amount as a field that differs

#### Scenario: A staged photo is gone

- **GIVEN** a stored draft with two picked photos, and the staged file of one of them no longer exists
- **WHEN** the form is restored
- **THEN** the form shows the other photo and one message that a photo was dropped

#### Scenario: The stored draft cannot be read

- **GIVEN** the saved state of the form of order A0001 holds a draft with an unsupported version
- **WHEN** the user returns to the app
- **THEN** the form of order A0001 opens with the saved content of the order, and one message says that the unsaved changes were not restored

#### Scenario: The process ended while a new order was being saved

- **GIVEN** the draft of a new order was stored while the order was being saved, the order was then written, and the process was ended before the form closed
- **WHEN** the user returns to the app
- **THEN** the form closes as after a successful save, and the ledger contains exactly one order with that content

#### Scenario: The process ended before a new order was written

- **GIVEN** the draft of a new order was stored while the order was being saved, and the process was ended before the order was written
- **WHEN** the user returns to the app
- **THEN** the form shows the input and can be saved, nothing was saved by itself, and saving creates one order

#### Scenario: The process ended while an edited order was being saved

- **GIVEN** the draft of an existing order was stored while the order was being saved, the order was then written, and the process was ended before the form closed
- **WHEN** the user returns to the app
- **THEN** the form closes as after a successful save, no conflict screen is shown, and nothing is written again

#### Scenario: The process ended after an edited order was saved and before its form closed

- **GIVEN** the only change to an existing order was to replace its photo with the same image, the order was saved while the app was locked, and the process was ended before the form closed
- **WHEN** the user returns to the app and unlocks it
- **THEN** the form closes as after a successful save, and the order still has its photo

#### Scenario: The process ended before an edited order was written

- **GIVEN** the draft of an existing order was stored while the order was being saved, and the process was ended before the order was written
- **WHEN** the user returns to the app
- **THEN** the form shows the input and can be saved, nothing was saved by itself, and saving updates the order without a conflict

#### Scenario: Another form is not restored

- **GIVEN** the user typed a name in the campaign edit form without saving
- **WHEN** the app process is ended by the system and the user returns to the app
- **THEN** the form shows the saved values only

### Requirement: The order edit form shows a conflict instead of overwriting

When the shared order edit store reports that the order was changed after the edit started, the Android app SHALL show a conflict screen that states that the order was not saved and lists every field that differs with its current content and the content that the user entered. The screen SHALL offer to continue with the latest content, which keeps the fields that the user changed, and to discard the changes of the user. The system back gesture SHALL NOT close the conflict screen. When the order was deleted, or a source order of a merge was changed or deleted, the app SHALL show a message that the change was not saved and SHALL offer only to close the form. When the write fails for another reason, the form SHALL keep the input and SHALL allow saving again; when the reason is a photo whose file cannot be read, the message SHALL ask the user to remove it. The texts SHALL have the same meaning as those of the iOS app.

#### Scenario: Continuing with the latest content

- **GIVEN** the user changed the note of an order, and the charged amount of the same order was changed elsewhere after the form was opened
- **WHEN** the user saves, chooses to continue with the latest content and saves again
- **THEN** the order has the note of the user and the charged amount that was changed elsewhere

#### Scenario: Discarding the changes

- **GIVEN** the conflict screen is shown
- **WHEN** the user chooses to discard the changes
- **THEN** the form closes and the order keeps the content that was changed elsewhere

#### Scenario: The order was deleted

- **GIVEN** the order was deleted elsewhere after the form was opened
- **WHEN** the user saves
- **THEN** a message states that the change was not saved because the order no longer exists, and the only action is to close the form

#### Scenario: A source of a merge was changed

- **GIVEN** the form that confirms a merge is shown, and one of the two source orders was changed elsewhere
- **WHEN** the user saves
- **THEN** no order is merged, a message states that the orders to merge have changed, and the only action is to close the form

### Requirement: The app lock hides ledger content in the recent apps view

While the app lock is enabled, the preview that the system keeps of the app for the recent apps view SHALL NOT show ledger content. This covers the time after the user has left the app; when the user opens the recent apps view directly from the unlocked app, the system shows the running app itself, as it does on iOS.

#### Scenario: Opening the recent apps view

- **GIVEN** the app lock is enabled, the order list was shown, and the user has left the app for the home screen
- **WHEN** the user opens the recent apps view
- **THEN** the app's preview does not show the order list

### Requirement: Android formats amounts, percentages and dates as recorded from iOS

The Android app SHALL format amounts, percentages and dates so that every case of the formatting case table recorded from the iOS formatters gives the recorded text. Amounts and percentages SHALL match the recorded text character by character, and the table SHALL NOT mark an amount or a percentage as a platform difference. A date or time case MAY be marked as an accepted platform difference only when the Android text and the recorded text contain the same runs of digits and the same runs of letters in the same order, so that they differ only in whitespace or punctuation, and only when the table states the Android text and a reason. A date that a shared store reports SHALL be formatted in the time zone that the store reports with it, and a year SHALL be a Gregorian year whatever calendar the device uses. The app SHALL use the English formats when the app language is English and the Traditional Chinese formats otherwise.

#### Scenario: Formatting a recorded amount

- **GIVEN** a case of the formatting case table for an amount in Traditional Chinese
- **WHEN** the Android formatter formats its input
- **THEN** the result equals the recorded text

#### Scenario: An amount marked as a platform difference

- **GIVEN** a case of the formatting case table for an amount or a percentage that is marked as a platform difference
- **WHEN** the formatting tests run
- **THEN** the tests fail and name the case

#### Scenario: A date that differs only in punctuation

- **GIVEN** a date case whose recorded text is `Dec 22` and whose Android text is `Dec. 22`, marked with a reason
- **WHEN** the formatting tests run
- **THEN** the case passes

#### Scenario: A date in a different order

- **GIVEN** a date case whose recorded text is `12/22` and whose Android text is `22/12`, marked with a reason
- **WHEN** the formatting tests run
- **THEN** the tests fail and name the case

#### Scenario: One moment in two time zones

- **GIVEN** an order dated 2026-04-25 16:30 UTC
- **WHEN** its date is formatted for a store that reports Asia/Taipei and for a store that reports UTC
- **THEN** the first text names April 26 and the second names April 25

#### Scenario: A device that uses another calendar

- **GIVEN** the device uses the Republic of China calendar and an order is dated 2026-04-26 14:30 in the time zone of the store
- **WHEN** the order edit form shows its timestamp
- **THEN** the text is 2026/04/26 14:30:00

## MODIFIED Requirements

### Requirement: A corrupted ledger database is never deleted automatically

On launch, the Android app SHALL open an existing shared database without creating one and SHALL run a quick integrity check before the normal interface appears. When a ledger exists and its database is not usable, the app SHALL keep the database files and the photos unchanged and SHALL show the database failure screen instead of an empty ledger. The app SHALL find out that the ledger is not usable before it opens a connection through which the system writes to the file, because the system records the device language in the database file when that language differs from the recorded one.

The app SHALL treat the ledger as damaged when SQLite reports that the file is corrupted or is not a database, when the quick integrity check completes and does not pass, when the database file is missing or has no schema while photo files exist, or when the database file is missing or empty while its write-ahead log has content. A file whose schema version is newer than the app supports SHALL NOT be treated as damaged. The app SHALL treat every other failure to open the file or to complete the check, such as missing storage space, a read or write error or a locked file, as a ledger that cannot be opened this time. A database file that is missing or has no schema and matches none of these conditions belongs to a first launch or an interrupted creation, and the app SHALL create an empty ledger.

When the ledger is damaged, the screen SHALL state that the ledger needs the attention of the user, that some of its contents may be incomplete and that all existing files stay on the device, and SHALL offer a retry as the first option. When the ledger cannot be opened this time, the screen SHALL state that the ledger could not be opened this time and that the files of the ledger and the photos are still on the device, SHALL NOT state that the ledger is damaged, SHALL ask the user to free storage space when it still cannot be opened, and SHALL offer a retry as the first option. These two texts and the name of the button that moves the ledger aside SHALL be the same as on iOS. When the schema version is newer than the app supports, the screen SHALL ask the user to install a newer version of the app and SHALL offer no retry. The screen SHALL NOT suggest uninstalling the app and SHALL NOT mention the system backup, because the app cannot tell what that backup contains. When a retry fails for the same reason or a move does not complete, the screen SHALL state the actual reason and that the operation did not finish, and SHALL announce that statement to screen readers each time. When a confirmed move did not move the directory, that statement SHALL also say that the next launch continues the move and, when a retry is offered, that the retry keeps the original ledger.

Below the retry, when it is offered, the screen SHALL offer a user-confirmed move of the whole ledger directory, with the database files and the photos, to a dated directory under `LedgerMovedAside/` in the app's files directory, after which the app starts with an empty ledger; the confirmation SHALL state that the original files and photos stay on the device and are not deleted, that the original orders do not appear in the new ledger, and that they cannot be brought back in the app. The move SHALL NOT open or read the database that is moved. The app SHALL record the target of the move and the reason before it moves anything, and when the move is interrupted, the next launch SHALL complete it with the same target before it opens a database. When the recorded target and a database file at the original location both exist, the move is complete, and the app SHALL delete the record and SHALL open the ledger as usual, even when the record cannot be deleted. When the user retries before a recorded move has moved the directory, the app SHALL cancel the move by deleting the record, and SHALL NOT open the ledger when the record cannot be deleted or its deletion was not written to the storage device. The app SHALL NOT delete the moved files.

#### Scenario: Launching with a corrupted database file

- **GIVEN** the header of `BuyLedger-shared.db` was overwritten
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger needs attention and may be incomplete and the SHA-256 of the database file is unchanged

#### Scenario: Launching with a damaged page

- **GIVEN** the header of `BuyLedger-shared.db` is intact and the quick integrity check does not pass
- **WHEN** the app is launched
- **THEN** the database failure screen is shown before any order list or customer list appears, and it offers the retry above the move

#### Scenario: The device language changed before a ledger that cannot be used is opened

- **GIVEN** the ledger was last opened with another device language
- **WHEN** the app opens the ledger
- **THEN** the ledger is reported as not usable and the content of the database file is unchanged

##### Example: damaged page

- **GIVEN** the ledger was last opened in Japanese, one table page of `BuyLedger-shared.db` is damaged, and the device language is Traditional Chinese
- **WHEN** the app opens the ledger
- **THEN** the ledger is reported as damaged and every byte of the file is unchanged

##### Example: newer version

- **GIVEN** the ledger was last opened in Japanese, its schema version is one higher than the app supports, and the device language is Traditional Chinese
- **WHEN** the app opens the ledger
- **THEN** the ledger is reported as written by a newer version and every byte of the file is unchanged

#### Scenario: The database file lost its content but photos remain

- **GIVEN** `BuyLedger-shared.db` has 0 bytes and a photo file exists in `OrderPhotos/`
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger needs attention and may be incomplete, no new ledger is created, and the photo file is unchanged

#### Scenario: The database file is missing but photos remain

- **GIVEN** `BuyLedger-shared.db` does not exist and a photo file exists in `OrderPhotos/`
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger needs attention and may be incomplete, no new ledger is created, and the photo file is unchanged

#### Scenario: The ledger cannot be opened this time

- **GIVEN** the system cannot open `BuyLedger-shared.db` and does not report corruption
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger could not be opened this time without calling it damaged, offers the retry above the move, and does not suggest uninstalling the app

#### Scenario: The ledger was written by a newer version

- **GIVEN** the schema version of `BuyLedger-shared.db` is newer than the app supports
- **WHEN** the app is launched
- **THEN** the database failure screen asks the user to install a newer version, offers only the move, does not suggest uninstalling the app, and the database file is unchanged

#### Scenario: Retrying opens the ledger

- **GIVEN** the database failure screen is shown because the ledger could not be opened this time, and the file can be opened again
- **WHEN** the user retries
- **THEN** the app shows the original ledger, and nothing was moved or created

#### Scenario: Retrying fails again

- **GIVEN** the database failure screen is shown because the ledger could not be opened this time
- **WHEN** the user retries and the file still cannot be opened
- **THEN** the screen states that the operation did not finish, announces it to screen readers, and lets the user retry again

#### Scenario: Confirming the move

- **GIVEN** the database failure screen is shown
- **WHEN** the user confirms the move
- **THEN** the database files and the photos are in one dated directory under `files/LedgerMovedAside/`, the SHA-256 of the moved database file is the same as before, and the app shows an empty ledger

#### Scenario: The move is interrupted

- **GIVEN** the user confirmed the move, and the app was terminated either before the ledger directory was moved or after it was moved and before the empty database was created
- **WHEN** the app is launched again
- **THEN** the files are in the recorded target directory, `files/LedgerMovedAside/` holds one dated directory, and the app shows an empty ledger

#### Scenario: The directory could not be moved

- **GIVEN** the ledger could not be opened this time, the user confirmed the move, and the directory could not be renamed
- **WHEN** the user retries and the file still cannot be opened
- **THEN** before the retry the screen states that the next launch continues the move and that a retry keeps the original ledger, and after the retry the record is deleted and the screen no longer states it

#### Scenario: The move finished but its record remains

- **GIVEN** the recorded target directory and a new database file at the original location both exist
- **WHEN** the app is launched
- **THEN** the record is deleted, the new ledger is opened, and nothing is moved again

### Requirement: Both platforms start the shared modules from one module list

The shared modules SHALL be registered for dependency injection through the one entry point of the bridge module, which combines the shared module list with the platform bindings it is given. The iOS entry point and the Android application SHALL both call that entry point and SHALL add only their own platform bindings to it. The Android application SHALL NOT register the iOS-only modules, the legacy importer or a write-back. The Android app SHALL create every shared store through the bridge module, so that the dependencies of a store are listed in one place for both platforms. Every platform capability that the shared modules depend on SHALL have a working Android binding, and no binding that only reports its capability as unavailable SHALL remain in the Android app. The bridge module SHALL require every platform capability from the Android app, so that an app that leaves one out does not compile.

#### Scenario: Verifying the Android graph

- **WHEN** the unit test of the bridge module starts the shared modules with the production Android platform module and creates each shared store once
- **THEN** every store is created, and leaving out the registration of one platform capability makes the test fail and names the missing type

#### Scenario: A platform capability is not supplied

- **WHEN** the Android app builds its platform bindings without one of the platform capabilities
- **THEN** the app does not compile

#### Scenario: Creating every store with the production bindings

- **WHEN** an instrumented test creates each shared store once from an isolated environment that uses the production Android platform bindings, and closes it
- **THEN** every store is created

#### Scenario: No temporary binding remains

- **WHEN** the Android app sources are searched for the package of the temporary unavailable bindings
- **THEN** the package does not exist

#### Scenario: The iOS entry point

- **WHEN** the iOS simulator test starts the shared modules and resolves every accessor
- **THEN** every accessor resolves

### Requirement: A screen holds its shared store across configuration changes

Each Android screen SHALL obtain its shared store through a holder that belongs to its navigation entry and survives configuration changes. Two entries of the same screen type SHALL have separate stores. The screen SHALL collect the store state with lifecycle awareness and SHALL take the store outputs only while it is at least started; an output sent while the screen is not started SHALL be delivered once after the screen is started again. The store SHALL be closed exactly once when its navigation entry is removed from the back stack. Outputs that the screen has not taken by then SHALL be taken before the store is closed and SHALL be handled once after it is closed, in the same way as an output that the screen receives. A write that is in progress when the store is closed SHALL NOT be cancelled, and neither closing a screen nor moving the app to the background SHALL wait for it. Switching tabs SHALL keep the back stacks and the stores of the other tabs. A form, a sheet or a dialog that has its own store SHALL be an entry of the back stack and SHALL follow the same rules. A confirmation, a notice, a filter sheet, a picker or a form that only shows a part of the state of its screen SHALL NOT be an entry of the back stack and SHALL NOT have a store of its own.

The four tab root screens, which are the overview, the order list, the campaign list and the analytics, are the exception. The stores of the four tab root screens SHALL be held by the app coordinator, SHALL be created once the ledger is available, and SHALL be closed after every navigation entry has been closed. They SHALL exist whether or not the user has opened their tab, and their outputs SHALL be taken while the app is at least started, even when another screen covers them. When the ledger is no longer available, every tab SHALL return to its root screen before these stores are closed.

#### Scenario: Rotating the customer list

- **GIVEN** the customer list is shown
- **WHEN** the device is rotated
- **THEN** the same store instance keeps serving the screen and no new load is started

#### Scenario: Leaving a screen

- **WHEN** the navigation entry of a screen is removed from the back stack
- **THEN** its store is closed once

#### Scenario: Leaving a screen with an output that was not taken

- **GIVEN** a test screen whose store sent an output that the screen has not taken
- **WHEN** the navigation entry of the screen is removed from the back stack
- **THEN** the coordinator handles that output exactly once, after the store is closed

#### Scenario: A write that finishes after the screen was left

- **GIVEN** a test screen whose store started a write that has not finished
- **WHEN** the navigation entry of the screen is removed and the write then succeeds
- **THEN** the written content is in the ledger, and no notice is shown

#### Scenario: Two entries of the same screen type

- **GIVEN** two entries of the same test screen type with different arguments on the back stack
- **WHEN** the top entry sends an intent
- **THEN** only the store of the top entry receives it, and the two stores are different instances

#### Scenario: An output sent while the app is in the background

- **GIVEN** a screen whose store sends an output while the app is in the background
- **WHEN** the app returns to the foreground
- **THEN** the screen receives that output once

#### Scenario: Switching tabs

- **GIVEN** a tab whose back stack has two entries
- **WHEN** the user switches to another tab and back
- **THEN** the back stack still has two entries and the stores are the same instances

#### Scenario: Rotating while a sheet is open

- **GIVEN** a test sheet with its own store is open
- **WHEN** the device is rotated
- **THEN** the sheet is still open and the same store instance keeps serving it

#### Scenario: Closing a sheet with the back gesture

- **GIVEN** a test sheet whose store sent an output that was not taken
- **WHEN** the user closes the sheet with the back gesture
- **THEN** the coordinator handles that output exactly once and the store is closed once

#### Scenario: A campaign passes its close date before its tab is opened

- **GIVEN** a campaign that is still open has a close date of yesterday
- **WHEN** the app is launched and the user stays on the overview
- **THEN** the campaign is closed in the ledger, and the overview does not list it as open

#### Scenario: Opening the orders of a customer before the orders tab was opened

- **GIVEN** the user has not opened the orders tab since the launch, and a date filter of the order list is set
- **WHEN** the user selects a customer in the customer list
- **THEN** the orders tab shows only the orders of that customer, with the customer name as the search text and without the date filter

#### Scenario: Closing the app while a form is open

- **GIVEN** the order edit form is open and its store has an output that was not taken
- **WHEN** the activity ends
- **THEN** the store of the form is closed and its output is handled before the stores of the tab root screens are closed, each of them once

### Requirement: A write that fails after its screen was closed is reported once

When a write fails after its screen was closed, the Android app SHALL show one notice above the current screen that an action of the screen that was just left did not finish, and the notice SHALL name both possibilities: the change was not saved, or the reminder is still in the calendar. The notice SHALL be shown by the root of the app and not by a screen, SHALL wait until no form, sheet, dialog or menu is open in any tab, including those that are not entries of a back stack, and the app is not locked, SHALL combine all failures that were not reported yet into one notice, and SHALL NOT contain a name or an amount. After the user dismisses the notice, the reported failures SHALL NOT be shown again, and a failure that happens while the notice is shown SHALL be reported by another notice.

#### Scenario: One write fails after the screen was left

- **GIVEN** a test screen whose store started a write, and the navigation entry of that screen was removed
- **WHEN** the write fails
- **THEN** the notice is shown once above the current screen, and it is not shown again after it is dismissed

#### Scenario: Two writes fail while a sheet is open

- **GIVEN** a sheet is open, and two writes of screens that were already left fail
- **WHEN** the user closes the sheet
- **THEN** one notice is shown for both failures

#### Scenario: Another write fails while the notice is shown

- **GIVEN** the notice for one failure is shown
- **WHEN** another write of a screen that was already left fails, and the user dismisses the notice
- **THEN** a notice is shown for the second failure

#### Scenario: A write fails while a confirmation is open

- **GIVEN** a confirmation that is not an entry of the back stack is shown, and a write of a screen that was already left fails
- **WHEN** the user closes the confirmation
- **THEN** the notice is shown after the confirmation is closed and not before
