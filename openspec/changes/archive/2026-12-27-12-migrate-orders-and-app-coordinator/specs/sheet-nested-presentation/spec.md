## Purpose

本規格涵蓋 sheet 疊層情境下的具體呈現方式，包括 sheet 內揀選器改以推入導覽呈現、新增子編輯器避免第三層 sheet、頂層單一 sheet 揀選器的保留、媒體檢視器不疊第二張 sheet、多步驟 sheet 後續步驟使用返回鍵。不涵蓋 `navigation-path-integrity` 所訂的同一時間僅一層模態、單一目的地單一路徑等一般性導覽規則。

## MODIFIED Requirements

### Requirement: Present media viewers as full-screen modals

Read-only media viewers opened from within an editing form SHALL NOT be presented as a second sheet stacked on the editor. On iOS the order editor's photo viewer SHALL be pushed onto the navigation stack of the editor sheet, as `navigation-path-integrity` requires, so that no second modal exists.

#### Scenario: Photo viewer opens without a second sheet on iOS

- **WHEN** the user taps a photo thumbnail inside the order editor sheet of the iOS app
- **THEN** the photo viewer is pushed onto the navigation stack of the sheet, not presented as a second sheet stacked on the editor, and its back control returns to the editor




---

### Requirement: Preserve top-level single-sheet picker presentation

The shared option picker component SHALL retain its self-contained sheet presentation (its own navigation stack and cancel control) when it is opened from the quote or exchange-rate screen. Making the picker embeddable for push navigation SHALL NOT change the appearance or interaction of these top-level single-sheet call sites. The settings screen SHALL instead push the picker onto the navigation stack that shows the settings screen, where the system Back control replaces the cancel control.

#### Scenario: Quote and exchange-rate pickers are self-contained sheets

- **WHEN** the user opens a currency, order source, payment method, or fee item picker from the quote screen, or a currency picker from the exchange-rate screen
- **THEN** the picker is presented as a single self-contained sheet with its own cancel control

#### Scenario: The settings picker is pushed

- **WHEN** the user opens the default currency picker from the settings screen
- **THEN** the picker is pushed onto the current navigation stack with a Back control, and no sheet is presented




---
