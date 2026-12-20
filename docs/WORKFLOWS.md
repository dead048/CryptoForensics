# Investigator guide for 1.2.0

[Account evidence walkthrough and private deployment guide](ACCOUNT_EVIDENCE.md)

## Demonstrate the workflow with fictional evidence

1. Open **Cases → Blackridge Logistics**. This example includes a payment address, a synthetic ledger and fictional service labels.
2. In **Attribution**, choose **Screen addresses**. Select the fictional bulletin. The training bulletin deliberately includes a matching address. Run screening, check its receipt and open the source register. Repeat screening to see that existing observations are deduplicated.
3. In **Fund tracing**, choose **Run analysis** to incorporate the new source. Inspect the scores, explanations and limitations under **Findings**. A source match is a lead for review.
4. Select **Trace funds**, set a two-hop limit and start the job. Open **View paths** to compare each transaction ID, output index, amount, observed spending transaction and stop reason. A missing spend only describes the collected evidence.
5. Choose **Save as finding** and explain the limits. Review candidate clusters separately. In **Reports**, create a draft including the saved finding and Graph. A saved trace finding includes its underlying paths. The flow register preserves every selected input and output once. The PDF diagram previews the first six transactions with up to three branches per side.
6. Sign out and choose **Reviewer** at /login. Inspect the report and approve it only after review. Export PDF, JSON, HTML or CSV. Download the JSON when checking the snapshot and approval independently.

## Collect older transactions and follow spends

Create a case with **Mempool** or **Blockstream** and an authorized public Bitcoin address or transaction ID. Allow initial intake to finish. It collects the recent first page or a single transaction. In **Intake** or **Fund tracing**, choose **Collect history**.

- **Retrieve older pages** follows the provider's last-confirmed transaction cursor for a selected address until the provider returns fewer than 25 confirmed records. This does not reconstruct pending transactions omitted by the provider.
- **Collect subsequent spends** checks output statuses. It follows spending transactions that cite the recorded output index, address and satoshi value. It starts with transactions spending from an address or with the specified transaction ID. An address receiving funds alongside someone else does not inherit the other recipient's activity.
- **Downstream hops** controls the number of additional spend levels. **Minimum output** filters the branches to follow. The number of hops in subsequent frozen traces can be set independently.
- **Requests per batch** controls how many successful response steps to process before a pause. Resume the job to keep the cursor. The local 30-request-per-minute quota requeues the job until the next minute. Check details for pending work, history completion, source counts and alternate provider use.
- **Alternate provider** is optional. Selecting it discloses queried public identifiers to that additional provider if the primary request fails. The original failure, replacement source, path, retrieval time and raw response digest are recorded. Conflicting normalized data stops the collection. Preserve the original case and investigate a new snapshot separately.
- A completed job covers the configured scope. Check the evidence register and run warnings before concluding that history is complete. A paused or failed collection can leave valid, separately captured partial evidence. The case ceiling is 2,000 transactions. Narrow the scope if this boundary is reached.

When a transaction uses a script without a decoded address, use the transaction ID as the seed. A direct link between two transactions indicates a matching script, amount and outpoint. Inspect that link to see the output reference.

After collection, **Trace funds** runs against frozen records. Cloning an expansion reruns analysis on its stored inputs without making fresh provider calls.

## Repeat the public Bitcoin test

This historical 2009 payment illustrates a transaction whose outputs lack decoded addresses. It is a public technical example with no suggested ransomware connection. Blockstream will receive the queried transaction IDs. Keep private case information out of the demo.

1. Select **New case**, give it a unique case number, then choose **Continue → Blockstream**. Paste this transaction ID into **Bitcoin addresses or transaction IDs**.

   ```text
   f4184fc596403b9d638783cf57adfe4c75c605f6356fbc91338530e9831e9e16
   ```

2. Choose **Create case**. After intake completes, select **Collect history**, keep subsequent spends selected, set **Downstream hops** to **1** and choose **Start collection**.
3. After completion, choose **Trace funds → Start trace**. When it finishes, open **View paths**. Two outputs should show **Continues** and the next transactions should appear at hop 2.
4. Close the dialog and choose **Inspect graph → Table**. Expect two links. Select either row to inspect the matching script and previous output. The evidence establishes a spend relationship. It cannot identify the person controlling an output.

If the provider is unavailable or throttles requests, check the job status before retrying. The fictional demonstration above runs without a public provider.

## Compare public or authorized intelligence

**Screen addresses** also appears under **OSINT**. Choose the Treasury OFAC SDN source or a CSV from an authorized source. Public screening retrieves the same two published Treasury files for every case. Matching runs locally. No case identifiers are transmitted to the list publisher. The server caches normalized references for one hour and records a digest of the source bytes. The evidence receipt holds the matching extracts and coverage counts. Preserve the original source separately when required by policy.

The public check covers explicit XBT entries in both SDN remarks and supplemental comments. It joins the files by listing ID and rejects mismatched publication paths. It skips invalid addresses and excludes unrelated aliases and currencies. The application suppresses names for individual listings. Listing status does not prove ransomware activity, ownership or guilt. No match does not exclude risk.

CSV input uses **address**, **entity**, **reference** and **url** headers. Each link must use HTTPS. Up to 5,000 rows and 2 MiB are accepted, with at most 500 matching records per screen. Use [the fictional sample](../examples/address-list.csv) in the Blackridge case. Matches remain observations requiring review. They do not create verified organization labels automatically.

## Evaluate an independent ledger

Load [the four-transaction example](../examples/benchmark.json) in **Evaluation**. Test thresholds of 40 and 70, then select both snapshots. The sample uses fictional labels for demonstrating the controls. A change in metrics here does not establish real-world accuracy.

Provide a JSON object with version, seed, ledger, clusters, change and transactions. The ledger is an array of 1–500 unique Esplora transactions. The seed must occur in it. Clusters are expected address pairs, change contains expected change addresses, and transactions contains the IDs expected to be reachable. Omit the ledger to use the built-in fictional dataset. Supply provider_attempts and provider_failures only when measured during collection. Missing counts appear as unmeasured. The API accepts requests up to 3 MiB.

The experiment stores the supplied reference, ledger hash, rule settings, model identifier, application version, errors and timing samples. Classification uses the common-input and candidate-change detectors at their nominal confidence thresholds. Coverage measures transaction reachability. It does not model every investigator stop condition. Compare runs on the same data before drawing conclusions. Select a result to download JSON, CSV or its original input.
