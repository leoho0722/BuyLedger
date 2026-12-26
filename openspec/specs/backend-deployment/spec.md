# backend-deployment Specification

## Purpose

規範後端在雲端帳戶內的環境劃分、部署權限、供應商 Key 的上傳與撤換，以及用量上限與警報。不涵蓋 API 的行為與契約 (見 `backend-api-access`)，也不涵蓋每次 PR 的檢查 (見 `ci-guardrails`)。

## Requirements

### Requirement: Backend infrastructure is described by templates and separated by environment

Every cloud resource of the backend SHALL be created from a CloudFormation template under `apps/backend/infra/`. The backend SHALL have a test environment and a production environment, each with its own API, functions, table, secrets and alarms, and neither environment SHALL be able to read the data or the secrets of the other. Every resource SHALL carry a name prefix and a tag that identify BuyLedger, because the account also runs another project, and a deployment of BuyLedger SHALL NOT have permission to change a resource of that project. Continuous integration SHALL validate the templates with a pinned linter version.

Each environment SHALL consist of two stacks. The bootstrap stack SHALL contain what a deployment must not change or what cannot be recreated: the API that owns the public host name, the topic that receives the alarms, the storage of the function packages, and the identities of the deployment. Only the developer SHALL deploy it. The stack of the service SHALL contain everything else and SHALL be updated by the deployment workflow. A deployment SHALL fail before it changes anything when the bootstrap stack is older than the version that the deployed commit needs.

The function that answers app requests SHALL have permission to read the AI provider key and to read the stored rates, and nothing else that belongs to the backend. The scheduled function SHALL have permission to read the exchange rate provider key and to read and write the stored rates.

#### Scenario: The request function tries to read the exchange rate key

- **WHEN** the role of the function that answers app requests reads the secret of the exchange rate provider
- **THEN** the cloud account denies the access

#### Scenario: A template has an error

- **WHEN** a pull request introduces an unknown resource property in a template
- **THEN** the backend job of the continuous integration fails

#### Scenario: The bootstrap stack is outdated

- **GIVEN** a commit needs a newer version of the bootstrap template than the one that the developer deployed to this environment
- **WHEN** a deployment of that commit runs
- **THEN** it fails before it changes anything, and its message asks the developer to deploy the bootstrap template

---
### Requirement: The public address of the backend survives deployments

The app contains the host name of the production API, so an installed app loses the backend when that host name changes. In both environments the API that owns the host name SHALL belong to the stack that only the developer deploys, and the identities of a deployment SHALL NOT have permission to replace, change or delete this API or any other API of the account. A deployment SHALL manage only the routes, the integrations and the stage below the API of its own environment, so that deleting the stack of the service and deploying it again brings every route back under the same host name.

The API SHALL also be retained when its stack is deleted, and both production stacks SHALL have termination protection. A change that needs another API or another host name SHALL be treated as a breaking change that requires an app release first.

#### Scenario: Deleting the production stack by mistake

- **WHEN** a deletion of one of the production stacks is requested
- **THEN** the cloud account refuses it because termination protection is on

#### Scenario: Deploying a new version

- **WHEN** a deployment changes the function code
- **THEN** the host name before and after the deployment is identical

#### Scenario: A deployment tries to change another API

- **WHEN** the template of a deployment to the test environment contains a route for an API that does not belong to this environment
- **THEN** the cloud account denies the change, the stack update is rolled back, and production is not offered for approval

#### Scenario: The stack of the service is created again

- **GIVEN** the stack of the service in the test environment has been deleted
- **WHEN** the deployment of the test environment runs again
- **THEN** the smoke test passes under the same host name as before

---
### Requirement: Deployments use short-lived credentials and production waits for the developer

Deployments SHALL run in a GitHub Actions workflow that is separate from the continuous integration workflow and that obtains short-lived cloud credentials through OpenID Connect. No long-lived cloud credential SHALL be stored in GitHub. Each environment SHALL have its own deployment role, which trusts only the workflow runs of the matching GitHub environment of this repository, and SHALL NOT have permission to read a secret value.

The workflow SHALL build and test once, deploy that artifact to the test environment, and deploy the same artifact to production only after the test environment passed its smoke test and the developer approved the run in GitHub. The approval SHALL be given by the developer and SHALL NOT be given by an agent on the developer's behalf. The developer SHALL approve the first production deployment only after every model of the menu has passed the trial that `backend-ai-service` requires. The production environment SHALL accept deployments only from `main` and, while it exists, `features/kmp-3.0.0`; the test environment SHALL additionally accept branches named `features/backend-*`. Every third-party action in this workflow SHALL be pinned to a commit.

Both GitHub environments SHALL exist with their branch restrictions before the workflow runs for the first time, because GitHub creates a missing environment without any protection. The workflow SHALL fail before it deploys anything when one of them accepts deployments from a branch or a tag that is not listed above, or when the production environment has no required reviewer or lets an administrator bypass the approval. Every deployment job SHALL check its own environment again, because running a single job again skips the jobs before it.

Deployments to one environment SHALL run one after another. A waiting deployment to the test environment SHALL NOT be cancelled by a later one, because a push to a working branch would otherwise cancel the test deployment of a merged change, and production would never be offered for approval.

Every deployment SHALL record its commit in the stack that it updates, also when nothing but the commit has changed. The production job SHALL fail unless the commit that production runs is the deployed commit or an ancestor of it, so that neither a late approval nor a deployment from the other permitted branch removes a change that production already has. An environment without a recorded commit SHALL skip this check. Running a deployment again that has already changed production successfully is a deliberate rollback; this check SHALL NOT block it, and the job summary SHALL then name the commit that is replaced and the commit that replaces it. A deployment that is run again for another reason, for example because its test environment failed, SHALL NOT count as a rollback. A rollback SHALL NOT go back past a route or a field that a released app uses, and `apps/backend/README.md` SHALL describe how to check this before a rollback.

#### Scenario: A change to the backend is merged

- **WHEN** a pull request that changes `apps/backend/` merges into `features/kmp-3.0.0`
- **THEN** the workflow deploys the test environment, and the production job waits until the developer approves it

#### Scenario: A deployment from a working branch

- **WHEN** a commit is pushed to `features/backend-deployment`
- **THEN** only the test environment is deployed and no production job runs

#### Scenario: Two branches deploy at the same time

- **GIVEN** a deployment to the test environment is running, and the deployment of a change that was merged into `features/kmp-3.0.0` waits for it
- **WHEN** a commit is pushed to a `features/backend-*` branch
- **THEN** the merged change is still deployed to the test environment, and its production job waits for the approval

#### Scenario: An old deployment is approved late

- **GIVEN** the test deployment of an earlier commit failed, so that its production job never ran, and production runs a later commit
- **WHEN** the developer runs the failed jobs of the earlier deployment again and approves its production job
- **THEN** that job fails without changing production

#### Scenario: The other branch lacks a change of production

- **GIVEN** production runs a commit of `features/kmp-3.0.0` that is not part of `main`
- **WHEN** the developer approves a new deployment from `main`
- **THEN** that job fails without changing production and names the commit that is missing

#### Scenario: Rolling back on purpose

- **GIVEN** production runs the second of two finished deployments, and both contain every route and field that a released app uses
- **WHEN** the developer runs the first deployment again and approves it
- **THEN** production runs the commit of the first deployment, and the job summary names both commits

#### Scenario: The required reviewer was removed

- **WHEN** the workflow starts and the production environment has no required reviewer, lets an administrator bypass the approval, or accepts deployments from every branch
- **THEN** the run fails before any environment is deployed

#### Scenario: A pull request from a fork

- **WHEN** a pull request from a fork changes the backend or the deployment workflow
- **THEN** no deployment job runs and no environment secret is available to the run

---
### Requirement: Provider keys reach the secret store only through a deployment

The provider keys SHALL be stored as secrets of the GitHub environment and in the secret store of the cloud account, and nowhere else. The deployment SHALL write them to the secret store after the stack has been deployed. A provider key SHALL NOT be passed as a template parameter or as a command-line argument, and SHALL NOT be written to a log, an artifact or a cache. The deployment SHALL fail before it writes anything when a key is empty or breaks the content rule under which the backend reads a key (see `backend-ai-service`), and the previously stored key SHALL then stay in use.

#### Scenario: A key was never entered in GitHub

- **GIVEN** the environment secret of the AI provider key is missing
- **WHEN** a deployment runs
- **THEN** it fails with a message that names the missing secret, and the key in the secret store is unchanged

#### Scenario: Searching the outputs of a deployment

- **WHEN** the log and the artifacts of a finished deployment are searched for the values of the provider keys
- **THEN** neither value is found

---
### Requirement: A deployment proves itself before it counts as done

After every deployment the workflow SHALL start a run of the rate refresh that calls the provider even when the stored data are current, and SHALL then run a smoke test against the deployed API. The deployment SHALL count as failed when the smoke test fails, when the refresh fails, or when the refresh used another version of the provider key than the one that this deployment wrote. There SHALL be one exception: when the refresh fails only because the provider cannot serve requests at the moment, which are the categories `provider-unavailable` and `quota-reached`, and both the rates and the currency list are already stored, the deployment SHALL continue, and its summary SHALL state that the rates were not refreshed and that the key of the exchange rate provider is not confirmed.

Before it changes anything, the deployment SHALL ask the AI provider with a request that is not billed whether it accepts the new key, because the backend would issue a rejected key with a successful response and no alarm. The deployment SHALL fail when the provider rejects the key. When the provider cannot answer, the deployment SHALL continue, and its summary SHALL state that the key of the AI provider is not confirmed.

The smoke test SHALL confirm that every route rejects a request without an App Check token with status 401. In the test environment it SHALL also obtain an App Check token with a registered debug token, read the exchange rates, the currency list and the model menu, request a credential with a fresh key pair, open it, and confirm that it equals the key that this deployment wrote to the secret store. Because a running instance keeps a key for up to five minutes, the smoke test SHALL repeat the credential request for up to six minutes before it reports a different key as a failure. It SHALL print neither key.

The debug token used by the workflow SHALL belong to a Firebase app that is registered only for this purpose. The test environment SHALL accept the App ID of that app, and the production environment SHALL NOT. The App ID of each platform SHALL be a secret of its own, the one for iOS SHALL be required, and the deployment SHALL fail before it changes the stack when a value does not belong to the platform of its secret. The job summary SHALL list the accepted platforms without their App IDs.

No automated request can carry a token that production accepts. Once a released or TestFlight build uses production, the deployment procedure in `apps/backend/README.md` SHALL therefore end with opening the exchange rate screen in an installed app after every production deployment.

#### Scenario: The test environment is deployed

- **WHEN** the deployment to the test environment finishes
- **THEN** the smoke test has received status 401 for four requests without a token and status 200 for four requests with a token, and has opened the sealed credential and found the key of this deployment

#### Scenario: The exchange rate provider is down during a deployment

- **GIVEN** the exchange rates and the currency list are stored
- **WHEN** the provider does not answer the refresh of a deployment and the smoke test passes
- **THEN** the deployment succeeds, and its summary states that the rates were not refreshed and that the key of the exchange rate provider is not confirmed

#### Scenario: The new exchange rate key is wrong

- **GIVEN** the stored exchange rates are current
- **WHEN** a deployment writes a key that the provider rejects
- **THEN** the deployment fails with the category `key-rejected`, and the app keeps receiving the stored rates

#### Scenario: The AI provider rejects the new key

- **WHEN** a deployment to production starts with a key that the AI provider answers with status 401
- **THEN** the deployment fails before it changes anything and names the secret, and the backend keeps issuing the previous key

#### Scenario: The AI provider is down during a deployment

- **WHEN** the AI provider does not answer the check of the key and every other step passes
- **THEN** the deployment succeeds, and its summary states that the key of the AI provider is not confirmed

#### Scenario: The App ID of the iOS app is entered in the wrong secret

- **WHEN** the secret for the iOS App ID contains the App ID of an Android app
- **THEN** the deployment fails before it changes the stack, and names the secret without its value

#### Scenario: The backend keeps issuing an old key

- **WHEN** six minutes after a deployment to the test environment the opened credential still differs from the key of that deployment
- **THEN** the deployment fails with a message that names the step and contains neither key, and production is not offered for approval

#### Scenario: The debug token of the workflow is used against production

- **WHEN** a request to the production API carries an App Check token that was obtained with the debug token of the deployment workflow
- **THEN** the API answers with status 401

#### Scenario: A route no longer checks the token

- **WHEN** a deployed version answers a request without an App Check token with status 200
- **THEN** the deployment to the test environment fails and production is not offered for approval

---
### Requirement: Load and cost of the backend are bounded

Every route of the API SHALL have its own request rate limit, the credential route SHALL have the lowest one, and the limits of all routes together SHALL NOT exceed ten requests per second. A route that is added without a limit SHALL fall under a default that is no higher than the limit of the credential route. The production function that answers app requests SHALL have a reserved number of concurrent executions, which guarantees capacity for BuyLedger and caps it at the same time, so that neither project in the account can exhaust the capacity of the other. When the cloud provider has not raised the account limit that this reservation needs, a production deployment SHALL fail unless the developer has decided to go live without the reservation; that decision and its date SHALL be recorded, and the reservation SHALL be added once the limit is raised. The scheduled function SHALL NOT be retried automatically after a failed run, because the next scheduled run repeats the work and every retry uses the quota of the rate provider. Log entries SHALL be deleted after 30 days.

#### Scenario: A burst of credential requests

- **WHEN** 600 requests for credentials arrive within one minute
- **THEN** fewer than 150 of them reach the function, and the others receive status 429

#### Scenario: Another project uses many concurrent executions

- **GIVEN** the production function has its reserved concurrent executions, and the other project in the account uses every unreserved one
- **WHEN** an app requests exchange rates from production
- **THEN** the request is answered

##### Example: initial settings

| Setting | Test | Production |
| ------- | ---- | ---------- |
| exchange rate route, requests per second (burst) | 5 (20) | 5 (20) |
| currency list route, requests per second (burst) | 2 (10) | 2 (10) |
| model menu route, requests per second (burst) | 2 (10) | 2 (10) |
| credential route and default, requests per second (burst) | 1 (5) | 1 (5) |
| reserved concurrent executions of the request function | none | 20 |
| schedule of the rate refresh | every 12 hours | every hour |

---
### Requirement: A production provider key is uploaded only after its spending limit is confirmed

Before the production key of the AI provider is entered in GitHub for the first time, the developer SHALL confirm that the key belongs to a workspace used only by the production backend, that this workspace has a monthly spending limit and a spending notification, and that the rate limit of every model group without a model of the menu is zero in this workspace. The AI provider limits groups of models, so a model that shares its group with a menu model stays usable with the key. The confirmation and its date SHALL be recorded in the change that performs the first production deployment. When a model is added to the menu, the rate limit of its group SHALL be above zero before the menu is deployed.

These three conditions are the precondition under which the backend issues a key to apps. Every other document SHALL refer to this requirement instead of listing the conditions again. They SHALL hold for as long as the key is issued. When one of them stops holding, the developer SHALL disable the key at the AI provider until all of them hold again. The backend has no separate switch for issuing, because a switch reaches only keys that have not been issued yet, while disabling the key also ends the use of the copies on devices.

#### Scenario: The spending limit is missing

- **WHEN** the workspace of the production key has no monthly spending limit
- **THEN** the production key is not entered in GitHub and production is not deployed

#### Scenario: The spending limit is removed later

- **GIVEN** apps use the issued key
- **WHEN** the developer finds that the workspace of the key no longer has a monthly spending limit
- **THEN** the developer disables the key at the AI provider, summaries with the issued key show the authentication failure, and no key is issued in its place before a limit is set again

#### Scenario: A stolen key is used with a model outside the menu

- **WHEN** someone uses the production key to call a model whose group contains no model of the menu
- **THEN** the AI provider rejects the request because the rate limit of that group is zero

---
### Requirement: Problems raise an alarm

The production environment SHALL notify the developer when the rate refresh fails in three consecutive hourly runs or does not run for three hours, when the API answers at least five requests with a status of 500 or above within five minutes, when more than 200 credentials are issued within one hour, when more than 20,000 requests arrive within one hour, when at least 20 requests are rejected with the code `app_check_invalid` within one hour, and when the backend fails at least three times within one hour to renew a provider key or the token verification keys and continues with the previous ones. The last two conditions cover faults that no other alarm sees: when the accepted App ID is wrong or attestation stops working, every request of a genuine app receives status 401, and while the backend issues a previous key, requests succeed; no status of 500 or above occurs in either case. An alarm that counts log entries SHALL be tested against the log entries that the program writes, because a renamed log field stops the alarm without any error. The notification address SHALL be entered by the developer in the cloud account and SHALL NOT be stored in the repository. A deployment SHALL fail before it changes anything when no confirmed subscription receives the alarms of its environment, because a cancelled subscription causes no error.

The test environment SHALL have the same alarms, where the rate refresh counts as stopped after three missing runs of its own schedule.

#### Scenario: The exchange rate provider rejects the key

- **WHEN** three hourly refresh runs in a row fail
- **THEN** the developer receives a notification, and the app keeps receiving the last stored rates

#### Scenario: Credentials are issued at an unusual rate

- **WHEN** 201 credentials are issued within one hour
- **THEN** the developer receives a notification that names the environment

#### Scenario: The backend keeps using a previous key

- **GIVEN** a running instance holds a provider key and the secret store refuses to return the current one
- **WHEN** three credential requests within one hour are answered with the previous key
- **THEN** the developer receives a notification that names the environment

#### Scenario: Nobody receives the alarms

- **GIVEN** the only subscription to the alarms of production has been cancelled
- **WHEN** a deployment to production runs
- **THEN** it fails before it changes anything, and its message asks the developer to subscribe again

#### Scenario: Genuine apps are rejected

- **GIVEN** the accepted App ID of production does not match the released app
- **WHEN** 20 requests of installed apps are rejected with the code `app_check_invalid` within one hour
- **THEN** the developer receives a notification that names the environment

---
### Requirement: A provider key is replaced without an app release

`apps/backend/README.md` SHALL contain a procedure for replacing each provider key and a separate procedure for a suspected leak. Replacing a key SHALL need only a new environment secret and a deployment. For a planned replacement of the AI provider key the old key SHALL be disabled no earlier than 24 hours after the deployment job of the environment that issues this key has succeeded with a summary of its own that states that the provider accepted the new key and that the key was written, because installed apps renew their copy once a day. The summary of the other environment, or a job that failed after the provider accepted the key, SHALL NOT count. For a suspected leak the old key SHALL be disabled at once, and installed apps SHALL recover by requesting the key again after the AI provider rejects it. The old key of the exchange rate provider SHALL be disabled only after a deployment of each environment confirmed the new key with a successful refresh.

#### Scenario: Replacing the AI provider key

- **GIVEN** a new key has been entered as the environment secret
- **WHEN** the deployment job of the commit that this environment runs is run again and succeeds
- **THEN** its summary states that the new key was accepted and written, and within five minutes after it finished, the backend of this environment issues the new key

#### Scenario: The key is suspected to have leaked

- **WHEN** the developer follows the leak procedure
- **THEN** the old key is disabled before the new one is deployed, and no app release is needed

#### Scenario: The new exchange rate key could not be confirmed

- **GIVEN** a new key of the exchange rate provider has been entered as the environment secret
- **WHEN** the deployment ends with the statement that this key is not confirmed
- **THEN** the procedure keeps the old key enabled until a later deployment confirms the new one

---
### Requirement: Cloud identifiers stay out of the public repository

The repository is public. The account identifier, resource names that contain it, the host names of the API, Firebase identifiers and the notification address SHALL NOT appear in a committed file, a pull request, an issue or a public workflow log. Templates SHALL receive them as parameters or derive them at deployment time, and the workflow SHALL mask them.

#### Scenario: Searching the repository

- **WHEN** the committed files are searched for a twelve-digit account identifier or an `execute-api` host name of a deployed environment
- **THEN** no match is found

#### Scenario: Reading a public deployment log

- **WHEN** a deployment log is opened without signing in to GitHub
- **THEN** it contains neither the account identifier nor the host name of an environment
