# Bitcoin forensic methodology

## Evidence states

1. **Collected.** The provider response or uploaded file is stored by its SHA-256 digest. The source record refers to the collector, source, time and object key. Public-provider metadata also records the request path and retrieval time.
2. **Normalized.** Each transaction is represented in integer satoshis. Retain the block coordinates, timestamp, input outpoints, scripts, output indexes, fee where available, normalized digest and artifact reference. A confirmed timestamp is a block timestamp, not the time a user clicked Send.
3. **Interpreted.** Versioned rules create review candidates. The graph and trace are views of evidence. They do not prove economic ownership or determine how a particular input was allocated to an output.
4. **Reviewed.** A case reviewer or authorized investigator records the prior status, new status, time, actor and reason. The review record stays attached to that run. An explicitly written report conclusion and independent approval are separate decisions.

## Rule catalog v1.0

| Signal | Trigger | Base | Important counterexample |
| --- | --- | ---: | --- |
| Rapid splitting | More than one output within 3,600 seconds of an observed parent | 55 | Scheduled payout |
| Common input | At least two distinct input addresses | 32 | Shared custody or collaborative spend |
| Candidate change | Two outputs, smaller is less than half the larger, unseen earlier in this snapshot and same script type as an input | 8 | New recipient using the same software |
| Peeling | Consecutive two-output transactions spending the previous larger branch, with a larger branch continuing | 58 | Routine wallet disbursements |
| Consolidation | At least three inputs into one output | 36 | Treasury management |
| Fan-out | At least four outputs | 24 | Payroll batch |
| Dormant activity | At least seven days between a collected parent and spend | 16 | Ordinary long-term holding |
| High value | At least 500,000,000 satoshis in outputs | 36 | An unrelated high-value transfer |
| Possible CoinJoin | At least three inputs and three equal-valued outputs | 78 | Uniform payouts, unrelated joint payment |
| Service interaction | Exact output address in verified service, mixer or exchange labels | 34 | Omnibus service address |
| Possible cash-out | Verified exchange output label | 52 | Exchange deposit without fiat conversion |
| Ransomware reference | A seed involved in the transaction has a verified ransomware label | 80 | Stale attribution or address mislabeling |

Common-input clustering proposes individual links between the first input address and each other unique address. Suspected CoinJoin is excluded by default. An accepted edge is a reviewed hypothesis. A rejected edge leaves a decision record. Enabling a rule does not make all its inputs observable.

## Risk and confidence

For each signal, add its base to the enabled contributions. Default R1 gives six points for seed proximity within one observed hop, six for at least one BTC in outputs, three when any output retains 80% of total output value, six for an exact linked analyst observation, three for a transaction in the preceding 30 days, four for a linked high-confidence observation and seven for a verified mixer output. Multiple references do not repeatedly add the same component. Administrator changes create a new stored model version.

```text
score = floor(min(100, base + sum(contributions)) × quality / 100)
confidence = floor(rule confidence × quality / 100)
Low        0–34
Medium    35–64
High      65–84
Critical  85–100
```

Confidence numbers are heuristic rankings. They are not measured probabilities. A manual trace observation starts with no computed risk points. A matching intelligence record may derive from the same original source. Check independence before relying on corroboration.

Quality starts at 100. Version 1.1.0 also deducts 10 for conflicting verified labels and 5 for an alternate source during expansion. When verified labels disagree, automatic service and ransomware classification for that address is withheld. Penalties are 18 for bounded public history, 12 for imported subsets, 80 for no transactions, 12 for unconfirmed records, 4 for the external history boundary of a nonempty ledger, 10 for missing address context, 10 for labels over one year old and 10 for a prior failed intake. A failed job shows its error. Quality cannot capture unknown omissions in a provider's history. Unsupported chains are excluded at intake.

## Tracing

Version 1.1.0 uses BitcoinFlow 1.2. The checks introduced in 1.0.1 still apply. Starting from an address that only received funds shows its own outputs. The other recipients of that payment are excluded from that address's trace. An address-specific analysis limits incoming amounts, service labels and observations to the selected recipient and applicable transaction observations. The intake overview still examines the entire collection. A trace starting from a transaction ID includes all its outputs. If the recorded spend conflicts with the referenced output's address or value, or two records spend the same output, the branch stops for review.

If a script has no decoded address, transaction tracing requires the same previous output number, amount and complete script bytes. The graph then connects the recorded transactions directly. The inspector shows the previous output. A missing or conflicting script cannot establish a link, and no address is synthesized.

Re-run affected address traces and analyses created in 1.0.0, review any dependent findings and prepare a new report version where necessary. Original snapshots and reports remain unchanged.

The trace uses a breadth-first walk with a hop limit, explicit transaction cap, output minimum, minimum retained share, time bounds and optional label, change and manual stops. Each step matches the exact previous transaction ID and output index. The starting set is the given transaction, spends from the given address, or observed receipts when there are no collected spends. A visited set prevents repeated expansion. The worker commits its next frontier and visited transaction IDs at each hop. A trace with multiple roots or merged inputs can omit alternative paths when it visits a transaction once.

Retained share is the integer percentage of a transaction's total outputs represented by one output. It does not measure how much ransom money survives. A terminal with no recorded spend means the current snapshot has no spend record. Confirm on a wider dataset before calling it unspent. The case balance is observed receipts minus observed spends and can be negative when preceding history is missing.

The compact graph rounds amounts to two decimal places. Use the transaction detail or raw record for exact satoshis. A multi-input address projection repeats output context. The trace uses explicit outpoints, not those displayed address-to-address links.

## Attribution, OSINT and reports

Address screening compares exact strings after Bitcoin normalization with a case-specific list or the OFAC SDN and supplemental comments CSVs from a single publication. The source digest and matched extracts remain in evidence. Matches are unverified observations. Screenings never make a private identity assertion or create an automatic verified label.

Custodian credit records are matched against the case scope, network, transaction ID, output index, address, value, block hash and block time. A signature is evidence of source and integrity. Independent review is required to support the credit, and competing records suppress support. A credit supplies no evidence about other outputs or the sender. No risk score is increased by account data. See [account evidence](docs/ACCOUNT_EVIDENCE.md).

The candidate attribution view separates exact, administrator-attested entity labels, direct analyst observations and related-transaction context. It exposes conflicting verified labels. Document uncertainty and lawful corroboration in an assessment. Only labels with explicit source verification contribute to service signals. No authenticated site, private directory or restricted service is scraped. Real-world identity normally needs independently verified off-chain evidence, such as lawfully obtained service records.

Create a new draft after any change. The report freezes the selected data, limitations, rules and quality information. Its digest covers the snapshot. Approval computes a second digest over the snapshot hash and review history. File downloads receive their own digest and audit entry. The approval seal is a digest. If configured, the application also signs that seal with an Ed25519 server key. This is distinct from a qualified personal signature. Reports support legal preparation and still need expert verification and jurisdiction-specific admissibility review.

## Validation

The research screen accepts versioned labels for the built-in fictional ledger or an imported Bitcoin ledger. See [the investigator guide](docs/WORKFLOWS.md). The built-in reference deliberately omits a plausible collaborator to illustrate false positives. No real ransomware victim or licensed attribution dataset is bundled.

A prediction is compared with an unordered pair, an address in a pair or a candidate change address. Pair and change detectors use the nominal thresholds 65 and 48. Collaborative spends are excluded from pair predictions. The address universe includes observed and labeled addresses. Trace coverage is the fraction of expected transaction IDs reached from the supplied seed. Unexplained stops are approximated by missing expected IDs. Empty transaction truth produces no coverage measurement. The unconfirmed fraction is a limited proxy for incompleteness.

The experiment records median and nearest-rank p95 over ten local normalization and detector runs. Network and queue latency are excluded. Provider error rate is calculated from optional, investigator-supplied attempt and failure counts. Missing counts remain unmeasured. Threshold and exclusion controls permit comparisons within the same ledger. Accuracy, generalization and operational time savings require independent validation.
