## MODIFIED Requirements

### Requirement: Plural variations handled by String Catalog substitutions

When a localized message varies based on a numeric quantity, the variations SHALL be defined in the String Catalog: as plural variations of the text when it contains one quantity, and as plural substitutions when it contains several. Every English text that joins a quantity with a countable noun SHALL have a singular and a plural form. Production code MUST NOT use conditional branches (such as `if count == 1`) to switch English singular and plural text in application logic.

#### Scenario: Plural substitution adapts to count

- **GIVEN** a key configured with plural substitution in the String Catalog
- **WHEN** a quantity of 1 versus a quantity greater than 1 is provided
- **THEN** the resolved English text uses the appropriate grammatical singular or plural form

#### Scenario: An English count of one is singular

- **WHEN** a text with a quantity of orders is resolved in English for 1 and for 1,234
- **THEN** the texts contain `1 order` and `1,234 orders`, and the Traditional Chinese texts use the same wording for both quantities
