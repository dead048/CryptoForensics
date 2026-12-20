# CryptoForensics architecture and delivery plan

## Purpose and decision boundary

An investigator collects a bounded set of Bitcoin transactions and records what can be reproduced from it. A label, structural signal or service deposit can guide the next investigation step. Only a person can record an assessment, accept a candidate relationship, write a conclusion or approve a report. A verified label means an administrator attested to its source. It does not verify a natural person.

## Components

```mermaid
flowchart LR
    Browser[React and TypeScript] -->|Same-origin session and CSRF| Rails[Rails 8.1 and Puma]
    Rails --> Policy[Role and case policy]
    Policy --> DB[(PostgreSQL)]
    Rails --> Jobs[Redis and Sidekiq]
    Jobs --> Worker[InvestigationJob]
    Worker --> Provider[Demo or Esplora]
    Worker --> Analysis[Bitcoin normalization and rules]
    Analysis --> DB
    Rails --> Reports[Reporting and Prawn]
    Reports --> Objects[Local objects or S3]
    Worker --> Objects
    Rails --> Objects
```

| Layer | Modules | Responsibility |
| --- | --- | --- |
| Browser | web/main, ui, dashboard | History routes, application shell, keyboard search, React Query cache, role-aware actions |
| Review | web/case, Graph, records, admin | Graph projection, trace paths, case evidence, decisions, reports and evaluation |
| Request | ApiController, SessionActions, CaseActions, AdminActions | Request IDs, inputs, session, CSRF, authorization, organization-scoped records, audit |
| Storage | Active Record, db/migrate, Integrity | Relational case and identity boundaries, typed amounts, versioned JSONB snapshots, binary artifacts |
| Providers | BlockchainProviders, DemoProvider, ChainAdapter, Bitcoin, Collection, HistoryCollector | Live or synthetic capture, import preview, validation and normalization |
| Analysis | Analysis, Traversal, InvestigationJob | Parameter capture, explainable detectors, checkpoints and path recording |
| Reporting | Reporting, FlowExhibit, ApprovalSignature, Report, ReportExport | Frozen scope, reviewed versions, hashes and HTML, PDF, JSON and CSV output |
| Custodian records | CustodianReceipt, AccountEvidence, account_links, account_reviews | Case-specific payment reference, issuer verification, restricted disclosures, immutable decisions and redacted reporting |
| Research | Evaluation, Experiment | Isolated fictional or imported ledger and truth, model comparisons and experiment exports |

The code uses Rails components through railties, Active Record and Action Pack. The server renders the document shell. Vite builds a self-hosted React UI with a Fluent-inspired navy navigation rail, Inter typography and Lucide icons. D3 draws data-dependent activity sparklines. A purpose-built SVG view maps the bounded Bitcoin graph. Assets require no remote font or analytics service.

## Ingestion and analysis

```mermaid
sequenceDiagram
    actor Analyst
    participant API
    participant Queue as Sidekiq
    participant Source
    participant Store as Evidence store
    participant DB as PostgreSQL
    Analyst->>API: Scope, provider, seeds or import
    API->>DB: Authorize, validate, save and audit
    API->>Queue: Enqueue run ID
    Queue->>Source: Read selected records
    Source-->>Queue: Response with transaction metadata
    Queue->>Store: Store original bytes by SHA-256
    Queue->>DB: Normalize, deduplicate, index and snapshot
    Queue->>DB: Apply rules or commit a trace hop
    Analyst->>API: Poll progress and inspect findings
    Analyst->>API: Record decision and reason
    API->>DB: Save prior state, actor and audit event together
```

A case selects one provider. The public adapter uses HTTPS and a provider-specific cache key, expiry of 120 seconds, one retry for transient errors, a 30-request minute quota, and temporary cooling after three failures. Error states preserve earlier committed evidence. The dedicated expansion job can use the other enabled public source after explicit permission. Each substitution records the failure and replacement. Every committed response advances a checkpoint under the case lock. The next step fetches outside that lock and rechecks the job, authorization and cursor before saving. A rate-limit delay or process restart can resume the saved queue. The demonstration adapter generates source records before normalization and uses no real victim database.

## Evidence for a credited account

The application can prepare a single payment reference for authorized delivery outside the system. An approved institution returns a signed file. The backend checks the configured public key and the recorded output before encrypting the original with a separate vault key. Only redacted metadata goes to the case workspace. Access by a permitted reviewer requires a recorded purpose and, outside training, a fresh authenticator code. Decisions use append-only records. The trace view shows current links separately from the frozen run. OSINT report drafts preserve their own redacted snapshot and check for changes at approval.

## Graph and review

```mermaid
flowchart TD
    Tx[Transaction snapshot] --> IO[Inputs and indexed outputs]
    IO --> Projection[Directed address or transaction view]
    Projection --> Graph[SVG, filters, legend, table]
    Tx --> Trace[Previous txid plus output index]
    Trace --> Checkpoint[Hop checkpoint and stop reasons]
    Tx --> Scores[Rule results and quality-adjusted risk]
    Scores --> Human[Analyst decision]
    Labels[Source register and exact labels] --> Human
    Human --> Draft[Selected evidence and report snapshot]
    Draft --> Review[Independent review]
    Review -->|Return for changes| Draft
    Review -->|Approve| Seal[Sealed version]
    Seal --> Exports[File hash, stored export and custody event]
```

The graph view expands a bounded number of columns and displays at most 18 nodes per level. The dashboard shows an illustrative subset of outgoing relationships. Full case data is fetched within a collection cap. The server graph endpoint also supports indexed address pivots and date filtering. The UI does not stream an unrestricted ledger. Use a transaction view when several inputs contribute to the same payment.

## Persistence choices

The migration is the authoritative schema. Each user belongs to one organization. Memberships restrict assigned analysts. Organization provider settings, model history and rule switches live in organization settings. Model values and rule versions are copied into runs. Dossiers use the cases table. Normalized inputs and outputs use JSONB within immutable transaction rows. Block coordinates are on the transaction. Address inventory is materialized by case and refreshed on collection. GIN indexes support JSON containment. Findings store their evidence, confidence, risk factors and reviewer history. Candidate edges carry their two address members. Run rows hold snapshots and trace checkpoints, and trace_paths stores one row per output. Evidence items represent source captures and uploads. Report snapshots contain the selected sections. The audit log serves as the event and custody register.

The schema deliberately consolidates the brief's proposed auxiliary tables. Snapshot hashes use recursively sorted JSON keys with array order preserved. Raw object digests cover the original bytes. PostgreSQL triggers block ordinary update and delete operations on ledger records, evidence metadata, audit rows, completed runs and approved reports. These safeguards do not secure a compromised database administrator. Protect object versions and anchor audit digests outside the application before operational use.

Example query to inspect with representative data in a test database. Planner choices depend on selectivity. Small cases may use a sequential scan.

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT txid, time FROM transactions
WHERE case_id = 3 AND (
  inputs @> '[{"address":"example"}]'::jsonb OR
  outputs @> '[{"address":"example"}]'::jsonb
) ORDER BY time;
```

## Phased delivery and remaining gates

| Stage | Implemented | Further work before expanding scope |
| --- | --- | --- |
| 1 · Core investigation | Auth, role policy, intake, Bitcoin normalization, risk, graph, audit, exports | Independent source validation and larger fixture corpus |
| 2 · Investigator | Sidekiq, hop checkpoints, paged address history, spend expansion, local source screening, evidence hashes, independent review, locked versions, optional Ed25519 signatures and live Esplora adapters | Large report queues, validated timestamp service and broader reference coverage |
| 3 · Operations | TOTP enforcement, health and readiness, job recovery, preservation holds, scheduled archive, optional S3, provider limits and fallback, backup and local restore checks | Managed recovery drills, external audit anchoring, key management, metrics alerts and independent security, accessibility and load testing |
| 4 · Research | Imported or synthetic ledgers, versioned labels, confusion matrices, run comparison, thresholds, timing samples, JSON and CSV | Calibrated confidence, licensed ground truth and independent holdout validation |

The Bitcoin Core RPC class reports planned status. Adding a chain requires a separate validated address, units, normalization, block and relationship contract and its own independently tested rule set. Bitcoin heuristics must never be reused on another chain without validation.

## Capacity and failure behavior

The release targets small investigative teams and bounded cases. The home query covers the most recent 200 accessible cases and the latest 40 jobs. The case activity view shows up to 250 events. The trace dialog and custody export retrieve subsequent 500-row pages through the API. Workspace and report lists omit the full snapshot payload. Keep live requests narrowly scoped. Tests cover controlled provider failure, immutable snapshots, record validation, review, workflow and routing. No claim of commercial-scale throughput, full network coverage or evidentiary certification is made.
