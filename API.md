# Routes and JSON API

The UI uses same-origin session cookies. The API base is **/api/v1**. The generated [OpenAPI route inventory](docs/openapi.json) uses generic JSON object schemas. Use the request fields below and the executable request specs for details.

## UI map

| Entry | Function |
| --- | --- |
| /, /welcome, /terms, /privacy | Public introduction and notices. A fresh development demo session at / opens the dashboard. |
| /login, /forgot-password, /reset-password/:token, /invite/:token | Password sign-in, test roles, recovery and onboarding |
| /app, /app/dashboard | Workspace, recent cases, activity, alerts, graph and jobs |
| /app/cases, /app/cases/new | Case list and wizard |
| /app/findings, /app/reports, /app/evaluation | Role-filtered alerts, report index and research |
| /app/cases/:id | Case overview, also available at /overview |
| /app/cases/:id/intake | Seeds, labels, CSV and JSON preview, file capture |
| /app/cases/:id/transactions, /app/cases/:id/transactions/:txid | Transaction list and detailed inputs, outputs and evidence |
| /app/cases/:id/addresses, /app/cases/:id/addresses/:address | Address list, observed balances, counterparties and trace actions |
| /app/cases/:id/graph, /timeline, /clusters, /traces | Graph, chronological history, links and jobs, all relative to the case |
| /app/cases/:id/findings, /findings/:findingId, /attribution | Review queue, risk explanation and exact source links |
| /app/cases/:id/osint, /evidence, /notes, /reports, /settings | Source register, custody, notes, report review and lifecycle |
| /app/admin/users, /organization, /providers, /labels | Membership, retention defaults, source availability and label provenance |
| /app/admin/risk-models, /analysis-rules, /audit-log, /system-health | Model history, rule switches, audit verification and job health |

## Request conventions

Call GET /session to receive a session cookie and meta.csrf. Supply the current value in X-CSRF-Token on every POST with Content-Type application/json. Preserve cookies and refresh the token after a new login or logout. Successful JSON includes data, meta.request_id and errors. Failure responses have errors with message. Expect 401 for sign-in, 403 for forbidden actions, 404 for unavailable or out-of-scope records, 409 for duplicates, 422 for invalid data and 429 for limits. The file endpoints return binary attachments.

Array endpoints support page, per_page up to 500, q, sort and order=desc. Sorting compares text representations. Composite workspace and case responses are bounded detail views. Use Idempotency-Key on new run requests. Do not reuse a key for different input.

| Path | Method | Request or result |
| --- | --- | --- |
| /session, /session/login, /session/logout | GET session, POST changes | Login with email, password, otp if enrolled, and optional remember |
| /session/enroll, /session/confirm, /session/disable | POST | Individual users start with their password, then confirm with otp. Disabling requires password, a fresh otp and a policy that allows it. |
| /session/demo | POST | Development role, e.g. Reviewer |
| /session/forgot, /session/reset, /session/invite | POST | email for forgot, token and password for reset, also name for invite |
| /workspace | GET | Authenticated user, visible cases, jobs, alerts, reports and chart events |
| /cases | GET, POST | title, number, priority, incident (ISO date), jurisdiction, classification, provider, optional family, owner_id, description and seeds |
| /cases/:id | GET | Case-scoped detail and related records |
| /cases/:id/settings, /members | POST | Metadata and members as user IDs or status Active, Locked or Archived with reason |
| /cases/:id/seeds | GET, POST | seeds as an array and optional label |
| /cases/:id/transactions, /addresses, /blocks, /artifacts, /graph | GET | Scoped records. Append txid or address to the relevant collection. Graph accepts address and from. |
| /cases/:id/preview, /import | POST | name and content as UTF-8 strings. Confirm with the hash from preview. |
| /cases/:id/expand | POST | Existing seed, history and follow booleans, hops (1–25), minimum in satoshis, batch (1–250), fallback boolean. Returns an Expansion job. |
| /cases/:id/correlate | POST | source is OFAC, CSV or Fixture. CSV requires name and content. Returns source digest, scope counts, skipped identifiers, matches, newly added observations and evidence ID. |
| /cases/:id/accounts | GET | Case-scoped redacted metadata, current statuses, allowed decision bases, purposes and integration mode. |
| /cases/:id/accounts/request | POST | Lead or administrator. Provide txid and integer vout to generate a scoped payment reference. Signed mode only. |
| /cases/:id/accounts | POST | Lead or administrator. Supply content containing the signed envelope as a string. Training mode accepts simulate set to true, txid and integer vout. |
| /cases/:id/accounts/:recordId/disclose | POST | Review role on an active case. Provide purpose from the panel and a fresh otp outside training. Returns restricted fields for temporary display. Never cache or log this response. |
| /cases/:id/accounts/:recordId/review | POST | Independent reviewer. Submit decision and basis from the account panel. Support requires recent inspection. See [account evidence](docs/ACCOUNT_EVIDENCE.md). |
| /cases/:id/retention | POST | A lead supplies action hold, release or extend and a reason. |
| /cases/:id/tags | POST | ids and tag |
| /cases/:id/analysis, /traces | POST | seed, hops, minimum (sats), retain (0–100), limit, from, to, change, exclude_mixing, stop, boundary and rules |
| /cases/:id/runs, /runs/:runId, /runs/:runId/paths, /runs/:runId/snapshot | GET | Run summary, results, paths and frozen inputs |
| /cases/:id/runs/:runId | POST | action of pause, resume, cancel, clone or save. Saving a trace also needs title and reason. |
| /cases/:id/findings, /clusters, /risk-scores | GET | Latest completed analysis and manual findings |
| /cases/:id/findings/:recordId, /clusters/:recordId | POST | status and reason for a human decision |
| /cases/:id/osint | GET, POST | title, type, url, published, accessed, quote, subject, confidence, notes |
| /cases/:id/notes | GET, POST | body, subject, status |
| /cases/:id/evidence, /custody | GET | Artifact metadata and custody events |
| /cases/:id/evidence, /evidence/:fileId, /verify | POST | Upload name, content and source. Download a single original or check all evidence. |
| /cases/:id/reports, /reports/:reportId | GET | Report summaries or snapshot |
| /cases/:id/reports | POST | title, scope, audience, sections, findings, from, to, disclaimer and conclusion |
| /cases/:id/reports/:reportId/review | POST | status Comment, Changes requested, Rejected or Approved plus reason |
| /cases/:id/reports/:reportId/export | POST | format pdf, json, csv or html. File digest in X-File-SHA256. |
| /admin/users, /admin/organization, /admin/providers, /admin/labels | GET, POST | Roles, invite links, settings, provider check or availability, address labels |
| /admin/risk-models, /admin/analysis-rules, /admin/audit-log | GET, POST | Weights or version, disabled rules, verify audit integrity |
| /admin/system-health | GET | Redis, workers, DB, storage, queue and recent timings |
| /evaluation | GET, POST | Experiment history or threshold, optional dataset and disable array. GET /evaluation/:id retrieves the frozen experiment and dataset for a permitted user. |

Repeated case and admin path prefixes in this table are abbreviated. Health endpoints at /health and /ready are outside the API prefix.

## Import schema

A JSON file contains an array of Esplora transactions. Each entry requires a 64-hex txid, vin and vout arrays, and status.confirmed. Confirmed records include block_hash, block_height and block_time as epoch seconds. Inputs have txid, vout and prevout, or is_coinbase. Outputs and prevout objects contain integer value, optional scriptpubkey_address, scriptpubkey and scriptpubkey_type. Fee is optional. The importer checks the input and output totals, mainnet address checksums and required fields. It does not run a full Bitcoin node or prove inclusion in a canonical chain.

A small synthetic CSV and a complete JSON example are in the examples directory. The two inputs represent distinct workflows. Create an Import case for the JSON. For CSV, choose the source that should retrieve those identifiers.
