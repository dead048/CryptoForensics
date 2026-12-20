# Security, deployment and recovery

## Use boundary

The default configuration is an isolated demonstration. It allows users to select privileged demo roles. It must never contain real evidence or be offered as an operational public service. Only analyze records obtained with authorization. The distribution includes no private keys. The application has no wallet control functions, restricted-site crawlers or private identity lookup services.

## Private custodian data

Follow the [issuer guide](docs/ACCOUNT_EVIDENCE.md). Configure `ACCOUNT_ISSUERS_FILE` and `ACCOUNT_VAULT_KEY` only in a private environment with explicit authority. Restrict the Review, Lead and Administrator roles to personnel authorized to view custodian disclosures across their organization. Keep request and response bodies out of reverse proxy, analytics and exception logs. Ensure no record is entered in unprotected notes or file inputs. The file integrity drill alone cannot confirm that a restored encryption key can read private records. Test authorized retrieval in isolation.

## Threat model

| Risk | Implemented control | Remaining responsibility |
| --- | --- | --- |
| Wrong case or tenant | Session resolves a user, then scopes by organization, assignment, role and lock state. Nested IDs are resolved under the authorized case. | Test each new endpoint, review access lists and provision a separate operational tenant. |
| Session or account abuse | BCrypt, Rails encrypted signed cookies, expiry, CSRF checks, account epoch revocation on password and role changes, token digests, request limits | Staging and production require authenticator enrollment. Validate identity proofing, account recovery, infrastructure access and organizational sign-in policy. |
| Corrupt or malicious exhibit | Strict text extensions and content checks, 2 MiB limit, isolated object path by hash, forced attachment downloads, hash verification | Quarantine and scan incoming material. Only UTF-8 text, CSV and JSON are supported. Use a hardened viewer for downloads. |
| Source manipulation | One provider per case, immutable captures, normalized hashes, conflict rejection, provenance and limitations | Verify public responses independently. A label may be stale or inaccurate. Use a trusted node or separately attested evidence for formal conclusions. |
| Network disclosure | Server-chosen HTTPS blockchain endpoints. Manual source URLs are stored as text and never fetched. | Set outbound allowlists, minimize query exposure and review the public operator's terms. Treat provider configuration as privileged. |
| Evidence tampering | PostgreSQL triggers on selected immutable rows, SHA-256 records, hash-linked audit history and approval seals | Require database privilege separation, object lock, external digest anchoring, secured time and independent signature infrastructure. |
| Availability | Provider timeout, explicit fallback, retry, cache, PostgreSQL checkpoints, recovery command and health endpoints | Add watchdogs, alerts, tested automated recovery and queue monitoring. No silent failover. |

## Environment profiles

Development and test allow controlled demo data. Staging and production reject demo mode, require a storage bucket, database and Redis URLs, a host and an external Rails secret, and force SSL. Use distinct accounts, networks, secrets, database names, buckets and queues. Test with a case-free release environment before importing anything.

Run a managed PostgreSQL instance with encrypted disks, restricted network access and point-in-time recovery. Use authenticated TLS to Redis and PostgreSQL, a private S3-compatible bucket with encryption and versioning, an audited secret manager, trusted TLS ingress and a central log sink that removes identifiers, query strings and tokens. Place the web service behind a trusted proxy with request-size and rate limits. Set BEHIND_TLS_PROXY only when the ingress enforces TLS. Set APP_HOST to the exact hostname and APP_URL to its HTTPS origin. Never use Compose demo credentials outside local testing.

For a new non-demo environment, start with an empty database. Set RAILS_ENV to staging or production and DEMO_MODE to false. Supply SECRET_KEY_BASE through secret management, STORAGE_BUCKET, AWS_REGION, credentials through workload identity, and optional STORAGE_ENDPOINT. Configure authenticated SMTP with STARTTLS. Use bin/provision_admin once from a trusted operator terminal. Invite other accounts through Administration. Deployment environments must not ship with a preconfigured user or shared password.

```sh
npm ci && npm run check && npm run build
bundle install
bundle exec rails db:migrate
bundle exec ruby bin/provision_admin
bundle exec puma -b tcp://0.0.0.0:3000
# separate worker process under the same release
bundle exec sidekiq -r ./config/environment.rb -c 3
```

The web and worker must share the same object store, application release and environment settings. Restrict source tree permissions and use a separate migration role. Set deployment-specific health checks at /health and /ready. The latter checks PostgreSQL and Redis. Monitor worker availability, disk or S3 access, queue age, job errors, hash mismatches and authorization denials separately. The current release uses app logging and an admin health view. External alert routing and a full degraded-mode policy remain deployment work.

## Release checklist

- [ ] Demo disabled, no demo users or fixtures, independent security review completed.
- [ ] Enforced identity policy and MFA, least-privilege roles, correct assignments and session revocation tested.
- [ ] Encrypted services, object version retention and TLS configured. No storage or provider secrets in client bundles or logs.
- [ ] CSRF, CSP, rate limiting, trusted proxy settings and download checks exercised at the actual origin.
- [ ] Logs scrubbed of sensitive evidence and reset or invite tokens at every layer. Time source and alert delivery verified.
- [ ] Migration and worker compatibility tested on a restored copy. Previous release image retained. Security and build checks reviewed.
- [ ] Backup schedule, legal hold policy, immutable audit archive, retention review and restore drill approved by an accountable operator.
- [ ] Access, recovery, large-case response times, accessibility and independent evidentiary validation accepted.

## Backup and recovery runbook

1. Enable managed database backups and bucket versioning. For a separate export, place writers and workers in maintenance mode and run bin/backup on an authorized host with pg_dump, GNU coreutils and, for bucket storage, the AWS CLI. Set BACKUP_ROOT to an encrypted private destination. The script creates a UTC directory containing workspace.dump, objects and SHA256SUMS. Use a scheduler under a dedicated backup identity. Example daily invocation in a trusted job environment with the variables injected separately.
   
   ```text
   15 2 * * * /srv/cryptoforensics/bin/backup
   ```
   
   A scheduled command alone does not coordinate a write freeze. Use a prearranged maintenance window or managed coordinated snapshots. Protect backup digests separately. Do not treat Redis as primary evidence storage.
2. During recovery, stop workers, block external writes and preserve the affected systems. Choose a consistent database and object recovery point. Create a completely new empty database and isolated object destination. Keep any affected evidence unchanged.
3. In the chosen backup directory run `sha256sum --check SHA256SUMS`. Set RESTORE_URL to the new database. Run `pg_restore --exit-on-error --no-owner --dbname="$RESTORE_URL" workspace.dump`. Restore the matching object versions into a new isolated object root. Avoid new live provider requests during a drill.
4. From the project root run `DATABASE_URL="$RESTORE_URL" RESTORED_OBJECTS="$OBJECT_ROOT" bundle exec ruby bin/verify_restore` with the same release configuration. The verifier reads every restored evidence and export object, report snapshot, review seal and audit chain. Compare counts to the backup inventory. Manually review one independently approved report and verify that an auditor cannot edit it.
5. Record the recovery point, duration, counts, failures and operator sign-off. Reconcile pending runs against the database before restarting workers. Reopen the service after approval. Retain the original backup and forensic incident record.

Roll back the application image first only if the database schema is backward compatible. Otherwise recover the previous image with its matching backup into a fresh environment. Never reverse an immutable evidence migration on the live database to repair an incident. Retention settings mark review intervals. They do not delete files, override a legal hold or schedule destruction.

## Sign-in and recovery

In staging and production each individual must set up a time-based authenticator before accessing the workspace. After entering a password, add the setup key to a standard TOTP app and submit a new six-digit code. Enrolled accounts need a fresh code for login and password reset. The latest accepted interval cannot be reused. Rails encrypts the authenticator secret under a key derived from SECRET_KEY_BASE. Store and recover this secret through a protected key manager. Losing it can prevent sign-in.

Set REQUIRE_MFA=true in individual-account development environments to exercise enforcement. Disable DEMO_MODE first. Shared training accounts are deliberately ineligible for enrollment. Individual users can enroll through the profile menu under Account security. Mandatory enrollment cannot be disabled in the UI. There is no self-service lost-device bypass. Plan identity-verified administrator-assisted recovery and test key recovery before deployment.

## Report approval

An optional Ed25519 signature binds the review seal to the configured server key. Supply REPORT_SIGNING_KEY_FILE as an absolute path to a restricted, read-only PEM private key mount on the backend. Never reuse a blockchain key. Distribute the corresponding public key through an independent trusted channel. The signature attests to a server-side approval of the snapshot and review array. It does not authenticate the individual reviewer separately, certify the exported PDF, provide a trusted timestamp or confer legal admissibility.

Verify exported JSON with a trusted public key using the following command.

```sh
bundle exec ruby bin/verify_report report.json /trusted/approval-public.pem
```

Supplying a public key requires a valid signature. With no signature and no public key, the verifier checks only the snapshot and review digests. Retain external copies of the expected file digests for all other formats.

## Scheduled maintenance

The local Compose profile runs bin/maintenance every five minutes. For a native deployment schedule `bundle exec ruby bin/maintenance` under the worker environment at the same interval. The demonstration preview uses native processes and has no recurring housekeeping schedule. The job requeues stale tracing and expansion work after 15 minutes. It skips paused jobs. It moves overdue active or locked cases into the archived state only when they have no preservation hold or unfinished jobs. The retention clock begins at creation or last renewal. A hold prevents archiving until an authorized lead records a release. No automatic deletion takes place. Reopening an expired case requires renewal or a hold to prevent re-archiving. Configure a separate approved disposal process where applicable.
