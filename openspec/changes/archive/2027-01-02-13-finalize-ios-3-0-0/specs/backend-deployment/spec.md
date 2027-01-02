## ADDED Requirements

### Requirement: The developer confirms the production host name before the first store release

An installed app keeps the host name that it was built with, so a host name that a store release contains cannot be withdrawn without cutting that app off from the backend. Before a build is submitted for the first release of BuyLedger in a public store, the developer SHALL decide whether the app uses the default host name of the production API or a domain that the developer owns. This decision SHALL be made by the developer and SHALL NOT be made by an agent on the developer's behalf. While no explicit answer exists, no build SHALL be submitted. A build for TestFlight MAY be created before the answer with the default host name, and SHALL be submitted only when the developer then chooses that name. The answer and its date SHALL be recorded in the change that prepares the release build.

When the developer chooses a domain, the domain, its certificate and its mapping to the API SHALL belong to the resources that only the developer deploys, and the identities that the deployment workflow uses SHALL have no permission to change them. The test environment SHALL pass its smoke test under a domain before production receives one, and the default host name SHALL keep serving every route while a build that is still in use contains it.

#### Scenario: No answer yet

- **GIVEN** a TestFlight build contains the default host name, every other condition for its submission is met, and the developer has not answered whether production uses a domain
- **WHEN** the change reaches the step that prepares the submission
- **THEN** no build is submitted, and the missing answer is reported to the developer

#### Scenario: The developer keeps the default host name

- **WHEN** the developer answers that production keeps the default host name
- **THEN** the answer and its date are recorded, and the build that is submitted contains the default host name of the production API

#### Scenario: The developer chooses a domain

- **GIVEN** production serves the API under the domain that the developer chose, and an earlier TestFlight build contains the default host name
- **WHEN** the build that is submitted contains the chosen domain
- **THEN** that build and the earlier build both load exchange rates, and a deployment by the workflow that attempts to replace or delete the domain or its mapping is denied
