# CryptoForensics 1.2.0 feature review

**Recommended use** — Demonstrate a complete Bitcoin investigation on fictional evidence, test independent benchmarks and validate collection with authorized public identifiers. Keep real evidence and identifying information out of the shared preview.

## What works and where it stops

| Goal | Implemented and checked | Limits |
| --- | --- | --- |
| 1. Create a scoped case | Case creation, assignments, review, case locking, hold enforcement and refusal of unauthorized edits. | The shared demo uses training roles. Operational tenants require separate infrastructure. |
| 2. Collect seeds and files | CSV seeds, JSON transactions, preview, evidence upload and integrity checks. | Text, CSV and JSON up to 2 MiB per evidence file. |
| 3. Retrieve public data | Mempool and Blockstream adapters, older address pages, downstream output checks, explicit alternate source permission and recorded provenance. | 2,000 transactions per case, bounded requests and provider-dependent coverage. No Bitcoin Core RPC or other chains in this release. |
| 4. Normalize transactions | Bitcoin address validation, integer satoshis, block fields, inputs, output indexes and reference validation. | The application cannot independently prove consensus or resolve chain reorganizations. |
| 5. Trace payments | Frozen multi-hop traversal, exact output references, stop reasons, checkpointing and interrupted job recovery. | The trace covers recorded spends. Missing history is an evidence gap. |
| 6. Assess wallet relationships | Candidate change, common input, consolidation, rapid splitting, peeling and possible CoinJoin rules. Decisions include human review. | Shared custody, collaborative transfers and routine services can produce false positives. |
| 7. Inspect evidence | Interactive graph, table, timeline, address and transaction pages, saved trace observations and flow exhibits. | Multiple inputs do not identify how a payment was allocated. Inspect the transaction details before totaling any flows. |
| 8. Enrich and investigate attribution | Exact screening on both Treasury files, authorized CSV and fictional bulletins. Case-bound signed custodian records, encrypted account details, conflict handling, independent review and payment-specific links. | No private identity directory or automated dark web crawling. An address match cannot establish personal identity, control or criminal activity. |
| 9. Prioritize alerts | Versioned, explainable rules and scores with quality penalties. | These prioritize review. Independent accuracy and time savings have yet to be measured. |
| 10. Preserve evidence | File hashes, review records, audit chain, archival schedule, holds, authenticator codes and a local backup restoration exercise. | Separate managed recovery, independent audit anchoring and operational key custody require deployment work. |
| 11. Approve and export | Independent review, PDF, HTML, JSON and CSV, complete in-scope flow register, recorded supporting paths and optional Ed25519 signatures. | A signed approval is distinct from a qualified personal signature or court certification. The preview uses digest-only approvals. |
| 12. Reproduce and evaluate | Frozen inputs, clone runs, versioned benchmark imports, pair and address confusion matrices, thresholds, rule comparisons and exports. | Use a validated independent labeled dataset for conclusions. Keep the corresponding application version to replay historical logic. |

## Before operational use

1. Define data authorization, jurisdictional reporting standards, identity verification and team roles. Provision a separate non-demo environment.
2. Compare provider results against independent history and use held-out ground truth to quantify precision, recall and workflow time.
3. Complete managed recovery, monitoring, security, accessibility and sustained load tests under the intended deployment conditions.
4. Require qualified forensic and legal review of any proposed real-world attribution.

For 1.0.0 users, rerun address analyses and traces that could have followed a different recipient's spend. Version 1.0.1 corrected this issue. This release retains that fix and preserves earlier snapshots.

[Investigator guide](WORKFLOWS.md) · [Test record](VERIFICATION.md) · [Methodology](../FORENSIC_METHODOLOGY.md) · [Deployment](../SECURITY.md)
