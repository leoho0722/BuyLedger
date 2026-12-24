## MODIFIED Requirements

### Requirement: Continuous integration requires no repository secrets

The continuous integration workflow in `.github/workflows/ci.yml` SHALL complete without any repository or environment secret. Configuration files that are excluded from version control SHALL be reconstructed in continuous integration from committed template files whose values are obvious placeholders and contain no real credentials or project identifiers. Template files SHALL be excluded from the application bundle. A workflow that needs a secret, such as the backend deployment, SHALL be a separate workflow that does not run for pull requests.

#### Scenario: Fresh clone builds the test host

- **WHEN** the workflow checks out the repository and copies the committed templates into the expected configuration file names
- **THEN** the test host application launches and the unit test suite runs to completion

#### Scenario: Templates never ship

- **WHEN** the application is built
- **THEN** the produced application bundle does not contain any template configuration file

#### Scenario: Real configuration is never committed

- **WHEN** the working tree is inspected after a build
- **THEN** no ignored real configuration file appears as an untracked or modified change

#### Scenario: The deployment workflow is kept apart

- **WHEN** a pull request is opened
- **THEN** the continuous integration workflow runs without a secret, and the backend deployment workflow does not run
