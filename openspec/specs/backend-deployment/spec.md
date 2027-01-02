# backend-deployment Specification

## Purpose

規範後端在雲端帳戶內的環境劃分、部署權限、匯率供應商 Key 的上傳與撤換、發放 AI 供應商憑證的前提與暫停、用量上限與警報，以及第一次上架前確認正式環境的主機名稱。不涵蓋 API 的行為與契約 (見 `backend-api-access`)，也不涵蓋每次 PR 的檢查 (見 `ci-guardrails`)。

## Requirements

### Requirement: Backend infrastructure is described by templates and separated by environment

Every cloud resource of the backend SHALL be created from a CloudFormation template under `apps/backend/infra/`. The backend SHALL have a test environment and a production environment, each with its own API, functions, table, secrets and alarms, and neither environment SHALL be able to read the data or the secrets of the other. Every resource SHALL carry a name prefix and a tag that identify BuyLedger, because the account also runs another project, and a deployment of BuyLedger SHALL NOT have permission to change a resource of that project. Continuous integration SHALL validate the templates with a pinned linter version.

Each environment SHALL consist of two stacks. The bootstrap stack SHALL contain what a deployment must not change or what cannot be recreated: the API that owns the public host name, the topic that receives the alarms, the storage of the function packages, and the identities of the deployment. Only the developer SHALL deploy it. The stack of the service SHALL contain everything else and SHALL be updated by the deployment workflow. A deployment SHALL fail before it changes anything when the bootstrap stack is older than the version that the deployed commit needs.

The function that answers app requests SHALL have permission to read the stored rates and to obtain an identity token that is addressed to the AI provider and lasts at most 1800 seconds, and nothing else that belongs to the backend. A request that names no recipient, names any other recipient in addition to the AI provider, or states no lifetime SHALL be denied. The bootstrap stack SHALL bound this permission in the same way, so that a deployment cannot extend it to another recipient. The federation rule of each environment at the AI provider SHALL accept only the role of the request function of that environment, SHALL issue tokens only for the workspace of that environment, and SHALL grant only the permission to call models for 3600 seconds. `apps/backend/README.md` SHALL state the value of every field of the rule. The scheduled function SHALL have permission to read the exchange rate provider key and to read and write the stored rates.

#### Scenario: The request function tries to read the exchange rate key

- **WHEN** the role of the function that answers app requests reads the secret of the exchange rate provider
- **THEN** the cloud account denies the access

#### Scenario: The request function asks for a token for another recipient

- **WHEN** the role of the function that answers app requests asks for an identity token that is not addressed to the AI provider
- **THEN** the cloud account denies the request

#### Scenario: The request function asks for a token for two recipients

- **WHEN** the role of the function that answers app requests asks for one identity token that is addressed to the AI provider and to another service
- **THEN** the cloud account denies the request

##### Example: identity token requests of the request function

| Recipients | Lifetime in seconds | Result |
| ---------- | ------------------- | ------ |
| the AI provider | 1800 | allowed |
| the AI provider | 1801 | denied |
| the AI provider | not stated | denied |
| another service | 1800 | denied |
| the AI provider and another service | 1800 | denied |
| none | 1800 | denied |

#### Scenario: The test environment uses the rule of production

- **WHEN** the request function of the test environment sends its identity token to the AI provider with the federation rule of production
- **THEN** the AI provider rejects the exchange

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

The key of the exchange rate provider SHALL be stored as a secret of the GitHub environment and in the secret store of the cloud account, and nowhere else. The deployment SHALL write it to the secret store after the stack has been deployed. No key of the AI provider SHALL be stored in GitHub or in the cloud account, because the backend obtains a short-lived credential with its own identity (see `backend-ai-service`). A provider key SHALL NOT be passed as a template parameter or as a command-line argument, and SHALL NOT be written to a log, an artifact or a cache. The deployment SHALL fail before it writes anything when the key is empty, contains a space or anything but printable ASCII characters, or contains `{` or `"` because it was entered as a JSON document, and the previously stored key SHALL then stay in use. The backend SHALL treat a stored value that breaks this rule as a failed read.

#### Scenario: A key was never entered in GitHub

- **GIVEN** the environment secret of the exchange rate provider key is missing
- **WHEN** a deployment runs
- **THEN** it fails with a message that names the missing secret, and the key in the secret store is unchanged

#### Scenario: Searching the outputs of a deployment

- **WHEN** the log and the artifacts of a finished deployment are searched for the value of the provider key, an identity token or an access token
- **THEN** none of them is found

#### Scenario: Looking for a key of the AI provider

- **WHEN** the names of the secrets of both GitHub environments and of the secret store are listed
- **THEN** none of them holds a key of the AI provider

---
### Requirement: A deployment proves itself before it counts as done

After every deployment the workflow SHALL start a run of the rate refresh that calls the provider even when the stored data are current, and SHALL then run a smoke test against the deployed API. The deployment SHALL count as failed when the smoke test fails, when the refresh fails, or when the refresh used another version of the provider key than the one that this deployment wrote. There SHALL be one exception: when the refresh fails only because the provider cannot serve requests at the moment, which are the categories `provider-unavailable` and `quota-reached`, and both the rates and the currency list are already stored, the deployment SHALL continue, and its summary SHALL state that the rates were not refreshed and that the key of the exchange rate provider is not confirmed.

After the stack and the exchange rates have been updated, the deployment SHALL ask the deployed request function to obtain a new access token and to confirm with a request that is not billed that the AI provider accepts it. No automated request can carry an App Check token that production accepts, so a wrong setting would otherwise be found by the first user. The deployment SHALL fail with the category of the failure when no token can be obtained, when the provider rejects the token, when the token grants another permission than calling models, or when it lasts less than 3500 seconds. The deployment SHALL also fail when the function reports an error of its own, does not answer in time, or gives an answer that the workflow cannot read. When the cloud provider or the AI provider cannot serve the request at the moment, the deployment SHALL continue, and its summary SHALL state that the credential of the AI provider is not confirmed. The answer of the function SHALL contain the result and the category and SHALL NOT contain a token. The check SHALL NOT read or change the token that the function holds for app requests. An app request SHALL NOT be able to start this check. A failed check SHALL NOT skip the smoke test and SHALL NOT undo the deployed version, so that an urgent correction still reaches an environment whose issuing is paused. Because the check runs after the stack has been updated, `apps/backend/README.md` SHALL state that the way back from a wrong setting is to correct the setting and deploy again.

The smoke test SHALL confirm that every route rejects a request without an App Check token with status 401. In the test environment it SHALL also obtain an App Check token with a registered debug token, read the exchange rates, the currency list and the model menu, request a credential with a fresh key pair and a limited-use App Check token, open it, and confirm with a request that is not billed that the AI provider accepts it in the form that `credentialType` states. When the AI provider cannot serve that request at the moment, or when the check before the smoke test ended with this result and the credential route answers with the code `credential_unavailable`, the smoke test SHALL report the credential as not confirmed and SHALL NOT fail for this reason. It SHALL NOT print the credential.

The debug token used by the workflow SHALL belong to a Firebase app that is registered only for this purpose. The test environment SHALL accept the App ID of that app, and the production environment SHALL NOT. The App ID of each platform SHALL be a secret of its own, the one for iOS SHALL be required, and the deployment SHALL fail before it changes the stack when a value does not belong to the platform of its secret. The job summary SHALL list the accepted platforms without their App IDs.

No automated request can carry a token that production accepts. Once a released or TestFlight build uses production, the deployment procedure in `apps/backend/README.md` SHALL therefore end with opening the exchange rate screen in an installed app after every production deployment.

#### Scenario: The test environment is deployed

- **WHEN** the deployment to the test environment finishes
- **THEN** the smoke test has received status 401 for four requests without a token and status 200 for four requests with a token, and has opened the sealed credential, which the AI provider accepted

#### Scenario: The exchange rate provider is down during a deployment

- **GIVEN** the exchange rates and the currency list are stored
- **WHEN** the provider does not answer the refresh of a deployment and the smoke test passes
- **THEN** the deployment succeeds, and its summary states that the rates were not refreshed and that the key of the exchange rate provider is not confirmed

#### Scenario: The new exchange rate key is wrong

- **GIVEN** the stored exchange rates are current
- **WHEN** a deployment writes a key that the provider rejects
- **THEN** the deployment fails with the category `key-rejected`, and the app keeps receiving the stored rates

#### Scenario: The federation rule does not match the function

- **WHEN** a deployment to production ends and the AI provider rejects the exchange of the request function
- **THEN** the deployment fails with the category `exchange-rejected`, its summary names the settings to compare without their values, and the smoke test has still run

#### Scenario: The federation rule keeps the lifetime that the provider suggests

- **GIVEN** the federation rule issues tokens that last 600 seconds
- **WHEN** a deployment asks the function to confirm the credential
- **THEN** the deployment fails with the category `short-lifetime`

#### Scenario: Production is deployed while its issuing is paused

- **GIVEN** the developer removed the service account of production from its workspace
- **WHEN** a correction is deployed to production
- **THEN** the corrected version answers requests, and the deployment ends as failed with the category `exchange-rejected`

#### Scenario: The AI provider is down during a deployment

- **WHEN** the AI provider does not answer the check of the credential and every other step passes
- **THEN** the deployment succeeds, and its summary states that the credential of the AI provider is not confirmed

#### Scenario: An app request imitates the check

- **WHEN** a request to any route carries the content with which the deployment starts the check
- **THEN** the backend answers it like every other request of that route and starts no check

#### Scenario: The App ID of the iOS app is entered in the wrong secret

- **WHEN** the secret for the iOS App ID contains the App ID of an Android app
- **THEN** the deployment fails before it changes the stack, and names the secret without its value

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
### Requirement: Problems raise an alarm

The production environment SHALL notify the developer when the rate refresh fails in three consecutive hourly runs or does not run for three hours, when the API answers at least five requests with a status of 500 or above within five minutes, when more than 200 credentials are issued within one hour, when more than 20,000 requests arrive within one hour, when at least 20 requests are rejected with the code `app_check_invalid` within one hour, and when the backend fails at least three times within one hour to obtain the credential of the AI provider or to renew the token verification keys. A failure SHALL count whether the backend continues with the previous credential or has none, because a few requests per hour that receive status 503 do not reach the limit for the status codes. A failure of the check that a deployment starts SHALL NOT count, because the deployment reports it. The last two conditions cover faults that no other alarm sees: when the accepted App ID is wrong or attestation stops working, every request of a genuine app receives status 401, and while the backend issues a previous credential, requests succeed; no status of 500 or above occurs in either case. An alarm that counts log entries SHALL be tested against the log entries that the program writes, because a renamed log field stops the alarm without any error. The notification address SHALL be entered by the developer in the cloud account and SHALL NOT be stored in the repository. A deployment SHALL fail before it changes anything when no confirmed subscription receives the alarms of its environment, because a cancelled subscription causes no error.

The test environment SHALL have the same alarms, where the rate refresh counts as stopped after three missing runs of its own schedule.

#### Scenario: The exchange rate provider rejects the key

- **WHEN** three hourly refresh runs in a row fail
- **THEN** the developer receives a notification, and the app keeps receiving the last stored rates

#### Scenario: Credentials are issued at an unusual rate

- **WHEN** 201 credentials are issued within one hour
- **THEN** the developer receives a notification that names the environment

#### Scenario: The backend keeps using a previous credential

- **GIVEN** a running instance holds an access token that lasts another 20 minutes, and the AI provider refuses to issue a new one
- **WHEN** three attempts within one hour fail and the requests are answered with the token in memory
- **THEN** the developer receives a notification that names the environment

#### Scenario: The backend has no credential and few apps ask for one

- **GIVEN** no running instance holds an access token, and the AI provider refuses to issue one
- **WHEN** three requests within one hour, each more than 30 seconds after the one before, receive status 503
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

`apps/backend/README.md` SHALL contain a procedure for replacing the key of the exchange rate provider and a separate procedure for a suspected leak of each provider credential. Replacing the key SHALL need only a new environment secret and a deployment. The old key SHALL be disabled only after a deployment of each environment confirmed the new key with a successful refresh. For a suspected leak of this key the old key SHALL be disabled at once, and the app SHALL keep receiving the stored rates until the new key is deployed.

The credential of the AI provider needs no planned replacement, because every access token ends within one hour. When someone is suspected of obtaining access tokens without a genuine app, the developer SHALL stop the issuing as "The backend issues credentials only while the workspace of the AI provider is limited" describes.

#### Scenario: Replacing the exchange rate key

- **GIVEN** a new key has been entered as the environment secret
- **WHEN** the deployment job of the commit that this environment runs is run again and succeeds
- **THEN** its summary states that the new key was confirmed and written

#### Scenario: The exchange rate key is suspected to have leaked

- **WHEN** the developer follows the leak procedure
- **THEN** the old key is disabled before the new one is deployed, the app keeps receiving the stored rates, and no app release is needed

#### Scenario: A single access token leaked

- **WHEN** an access token was taken from a device
- **THEN** the AI provider stops accepting it at most one hour after it was issued, without any action of the developer

#### Scenario: The new exchange rate key could not be confirmed

- **GIVEN** a new key of the exchange rate provider has been entered as the environment secret
- **WHEN** the deployment ends with the statement that this key is not confirmed
- **THEN** the procedure keeps the old key enabled until a later deployment confirms the new one

---
### Requirement: Cloud identifiers stay out of the public repository

The repository is public. The account identifier, resource names that contain it, the host names of the API, Firebase identifiers, the address of the token issuer of the account, the identifiers of the organization, the workspaces, the service accounts and the federation rules at the AI provider, and the notification address SHALL NOT appear in a committed file, a pull request, an issue or a public workflow log. Templates SHALL receive them as parameters or derive them at deployment time, and the workflow SHALL mask them.

#### Scenario: Searching the repository

- **WHEN** the committed files are searched for a twelve-digit account identifier, an `execute-api` host name of a deployed environment, or the identifier of a federation rule or of a service account at the AI provider
- **THEN** no match is found

#### Scenario: Reading a public deployment log

- **WHEN** a deployment log is opened without signing in to GitHub
- **THEN** it contains neither the account identifier, nor the host name of an environment, nor an identifier of the AI provider

---
### Requirement: The backend issues credentials only while the workspace of the AI provider is limited

Each environment SHALL have a workspace of its own at the AI provider that nothing else uses. Before the federation rule of an environment is created, the developer SHALL confirm that this workspace is used only by the backend of that environment, that it has a monthly spending limit and a spending notification, and that the rate limit of every model group without a model of the menu is zero in it. The AI provider limits groups of models, so a model that shares its group with a menu model stays usable with an issued credential. After the rule has been created, the developer SHALL confirm that it issues tokens for exactly the workspace for which the conditions were confirmed, and that its service account belongs to no workspace of the other environment. After the first model request with an issued credential, the developer SHALL confirm that the provider counts it in this workspace, because neither the exchange nor the check of a deployment can tell one workspace from another. The confirmations and their dates SHALL be recorded in the change that creates the rule. When a model is added to the menu, the rate limit of its group SHALL be above zero in both workspaces before the menu is deployed.

These three conditions are the precondition under which the backend issues a credential to apps. Every other document SHALL refer to this requirement instead of listing the conditions again. They SHALL hold for as long as credentials are issued. When one of them stops holding, or when someone is suspected of obtaining credentials without a genuine app, the developer SHALL pause the issuing of that environment by removing its service account from its workspace, and SHALL add the service account again when the conditions hold. The backend then answers every credential request with status 503 as soon as its token in memory can no longer be issued, and every issued token ends within one hour. The federation rule SHALL be archived only to end the issuing of an environment for good, because the AI provider offers no way to restore an archived rule. `apps/backend/README.md` SHALL describe both steps, how to return from each of them, and how to stop the use of tokens that have already been issued before they end.

#### Scenario: The spending limit is missing

- **WHEN** the workspace of production has no monthly spending limit
- **THEN** no federation rule is created for it and production is not deployed

#### Scenario: The rule belongs to another workspace

- **GIVEN** the three conditions were confirmed for one workspace, and the federation rule issues tokens for another one
- **WHEN** the developer compares the workspace of the rule with the confirmed one
- **THEN** the rule is corrected before the environment is deployed

#### Scenario: The spending limit is removed later

- **GIVEN** apps use issued credentials
- **WHEN** the developer finds that the workspace no longer has a monthly spending limit and removes the service account from the workspace
- **THEN** one hour after the last exchange the AI provider accepts no token that the backend issued, and the backend obtains no new token before the service account is added again

#### Scenario: Issuing resumes after a pause

- **GIVEN** the issuing of an environment was paused and the three conditions hold again
- **WHEN** the developer adds the service account to the workspace again
- **THEN** the backend issues credentials without a deployment and without a new federation rule

#### Scenario: A credential is used with a model outside the menu

- **WHEN** someone uses an issued credential to call a model whose group contains no model of the menu
- **THEN** the AI provider rejects the request because the rate limit of that group is zero

---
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
