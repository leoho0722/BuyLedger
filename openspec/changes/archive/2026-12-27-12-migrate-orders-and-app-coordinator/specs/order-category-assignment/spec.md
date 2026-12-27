## MODIFIED Requirements

### Requirement: Renaming a category cascades into order category lists

When a category is renamed, the system SHALL replace every occurrence of the old name inside each order's category list, in the same transaction as the category itself, and a screen that shows stored orders SHALL show the new name once it has applied the read that follows the write.

#### Scenario: Cascade rename inside a multi-category order

- **WHEN** the category "beauty" is renamed to "cosmetics" and an order has categories ["beauty", "snacks"]
- **THEN** that order's stored categories become ["cosmetics", "snacks"], and the order list shows them once it has applied the read that follows the write



---
