# Verification for CryptoForensics 1.2.0

The following results were observed on the Cloud workspace. All account details and signatures used for tests were fictional. The two public checks used published data.

| Check | Observed result |
| --- | --- |
| Backend | 38 examples passed. The new cases include rejection of mismatched payment data, unknown or incorrect issuer signatures, expired records, cross-case lookups, duplicate receipts, competing claims, unauthorized views and approval of stale drafts. |
| Account details | A simulated private configuration used temporary Ed25519 keys and a temporary vault key. The encrypted evidence could be opened with a fresh authenticator code. Reusing that code was refused. An incorrect vault key prevented opening. Removing the issuer disabled the source. |
| Browser | All five Playwright workflows passed with public collection enabled, including independent account review, the 390-pixel layout, a single output match within a payment trace, report approval and downloads, case and administration pages and live Blockstream collection of a 2009 transaction and its two spends. The expected auditor write refusal returned HTTP 403. |
| Public reference coverage | Two Treasury files with matching publication paths produced 523 valid listing and Bitcoin address pairs in the tested snapshot. 252 came from main remarks and 271 additional pairs from supplemental comments. Nine malformed references were skipped. Results vary with the source and are neither an entity count nor a measure of accuracy. |
| Packaging | TypeScript, Prettier and the Vite production build passed. A clean ZIP extraction ran setup, migration and seeding against a new database. All 38 examples passed again. The generated JavaScript and CSS matched the preview byte for byte. Docker Compose configuration validated. |
| Preview upgrade | Backed up the development database and evidence before migration. Verified the existing three evidence items, two snapshots and 27 audit events afterward. Health reported 1.2.0 and readiness returned HTTP 200. The served JavaScript matched the production build. |
| Test store | After browser testing, the integrity verifier checked 18 evidence items, four report snapshots, eight exports and 126 audit events. |
| Sample report | The 15-page training report has 69 transaction entries and six trace outputs. Only the exact credited output carries the custodian link. The account holder and customer reference were absent from the PDF text and JSON. Snapshot and review digests verified. No independent signature is claimed for the training example. |

No real institution supplied account records. There was no validation against a private exchange directory or independent identity dataset. Deployment with an actual institution requires authorized records, an independently established signing key, private infrastructure and acceptance testing. No claim of attribution accuracy, ownership, guilt or legal admissibility follows from these tests.

[Custodian integration and limitations](ACCOUNT_EVIDENCE.md) · [Feature review](FEATURE_REVIEW.md)

## Previous verification for 1.1.0

The Docker checks in this section cover the earlier release. The current release was run natively in the Cloud workspace.


The checks below used native Ruby 3.4.13, Rails 8.1 components, PostgreSQL 17, Redis, Sidekiq, Node and Chromium on the Cloud workspace. Browser tests use fictional accounts and disposable case data. The test database is separate from the preview.

| Check | Observed result |
| --- | --- |
| Ruby and API | 30 examples passed with zero failures. Includes live-provider fixture contracts, cursor resume, alternate-source recording, mismatched spend rejection, role restrictions, OTP enforcement, review separation, signed approvals, archived cases, recovery and packaged examples. |
| Frontend | TypeScript, Vite production asset compilation and Prettier checks passed. |
| Browser | Three workflows passed. They covered screening receipts, hold and release, research comparison, a phone-width layout check, new case intake, analysis, table and graph, trace, saved finding, cluster review, OSINT, evidence, reviewer approval, four file downloads, locked case, auditor write denial and case and administration routes. The expected write denial was HTTP 403. |
| Simultaneous use | Eight concurrent test sign-ins succeeded after adjusting audit locks. This checks a specific concurrency issue and does not establish commercial throughput. |
| Accessibility | After contrast improvements, axe-core reported zero violations across the dashboard, attribution, evaluation and trace pages for the selected WCAG 2.0/2.1 A and AA checks. No complete accessibility audit has been performed. |
| Exact output test | Starting with one recipient in a two-recipient payment produces a single receipt and no unrelated alert. Starting from the transaction retains both outputs. Conflicts stop the branch. |
| Live browser workflow | An additional opt-in Playwright test passed using the public 2009 transaction beginning f4184fc5. It created a Blockstream case, collected both spends, traced them to the next hop, verified two graph links and opened the inspector for the script match. It used no proprietary data. |
| Staging configuration | Boot and migrations passed in an isolated staging database with HTTPS requests to the Rails test interface. There were no seeded accounts. MFA was mandatory and the shared training login returned HTTP 403. No external storage or email was used in this check. |
| Public Bitcoin collection | A one-level Blockstream expansion on an early public Bitcoin transaction captured three transactions from four responses. The public genesis address test paused after 26 records and resumed to 51 after a second page. The earlier adapter check returned the expected genesis transaction from both providers. Counts depend on provider state. |
| Public source matching | Treasury's main SDN CSV was fetched through its published redirect. The parser returned 252 usable XBT reference records and skipped nine invalid entries in that snapshot. This checks parsing and source access. It does not represent all sanctions or total unique entities. |
| Stored integrity | The test-store verifier checked 17 evidence items, five snapshots, 12 exports and 145 audit events after the browser runs. |
| Restore | A PostgreSQL custom-format dump and local object copy passed a SHA-256 manifest check. The dump was restored to a separate database, upgraded and checked against the copy. Three evidence items, two report snapshots and 27 audit events verified. The same original records verified after preview migration. |
| Example report | Generated a fictional report with 69 transaction entries and six supporting trace outputs. Checked the JSON approval and snapshot digests, extracted the text from the 15-page PDF and inspected its rendered overview diagram. Independent signatures were tested with a temporary test key. The sample itself uses a digest. |
| Preview | Health returned 1.1.0. Readiness returned HTTP 200 on the non-loopback interface with the preview hostname. The served JavaScript and stylesheet matched the tested build. |
| Clean installation | Extracted the source ZIP in a separate directory. Ran `bin/setup --no-start` against a new test database, including migrations and seed data. All 30 examples passed again, the sample report digests verified and the generated JavaScript matched the preview build byte for byte. |
| Docker | Compose configuration validated. Built the 313 MB application image with the Cloud build host's CA bundle mounted only during setup. A non-root container served HTTP 200 for health, sign-in and JavaScript. A second run with a fresh database and local Redis migrated, seeded three cases, five users and two reports, ran maintenance, returned HTTP 200 for readiness and generated a PDF. PostgreSQL and Redis were host services in this test. The entire Compose stack was not started. |

Browser timeouts allow 75 seconds per action or assertion, 90 seconds per navigation and 600 seconds per test on shared hardware. The final default suite took about four minutes. The separate public transaction check took 44 seconds. The initial 1.0.1 checks had timed out with a 20-second limit.

The image keeps the application code read-only for its service account. Use `bundle check --dry-run` to inspect installed gems. A plain `bundle check` attempts to rewrite the lock file and fails with a permissions error. The application and worker use `bundle exec`.

The checks do not establish real-world attribution accuracy, evidentiary admissibility, legal authorization, sustained performance or reduced investigation time. SMTP delivery, managed S3 recovery, external monitoring, independent cryptographic key custody and a production deployment were outside these tests.
