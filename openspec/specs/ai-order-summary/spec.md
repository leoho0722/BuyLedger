# ai-order-summary Specification

## Purpose

TBD - created by archiving change 'ai-product-summary'. Update Purpose after archive.

## Requirements

### Requirement: AI summary entry point gated by setting

The orders list SHALL present an "AI summary" toolbar action on iOS and iPadOS, placed alongside the existing new-order action. The action SHALL be disabled when the currently filtered orders list is empty. When activated, the system SHALL read the `useAiSummary` setting and branch: if enabled, it SHALL present the streaming summary sheet; if disabled, it SHALL present a prompt alert.

#### Scenario: Activate with AI summary enabled

- **WHEN** the user activates the AI summary action and `useAiSummary` is enabled
- **THEN** the system presents the streaming summary sheet and begins summarizing the filtered list's product details

#### Scenario: Activate with AI summary disabled

- **WHEN** the user activates the AI summary action and `useAiSummary` is disabled
- **THEN** the system presents a prompt alert instead of the sheet, and does not call the AI service

#### Scenario: Empty filtered list

- **WHEN** the currently filtered orders list contains no orders
- **THEN** the AI summary action is disabled

---
### Requirement: Streaming Markdown summary sheet

When AI summary is enabled, the system SHALL stream the summary from the configured AI provider's chat streaming API through the LKAIKit chat client and render the summary as Markdown that updates incrementally as content streams in. The summary content SHALL be produced in Traditional Chinese. Rendered Markdown SHALL display block structure including headings and lists, not only inline styles. While streaming, the sheet SHALL indicate progress; on completion it SHALL show the full rendered summary.

The stream SHALL be bounded by an overall duration limit of 30 seconds in production, in addition to any idle timeout the request layer provides. A response that keeps producing content slowly SHALL NOT be able to hold the sheet indefinitely. On reaching the limit the system SHALL stop the stream and present what was received together with a statement that the summary was cut short, rather than discarding the partial content or continuing to wait.

When the stream completes, or reaches the overall duration limit, without having received any content other than whitespace, the sheet SHALL stop the progress indication and present the failure state with a retry action instead of an empty summary or a statement that the summary was cut short.

#### Scenario: Streaming renders incrementally

- **WHEN** the summary sheet is presented and the service streams Markdown content
- **THEN** the sheet appends each streamed chunk to the displayed summary and re-renders the Markdown as it grows

#### Scenario: Stream completion

- **WHEN** the service signals the stream is done
- **THEN** the sheet shows the complete rendered Markdown summary and stops the progress indication

#### Scenario: Cancel by dismissing the sheet

- **WHEN** the user dismisses the summary sheet while streaming is in progress
- **THEN** the system cancels the in-flight stream and underlying network request without surfacing an error

#### Scenario: Overall 30-second duration limit ends a slow stream

- **WHEN** a stream keeps producing content past the 30-second overall duration limit
- **THEN** the system stops the stream, keeps the content received so far, stops the progress indication, and states that the summary was cut short

#### Scenario: A stream that ends without content shows a failure

- **WHEN** the stream completes, or reaches the 30-second overall duration limit, without having received any content other than whitespace
- **THEN** the sheet stops the progress indication and shows the failure state with a retry action instead of an empty summary


<!-- @trace
source: ai-summary-lkaikit-provider
updated: 2026-11-25
code:
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersContainerPlanCategoriesTests.swift
  - apps/ios/BuyLedgerTests/Features/AISummary/AISummaryServiceTests.swift
  - apps/ios/BuyLedgerTests/Features/AISummary/AISummaryServiceTransportTests.swift
  - apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureAISummaryProjectionTests.swift
  - apps/ios/BuyLedger/Features/AISummary/Presentation/Root/AISummaryView.swift
  - apps/ios/BuyLedger.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/settingsView_開啟AI摘要與生物辨識_顯示對應列.1.png
  - apps/ios/BuyLedger/Features/AISummary/Domain/AISummaryProvider.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureTests.swift
  - apps/ios/BuyLedgerTests/Core/Storage/AppConfigurationStoreTests.swift
  - apps/ios/BuyLedger/Resources/Info.plist
  - apps/ios/BuyLedger/Features/Settings/Domain/SettingsSnapshot.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureAISummaryProjectionTests.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Requests.swift
  - apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
  - apps/ios/BuyLedger/Features/Settings/Data/SettingsService.swift
  - apps/ios/BuyLedgerTests/Features/AISummary/AISummaryServiceTestSupport.swift
  - apps/ios/BuyLedger/Features/AISummary/Presentation/Root/AISummaryFeature.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureRelaysTests.swift
  - apps/ios/BuyLedgerTests/Features/Settings/SettingsFeatureTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/settingsView_預設偏好_顯示版本與偏好列.1.png
  - apps/ios/CLAUDE.md
  - apps/ios/README.md
  - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsView.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureLoadAndSummaryTests.swift
  - apps/ios/BuyLedger/Resources/Config.example.xcconfig
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureDeepLinksTests.swift
  - apps/ios/BuyLedger/App/Testing/TestDoubles/BLUITestStubs.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedgerTests/Mocks/MockChatURLProtocol.swift
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsFeature.swift
  - apps/ios/BuyLedgerTests/Features/Settings/SettingsFeatureAppLockTests.swift
  - apps/ios/BuyLedger/Features/Orders/Domain/OrderAISummarySettings.swift
  - apps/ios/BuyLedgerTests/Features/AISummary/AISummaryFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/OrdersFeature.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureFailureTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Settings/SettingsServiceTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersContainerPlanRequestPresentationTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotSharedTests.swift
-->

---
### Requirement: Summary input scope is the filtered list's product details

The summary input SHALL be derived from the product details (item name, quantity, unit price with currency, and category) of the orders in the currently filtered list. When a category filter is active, the input SHALL be limited to the orders that contain at least one selected category, because the filtered list itself is already scoped to the selected category set, and the prompt SHALL state every selected category as the filtered scope. The system SHALL NOT include fabricated data not present in the orders.

#### Scenario: No category filter active

- **WHEN** no category filter is active
- **THEN** the summary input covers the product details of all orders in the current filtered list
- **AND** the prompt states that it covers every category of the current list

#### Scenario: Category filter active

- **WHEN** a category filter with one or more selected categories is active
- **THEN** the summary input covers only the product details of the orders in the filtered list, matching the filtered list
- **AND** the prompt names every selected category as the filtered scope

##### Example: scope text for selected categories

| Selected categories | Scope stated in the prompt |
| --- | --- |
| none | covers every category of the current list |
| {"美妝"} | filtered categories: 美妝 |
| {"書籍", "美妝"} | filtered categories: 美妝、書籍 (names ordered with a locale-aware standard comparison) |


<!-- @trace
source: order-filter-sheet-redesign
updated: 2026-10-19
code:
  - apps/ios/BuyLedgerTests/OrdersContainerPlanTests+Categories.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+ClearFilterPresentation.swift
  - apps/ios/BuyLedgerTests/OrdersFeaturePerformanceTests+FilterSheet.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+CategoryPickerRoot.swift
  - apps/ios/BuyLedgerTests/OrderCategoryPickerFeatureTests+Dismissal.swift
  - apps/ios/BuyLedgerTests/OrderCategoryPickerFeatureTests+Groups.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests+DetailNavigation.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/CLAUDE.md
  - apps/ios/BuyLedgerTests/OrderCategoryGroupsTests+Expansion.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterPreviewFixtures.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrderFilterEmptyStates/orderCategoryPickerSheet_搜尋無符合類別_符合基準圖.1.png
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderFilterSheetTests+Assertions.swift
  - apps/ios/BuyLedgerTests/CampaignIntegrationTests.swift
  - apps/ios/BuyLedgerTests/OrderCategoryGridTests.swift
  - apps/ios/BuyLedgerTests/OrderEditFeatureTests+Campaigns.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+FilterLabels.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+FilterSummary.swift
  - apps/ios/BuyLedgerTests/BLUITestSeedDataTests+CategoryFilter.swift
  - apps/ios/BuyLedger/Features/Orders/OrderFilterSelection.swift
  - apps/ios/BuyLedgerTests/OrderFilterFeatureTests+Categories.swift
  - apps/ios/BuyLedgerTests/OrderFilterFeatureTests+Clear.swift
  - apps/ios/BuyLedgerUITests/Screens/OrdersScreen+CategoryPicker.swift
  - apps/ios/BuyLedgerTests/CampaignIntegrationTests+Fixtures.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterSheet.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+CategoryPicker.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests+Orders.swift
  - apps/ios/BuyLedgerTests/OrderCategoryPickerFeatureTests+Selection.swift
  - apps/ios/BuyLedgerUITests/Support/AppNavigator.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersView.swift
  - apps/ios/BuyLedgerTests/OrdersFilterOperationsTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderFilterSheetLargeTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests+OrderFilterEmptyStates.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterDateSection.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterPaymentMethodSection.swift
  - apps/ios/BuyLedger/Features/Orders/OrderCategoryGroups.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrderFilterEmptyStates/ordersView_寬版無付款方式與類別_符合基準圖.1.png
  - apps/ios/BuyLedger/Features/Orders/Components/OrderCategoryGrid.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderRegularClearFiltersTests.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests+DeepLinks.swift
  - apps/ios/BuyLedgerUITests/Screens/OrdersScreen+FilterSheet.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedProfile.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersListQuery.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+Selection.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+Orders/ordersView_大尺寸iPhone橫向_顯示單欄清單與整合篩選鈕.1.png
  - apps/ios/BuyLedgerUITests/Screens/OrdersScreen+RegularFilters.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests+OrderFilters.swift
  - apps/ios/BuyLedger/Features/Orders/OrderFilterFeature.swift
  - apps/ios/BuyLedger/Features/Orders/OrderFilterConfirmations.swift
  - apps/ios/BuyLedgerUITests/Screens/OrdersScreen+CategoryReveal.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrderCategoryGrid/orderCategoryGrid_長名稱同列等高_符合基準圖.1.png
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Chips/BLFilterChip.swift
  - apps/ios/BuyLedgerTests/OrderCategoryGroupsTests+Display.swift
  - apps/ios/BuyLedgerTests/OrderFilterFeatureTests+Queries.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+FilterPending.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+Orders/ordersView_寬版多選模式_顯示選取列.1.png
  - apps/ios/BuyLedger/Features/App/RootFeature.swift
  - apps/ios/BuyLedgerTests/OrdersFeaturePerformanceTests.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+CategoryPickerSync.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests+Patterns.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedData+CategoryFilter.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrderCategoryGrid/orderCategoryGrid_無障礙字級單欄_符合基準圖.1.png
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedData+CategoryFilterLarge.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFormatters.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersRegularListColumn.swift
  - apps/ios/BuyLedgerTests/OrderEditCampaignOptionsTests.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests+Campaigns.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedData.swift
  - apps/ios/BuyLedgerTests/OrderFilterFeatureTests+Search.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersCompactView.swift
  - apps/ios/BuyLedger/Features/Orders/OrderListFeature.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrdersBaseline/ordersView_寬版選取含成本明細訂單_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+Destination.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderCategoryPickerTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderListFeature+Destination.swift
  - apps/ios/BuyLedger.xcodeproj/project.pbxproj
  - apps/ios/BuyLedgerTests/OrderCategoryPickerFeatureTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+Orders/ordersCompactView_一般訂單清單_符合基準圖.1.png
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderFilterSheetTests.swift
  - apps/ios/BuyLedgerTests/OrdersQueryTests.swift
  - apps/ios/BuyLedgerTests/OrderSummaryPromptTests.swift
  - apps/ios/BuyLedgerTests/OrdersFeatureTests.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+FilterSheet.swift
  - apps/ios/BuyLedgerTests/OrderListSnapshotSourceScanTests.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+Snapshot.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests+SharedCampaignScenarios.swift
  - apps/ios/BuyLedgerTests/OrderFilterFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderCategoryPickerSheet.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrdersBaseline/orderFilterSheet_已選日期類別付款方式_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/OrderCategoryPickerFeatureTests+Search.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+FilterDelegates.swift
  - apps/ios/BuyLedger/Features/Orders/OrderListInteraction.swift
  - apps/ios/BuyLedgerTests/OrderCategoryGroupsTests.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+CategoryPickerApply.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderCategoryFilterRows.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+ClearFilterFixtures.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests+NewOrderOptions.swift
  - apps/ios/BuyLedgerTests/SnapshotTests+OrderCategoryGrid.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderPaymentMethodMenuTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderSummaryPrompt.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+Filters.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests+Scanner.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests+CampaignLoading.swift
  - apps/ios/BuyLedgerTests/SnapshotTests+OrdersBaseline.swift
  - apps/ios/BuyLedgerTests/OrdersFilterOperationsTests+FilterSheet.swift
  - apps/ios/BuyLedger/Features/Orders/OrderCategoryPickerFeature.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+Presentation.swift
  - apps/ios/BuyLedgerTests/OrdersSearchCancellationTests.swift
  - apps/ios/README.md
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+Orders/ordersCompactView_多選模式_顯示勾選與工具列.1.png
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Chips/BLFilterChipLabel.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+Dates.swift
  - apps/ios/BuyLedgerTests/OrdersFilterOperationsTests+ClearFilters.swift
  - apps/ios/BuyLedger/Features/Orders/OrderListDestinationOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterCategorySection.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests+SharedCampaigns.swift
  - apps/ios/BuyLedgerTests/OrdersQueryTests+Categories.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditFeature.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrdersBaseline/orderFilterSheet_已收單展開含長名稱_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/CampaignIntegrationTests+Delete.swift
  - apps/ios/BuyLedgerTests/OrderListFeatureTests+ClearFilters.swift
  - apps/ios/BuyLedgerTests/OrdersFilterOperationsTests+FilteredOrders.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFilterOperations.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+Orders/ordersCompactView_長內容訂單清單_避免撐寬版面.1.png
  - apps/ios/BuyLedgerTests/OrdersFeatureTests+LoadAndSummary.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderCategoryPickerLargeTests.swift
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+Orders.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrderCategoryGrid/orderCategoryGrid_單一類別保留一欄寬_符合基準圖.1.png
  - apps/ios/BuyLedger/Features/Orders/OrdersQuery.swift
  - apps/ios/BuyLedger/Features/Orders/OrderListSnapshot.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrderFilterEmptyStates/orderFilterSheet_搜尋無符合類別_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests+OrderCategoryGrid/orderCategoryGrid_欄數減一_符合基準圖.1.png
  - apps/ios/BuyLedgerUITests/Support/PlatformScope.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersContainerPlan+Requests.swift
  - apps/ios/BuyLedgerTests/OrderCategoryGroupsTests+EntryPoint.swift
  - apps/ios/BuyLedgerTests/CampaignIntegrationTests+Rename.swift
-->

---
### Requirement: Disabled-state prompt alert with deep link to settings

When AI summary is disabled, the prompt alert SHALL present two actions: a left "close" action that dismisses the alert, and a right "go to settings" action. Activating the right action SHALL navigate the user to the settings page where the toggle lives. On iOS and iPadOS this SHALL switch to the more tab and push the settings page.

#### Scenario: Close the prompt

- **WHEN** the user activates the left "close" action
- **THEN** the alert is dismissed and no navigation occurs

#### Scenario: Navigate to settings (iOS / iPadOS)

- **WHEN** the user activates the right "go to settings" action on iOS or iPadOS
- **THEN** the app switches to the more tab and pushes the settings page

---
### Requirement: AI summary setting and model configuration

The settings page SHALL provide a toggle that persists whether AI summary is enabled. The system SHALL persist the AI summary provider together with a model name for that provider, defaulting to the default provider and that provider's default model. No build SHALL present a control to change the provider in this version.

In every build the settings page SHALL provide a control to choose the model from the menu that the backend provides for the selected provider, and SHALL show each model with the display name of the menu. A Debug build SHALL additionally accept a custom model name. The app SHALL keep the last menu it received and SHALL request it again when the settings page or the AI summary sheet needs it and the stored menu is older than 24 hours; when that request fails, the stored menu SHALL stay in use. The summary sheet SHALL request the menu at the same time as the credential and SHALL wait for it at most five seconds. After that it SHALL choose the model as if the request had failed, and a menu that arrives later SHALL be stored for the next use. When no menu has ever been received, the settings page SHALL show the model in use and an unavailable state with a retry action instead of a list of models from the source code. A provider in the menu that the installed version does not support SHALL be ignored.

The default model of a provider SHALL be the default model of the menu, or the built-in default model of the app while no menu has been received. A model equal to the default model SHALL be stored as following the default rather than as a fixed name, so that a later change of the default model applies to installations where the user never chose another model. When a stored model name is not in the received menu, a Release build SHALL use the default model and SHALL keep the stored name unchanged, and a Debug build SHALL use the stored name. While no menu has been received, the stored model name SHALL be used. A stored model name SHALL be used only together with the provider it was saved with. When no provider is stored, as for values written before providers were introduced, or the stored provider is not a supported provider, the system SHALL use the default provider and its default model and SHALL NOT send the stored model name to any provider.

Renaming the code identifiers that hold these settings SHALL NOT change the keys under which they are stored, so that a value persisted by an earlier version is still read after an update.

#### Scenario: Toggle persists across launches

- **WHEN** the user changes the AI summary toggle
- **THEN** the new value is persisted and restored on the next launch

#### Scenario: Choosing a model from the backend menu

- **GIVEN** the menu contains `claude-haiku-5-5`, `claude-sonnet-5-6` and `claude-opus-5-6`, and its default model is `claude-sonnet-5-6`
- **WHEN** the user opens the model control on the settings page of a Release build and chooses the entry for `claude-haiku-5-5`
- **THEN** the control lists exactly these three models with the display names of the menu, the choice persists across launches, and the next summary request uses `claude-haiku-5-5`

#### Scenario: A custom model is available only in Debug

- **WHEN** the model control is opened in a Debug build and in a Release build
- **THEN** only the Debug build offers an entry for a custom model name

#### Scenario: The menu has never been received

- **WHEN** the user opens the settings page and the backend has never returned a menu
- **THEN** the page shows the model in use and an unavailable state with a retry action, and lists no other models

#### Scenario: The menu cannot be refreshed

- **GIVEN** a menu was received two days ago
- **WHEN** the user opens the settings page and the request for the menu fails
- **THEN** the model control lists the models of the stored menu

#### Scenario: The menu does not arrive while a summary is requested

- **GIVEN** the stored menu is two days old, the stored model is `claude-haiku-5-5`, and a usable credential is in memory
- **WHEN** the user opens the AI summary sheet and the backend does not answer the request for the menu
- **THEN** the summary is requested at most five seconds later with the model that the stored menu gives for `claude-haiku-5-5`

#### Scenario: A toggle saved before an identifier rename is still read

- **WHEN** the AI summary toggle was turned on by a version that used a different code identifier for it, and the app is updated
- **THEN** the toggle is still on after the update, because the stored key did not change

#### Scenario: A model saved before providers existed is not sent to the new provider

- **WHEN** the stored settings contain a model name but no provider, and the settings are read
- **THEN** the provider is the default provider and the model is that provider's default model

##### Example: the model a summary uses

| Stored provider | Stored model | Received menu (default first) | Build | Model used |
| --------------- | ------------ | ----------------------------- | ----- | ---------- |
| never written | never written | none | any | `claude-sonnet-5-6` |
| never written | `gemma4:31b-cloud` | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-sonnet-5-6` |
| `anthropic` | empty | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-sonnet-5-6` |
| `anthropic` | empty | `claude-haiku-5-5`, `claude-sonnet-5-6` | any | `claude-haiku-5-5` |
| `anthropic` | `claude-haiku-5-5` | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-haiku-5-5` |
| `anthropic` | `claude-haiku-5-5` | none | any | `claude-haiku-5-5` |
| `anthropic` | `claude-opus-5-5` | `claude-sonnet-5-6`, `claude-haiku-5-5` | Release | `claude-sonnet-5-6`, the stored name stays |
| `anthropic` | `claude-opus-5-5` | `claude-sonnet-5-6`, `claude-haiku-5-5` | Debug | `claude-opus-5-5` |
| `retired-provider` | `some-model` | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-sonnet-5-6` |

#### Scenario: Saving settings writes the provider with the model

- **WHEN** the settings are saved with a provider and a model
- **THEN** the provider is persisted, and the model is persisted as following the default when it equals the default model, otherwise as the chosen name

##### Example: stored values after saving with the default model `claude-sonnet-5-6`

| Saved provider | Saved model | Stored provider | Stored model |
| -------------- | ----------- | --------------- | ------------ |
| `anthropic` | `claude-sonnet-5-6` | `anthropic` | empty (follows the default) |
| `anthropic` | `claude-haiku-5-5` | `anthropic` | `claude-haiku-5-5` |

---
### Requirement: Failure handling shows empty/error state without fake data

When a summary cannot be produced, because the credential cannot be obtained, the provider rejects it, a transport error occurs, or a non-success HTTP status is returned, the sheet SHALL present a failure state with a retry action and SHALL NOT display fabricated summary content.

Obtaining the credential, including the App Check token, SHALL take at most 20 seconds before the sheet shows a connection problem. The time spent on obtaining the credential and the model menu SHALL NOT count towards the overall duration limit of the stream. A failure to obtain the credential SHALL be shown with the category of the networking layer: an app verification failure as such, a transport failure as a connection problem, a status code as a server error with that code, and an unreadable response as a response that could not be parsed.

The backend can stop issuing credentials to an app version. When the menu that the app obtained contains no provider that the app supports, or the backend answers the request for a credential with status 400 and the code `unsupported_provider` or with a type that the app does not know, the sheet SHALL state that the summary is not available, SHALL NOT offer retry, and SHALL NOT send a request with a credential in memory. This SHALL NOT affect a user who saved their own key: `api-key-handling` defines which key the summary uses, and the model SHALL be the one that the user chose or else the built-in default model of the app.

Failures reported by the chat client SHALL map to the sheet's existing failure categories: an invalid credential or a permission failure SHALL be shown as an authentication failure; an exhausted quota as quota exhaustion; rate limiting as a server error with status 429; an unavailable service as a server error with its status code; a network failure as a connection problem; an unreadable response as a response that could not be parsed; and a rejected request, a refusal, or a chat client failure that the app does not recognize as a service error with a short code. An error that does not come from the chat client SHALL be shown as a general failure without a code. An issued credential that the AI provider rejects as invalid SHALL first be replaced as `api-key-handling` requires; the authentication failure SHALL be shown only when the backend returns the rejected credential again or the AI provider rejects the new one too, and a failure of the replacement itself SHALL be shown like any failure to obtain the credential. A cancelled stream SHALL end without surfacing an error.

#### Scenario: The backend cannot be reached and no credential is in memory

- **WHEN** the user opens the summary sheet, no usable credential is in memory, and the backend does not answer within 20 seconds
- **THEN** the sheet shows a failure state indicating a connection problem, offers retry, and sends no request to the AI provider

#### Scenario: The device does not support app verification

- **WHEN** the user opens the summary sheet, no usable credential is in memory, and App Check provides no token
- **THEN** the sheet shows a failure state stating that the app could not be verified, offers retry, and sends no request to the AI provider

#### Scenario: The backend no longer serves this app version

- **GIVEN** a usable credential is in memory
- **WHEN** the user opens the summary sheet and the menu of the backend contains only the provider `example-provider`
- **THEN** the sheet states that the summary is not available, offers no retry, and sends no request to the AI provider

#### Scenario: Obtaining the credential takes several seconds

- **GIVEN** the backend needs six seconds to issue the credential
- **WHEN** the AI provider then streams content for 28 seconds and completes
- **THEN** the sheet shows the complete summary without a statement that it was cut short

#### Scenario: Service or transport error

- **WHEN** the service returns an authentication failure, a non-success status, or a transport error occurs
- **THEN** the sheet shows a failure state with a friendly message and a retry action, and no partial fabricated content is presented as success

##### Example: failure while obtaining the credential

| Failure | Failure shown by the sheet |
| ------- | -------------------------- |
| App Check provides no token | app verification failed |
| the backend rejects the renewed token | app verification failed |
| no connection, or 20 seconds have passed | connection problem |
| status 400 with the code `unsupported_provider` | summary not available, without retry |
| status 200 with a `credentialType` that the app does not know | summary not available, without retry |
| status 429 | server error (429) |
| status 503 | server error (503) |
| the response cannot be read or the sealed credential cannot be opened | response could not be parsed |

##### Example: chat client failure mapping

| Chat client failure | Failure shown by the sheet |
| ------------------- | -------------------------- |
| invalid credential, and the backend returned the same one | AI service authentication failed |
| invalid credential, and the backend cannot be reached for another one | connection problem |
| permission denied | AI service authentication failed |
| quota exceeded | API quota exhausted |
| rate limited | server error (429) |
| service unavailable with status 529 | server error (529) |
| network failure | connection problem |
| unreadable response | response could not be parsed |
| invalid request | service error (invalid_request) |
| refused | service error (refused) |
| an error that does not come from the chat client | summary failed, without a code |
| cancelled | no failure; the stream ends |

---
### Requirement: AI summary provider is a configured value with a single extension point

The AI summary SHALL be produced by an AI provider selected from a closed list of supported providers, together with a model name for that provider. Each supported provider SHALL define its identifier, which is also the provider identifier of the backend, and its built-in default model. The selectable models SHALL come from the backend. The credential SHALL be the API key that the user saved for the selected provider, or the credential that the backend issues when the user saved none, as `api-key-handling` defines; which of the two is used SHALL NOT change the selectable models. The summary request SHALL be sent through a provider-neutral chat client built for the selected provider and the type of the credential. Supporting an additional provider SHALL require adding it to the provider list, to the client construction for providers and to the backend, and SHALL NOT require changing the state handling or the view of the summary sheet. In this version the only supported provider SHALL be Anthropic, with identifier `anthropic` and built-in default model `claude-sonnet-5-6`.

The request for the selected provider SHALL carry the summary prompt as a single user message, SHALL carry the selected model, and SHALL carry its credential only in a request header, never in the request URL.

#### Scenario: The default configuration summarizes with Claude Sonnet 5.6

- **GIVEN** the menu of the backend names `claude-sonnet-5-6` as the default model of `anthropic`, and the user has saved no key of their own
- **WHEN** the user has never chosen a provider or model and opens the AI summary sheet
- **THEN** the summary request is sent to Anthropic with model `claude-sonnet-5-6`, the prompt as the only user message, and the issued access token as a bearer token in the `Authorization` header

#### Scenario: The summary sheet passes the configured provider and model

- **GIVEN** the user has saved no key of their own
- **WHEN** the orders tab presents the AI summary sheet while the settings hold provider `anthropic` and model `claude-haiku-5-5`
- **THEN** the sheet requests the summary from provider `anthropic` with model `claude-haiku-5-5` and uses the credential issued for `anthropic`

#### Scenario: A user's own key with a model of the menu

- **GIVEN** the user saved their own key for `anthropic` and chose `claude-haiku-5-5` from the menu of the backend
- **WHEN** the user opens the AI summary sheet
- **THEN** the summary request is sent to Anthropic with model `claude-haiku-5-5` and the user's own key in the API key header of the provider, and the settings page offers the same models as before the key was saved

#### Scenario: The backend offers a provider that this version does not support

- **WHEN** the received menu contains the providers `anthropic` and `other`
- **THEN** the settings page offers the models of `anthropic`, shows nothing of `other`, and reports no failure
