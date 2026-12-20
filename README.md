# CryptoForensics

Bitcoin payment investigations for authorized analysts. A Rails workspace with real evidence capture, deterministic analysis, decision history and signed-off report versions. Use the demo with fictional data only. Never submit credentials, seed phrases, private keys or personal case evidence to the demo.

## Release 1.2.0

[Review a custodian record](docs/ACCOUNT_EVIDENCE.md) · [See a sample PDF](examples/sample-report.pdf)

The Attribution and transaction pages now match approved issuers’ signed account credits to exact Bitcoin outputs. An independent reviewer can inspect separately protected account details. A matching credit only identifies what the institution recorded. The shared demo accepts fictional account records only. Treasury screening now combines the main list with its supplemental comments from the same publication.

When upgrading from 1.1.0, back up PostgreSQL and the object store. Run `bundle install`, `npm ci`, `npm run build` and `bundle exec rails db:migrate`, then restart Puma and Sidekiq. Configure private issuers separately.

## Release 1.1.0

[Investigator guide](docs/WORKFLOWS.md) · [Verification results](docs/VERIFICATION.md) · [Limitations](docs/FEATURE_REVIEW.md)

New workflows cover paged Bitcoin history, downstream spend collection, explicit alternate-provider consent, exact source matches, signed approvals, retention holds, authenticator enrollment and custom benchmark comparisons. Existing installations should back up the database and evidence, run bundle install and npm ci, rebuild with npm run build, run bundle exec rails db:migrate, then restart the web and worker services. Historical report snapshots remain unchanged.

## Run locally

Docker Compose brings up PostgreSQL, Redis, a one-time migration and seed process, Puma and Sidekiq. It uses local-only demo credentials.

```sh
docker compose up --build
```

Open [the dashboard](http://localhost:3000/) or [choose a role](http://localhost:3000/login). In development, a new session visiting the root opens the demo administrator workspace. The public introduction is at [/welcome](http://localhost:3000/welcome). Sign out from the profile menu to switch roles.

For a native installation use Ruby 3.4, Bundler, Node 24, PostgreSQL 17, Redis 7.4 and DejaVu Sans fonts. Start PostgreSQL and Redis first. The current OS user needs a PostgreSQL role with database creation rights, or supply a connection URL for an existing database. Export the variables from .env.example as needed. The app reads process environment variables directly.

```sh
bin/setup                 # install, build, migrate, seed and start
bin/setup --no-start      # prepare without starting
bin/dev                   # subsequent web + worker starts
```

The private Cloud preview already has a local toolchain and data under /workspace. Use bin/dev there if the preview ever needs a manual start. External installations do not require the Cloud toolchain.

## Demo accounts

All five accounts use **ForensicsDemo!26**. These credentials and the one-click login apply only in a non-deployed demo. The synthetic seed loads three cases, one locked, two active, two report versions across cases, synthetic intelligence sources, initial decisions and an audit history.

| Account | Capabilities |
| --- | --- |
| administrator@demo.test | Administration, evaluation settings, full case management |
| lead@demo.test | Create, assign, lock, reopen, archive and review cases |
| analyst@demo.test | Collect, trace and prepare drafts on assigned cases |
| reviewer@demo.test | Review, annotate and approve another author's draft |
| auditor@demo.test | Read locked or archived cases, examine metadata and export approved reports |

## Walk through the evidence

1. Open **Cases → Blackridge Logistics**. Inspect the seed, collection time and data quality. Choose **Attribution** for exact address matches, label sources, linked observations and assessments.
2. Choose **Transaction graph** to inspect the relationships. Switch to the table for a text equivalent. Each amount belongs to an output. Repeated multi-input connections cannot be summed.
3. Open **Addresses** and select the payment address. **Trace funds** follows previous-output references in the collected snapshot. Select **View paths** to inspect retention, boundary conditions and stop reasons. Save an observation for human review.
4. Review a **Cluster** with a reason. Check **Findings** for scores, component points, assumptions and false positives. The latest completed analysis drives those two views. Previous results remain on the run that produced them.
5. Add an observation through **OSINT**, link the exact address, and run analysis again. Attach plain-text exhibits under **Evidence**. Verify the hashes.
6. Use **Reports → Create report**. Choose sections and findings. Sign out, sign in as a different reviewer, inspect the snapshot, add a review note and approve. Download the report and record the file SHA-256 shown after export. A lead can lock the case under case settings.

## Collection choices

| Source | How to use it | Scope |
| --- | --- | --- |
| Demo | New case → Demo → Use sample address | Reproducible synthetic ledger. Any other valid demo seed starts a fictional example. |
| Mempool | Select Mempool in a new case | Public Esplora endpoint, default https://mempool.space/api |
| Blockstream | Select Blockstream in a new case | Public https://blockstream.info/api |
| Import | Create an Import case, then Intake → Import CSV / JSON | Paste no credentials. Preview the exact file before confirming. |

No public-provider key is required. An administrator can test connections and set the sources available for new cases in **Administration → Providers**. A live request discloses the queried public identifier to the selected operator. Use only authorized sources. Initial intake collects a single transaction or the most recent address page. Use **Collect history** to request older pages, retrieve subsequent spends and allow an alternate source if needed. Conflicting records stop the collection. Check the scope and any skipped records before relying on the result.

CSV uses a single `seed` header and 1–50 mainnet addresses or txids. JSON is an array of 1–500 Esplora-format transactions with vin, vout and status. See [the API guide](API.md). File size limit is 2 MiB. The case limit is 2,000 transactions. Only Bitcoin is implemented.

## Verification

Use an isolated database ending in _test. Do not point these commands at operational resources. Playwright writes fictional test cases and decisions.

```sh
export RAILS_ENV=test REDIS_URL=redis://127.0.0.1:6379/9
export TEST_DATABASE_URL=postgresql://127.0.0.1:5432/cryptoforensics_test
bundle exec rails db:create db:migrate db:seed
bundle exec rspec
npm run check && npm run build
PORT=3012 bin/dev
# From a second terminal, with Chromium installed
CHROMIUM_PATH=/usr/bin/chromium npm run e2e
```

For an alternate browser binary, install Playwright Chromium and set CHROMIUM_PATH to its executable. Test the route at TEST_URL if port 3012 is unavailable. The suite covers independent report approval, four downloads and server-side auditor denial. The isolated provider failure test uses controlled provider responses. To exercise the live historical transaction test, run TEST_PUBLIC_BITCOIN=true npm run e2e -- e2e/public-history.spec.ts against the test server. This sends a well-known 2009 transaction ID and the corresponding spend IDs to Blockstream and creates a test case. The default suite skips this connection.

## Troubleshooting

- **Jobs remain queued.** Check the Sidekiq process, database and Redis URLs in both processes. Use Administration → System health. After a worker interruption, pause and resume a running trace. For a failed run, choose Retry.
- **Provider errors.** Inspect the failure message and the evidence register. Wait for rate limits to clear. If an existing record conflicts, open a separate case. Keep original evidence unchanged.
- **No graph.** Confirm that transactions exist, the selected seed appears in those transactions and the filters include them. Unknown scripts and unconfirmed transactions can lack graph or timeline information.
- **Password reset.** Demo accounts receive an on-screen test link. Configure SMTP outside demo mode. Account invitation links are issued to an administrator for secure manual delivery.
- **Cannot approve.** The author cannot approve the same version. Use an independent reviewer. A sealed version is immutable. Make a new draft for changes.

## Project guide

[Feature review](docs/FEATURE_REVIEW.md) · [Architecture and phased plan](ARCHITECTURE.md) · [Methodology](FORENSIC_METHODOLOGY.md) · [Routes and API](API.md) · [Security and recovery](SECURITY.md) · [Contributing](CONTRIBUTING.md)

This is a working investigative reference release. Deployments handling real evidence require operational hardening, validation against a suitable dataset, legal review and explicit access controls. No proprietary entity directory is included. A probabilistic signal does not establish identity, ownership, guilt or admissibility.

## Included examples

[Dashboard capture](docs/dashboard.png) · [Synthetic report](examples/sample-report.pdf) · [JSON report](examples/sample-report.json) · [Screening CSV](examples/address-list.csv) · [Research benchmark](examples/benchmark.json) · [CSV seed](examples/seeds.csv) · [Esplora JSON](examples/transactions.json) · [Verification results](docs/VERIFICATION.md)
