## MODIFIED Requirements

### Requirement: AI summary provider is a configured value with a single extension point

The AI summary SHALL be produced by an AI provider selected from a closed list of supported providers, together with a model name for that provider. Each supported provider SHALL define the name of its API key configuration, its default model, and its Debug candidate models, and the summary request SHALL be sent through a provider-neutral chat client built for the selected provider. Supporting an additional provider SHALL require adding it to the provider list and to the client construction for providers, and SHALL NOT require changing the summary sheet's store or view. In this version the only supported provider SHALL be Anthropic, with default model `claude-haiku-5-5`, Debug candidates `claude-haiku-5-5`, `claude-sonnet-5-5` and `claude-opus-5-5`, and API key configuration `ANTHROPIC_API_KEY`.

The request for the selected provider SHALL carry the summary prompt as a single user message, SHALL carry the selected model, and SHALL carry its API key only in a request header, never in the request URL.

#### Scenario: The default configuration summarizes with Claude Haiku 5.5

- **WHEN** the user has never chosen a provider or model and opens the AI summary sheet with an Anthropic key configured
- **THEN** the summary request is sent to Anthropic with model `claude-haiku-5-5`, the prompt as the only user message, and the key in a request header

#### Scenario: The summary sheet passes the configured provider and model

- **WHEN** the orders tab presents the AI summary sheet while the settings hold provider `anthropic` and model `claude-sonnet-5-5`
- **THEN** the sheet requests the summary from provider `anthropic` with model `claude-sonnet-5-5` and reads the API key configured for `anthropic`
