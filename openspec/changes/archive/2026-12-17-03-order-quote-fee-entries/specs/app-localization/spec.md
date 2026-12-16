## MODIFIED Requirements

### Requirement: Percentages in localized text are formatted in code

Localized values in the Localizable String Catalog SHALL NOT embed a numeric percentage. A user-facing text that contains a percentage SHALL use a format string whose placeholder receives a value formatted by a `FormatStyle` with the locale of the selected App language, showing at most one fraction digit and omitting a zero fraction. Placeholders follow the existing positional specifier requirement.

#### Scenario: Catalog values contain no literal percentage

- **WHEN** every `zh-Hant` and `en` value in the Localizable String Catalog is inspected, including variations and substitutions
- **THEN** no value contains a digit followed by a percent sign that does not start a format specifier

##### Example: Literal percentage detection

| Value | Detected as literal percentage |
| --- | --- |
| `目標毛利加上抽成比例必須低於 100% 才能計算建議售價。` | yes |
| `Enter 1.5 for 1.5%.` | yes |
| `8 %` | yes |
| `1 %1$@ = %2$@ TWD` | no |
| `%1$lld 筆 · %2$@` | no |

#### Scenario: Target margin warning formats the limit in code

- **GIVEN** the quote calculator's available share, one minus the target margin minus the charged-amount rate entries, is zero or below
- **WHEN** the margin warning is shown
- **THEN** the percentage limit is produced by a `FormatStyle` using the selected App language locale

##### Example: Target margin warning text per language

| App language | Displayed text |
| --- | --- |
| Traditional Chinese | `目標毛利加上抽成比例必須低於 100% 才能計算建議售價。` |
| English | `The target margin plus the fees charged on the selling price must be below 100% to calculate a suggested price.` |

#### Scenario: Fee input hint formats every number in code

- **GIVEN** the order editor shows the fee section
- **WHEN** the fee input hint is shown
- **THEN** the example input, the example percentage, and the lower and upper limits are produced by `FormatStyle` values using the selected App language locale

##### Example: Fee input hint text per language

| App language | Displayed text |
| --- | --- |
| Traditional Chinese | `輸入百分比例如 1.5 表示 1.5%；超出 0% ~ 100% 範圍會自動限制。` |
| English | `Enter 1.5 for 1.5%. Values outside 0% ~ 100% are automatically limited.` |
