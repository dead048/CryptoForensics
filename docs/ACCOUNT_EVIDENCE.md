# Reviewing a Bitcoin payment against an account record

A blockchain payment shows where an output went. A custodian may be able to say which account it credited. Even an authentic account record cannot establish who initiated the payment, held the keys, operated the account at that moment or committed an offence. Check account takeover, shared accounts, pooled custody and intermediary transfers separately.

## Try the fictional workflow

1. Open **Cases → Blackridge Logistics → Attribution → Add training record** as Administrator. Choose the **8.25 BTC** output and confirm. The example supplies fictional account details.
2. In **Fund tracing**, trace the case seed for two hops and open **View paths**. Look for the account record beside the exact payment. The other output of that transaction must remain separate.
3. Sign out. At **/login**, choose **Reviewer**, return to the case and select **Attribution → Inspect record**. Check the institution, payment, validity period and evidence digest. Choose the purpose and click **View account details**. Hide the fields when finished. They also disappear after one minute or when switching tabs.
4. Select **Supported** only after verifying the source and payment. **Disputed** requests further investigation. **Excluded** permanently sets that record aside and retains its history. The submitting user cannot make this decision.
5. Create a report with **OSINT** selected. To include a trace, save the trace as a finding and include it under **Findings**. The report shows the status at draft time and exact payment references. A changed account record requires a fresh draft before approval.

The demonstration has no real customer database. Its synthetic records have no external signature. The shared service rejects real receipts, including in public-provider cases.

## Connect an authorized issuer

This is an offline file exchange. It requires an institution or authorized records custodian that agrees to issue the format below. There is no commercial exchange API account, live KYC feed or automatic legal request. Never send account data, private keys or identity documents to the shared preview.

1. Use a separate staging or production environment configured following [deployment guidance](../SECURITY.md). Require individual accounts, HTTPS, managed backups, a private bucket and MFA. Use a non-Demo case.
2. Independently validate the institution, the legal scope of the disclosure, its public signing key and the authorized reviewers. In a trusted process, create the issuer file outside the project and Docker build context. Set **ACCOUNT_ISSUERS_FILE** to its absolute path. The first key is the organization ID as a string. The issuer ID is a lowercase identifier, up to 50 letters, digits, underscores or hyphens. The file contains public keys only. Replace this illustrative entry with an independently obtained Ed25519 public key.
3. Supply **ACCOUNT_VAULT_KEY** through secret management. Use a separate random 32-byte key encoded with standard Base64 and no newline. Back up this key separately. This version uses one active vault key per deployment. Do not change it without a tested recovery and re-encryption plan. Removing a trusted issuer disables access and support for that issuer. Keep earlier approved reports as historical snapshots.
4. On an active case, a Lead or Administrator selects **Prepare reference** under **Attribution** or on a specific transaction. Send the resulting payment JSON only via your authorized channel. It includes a case-specific opaque scope, transaction, receiving address, amount, block and time. It excludes investigator names, other case payments and account data.
5. Have the custodian independently verify that its own records credit that exact output and return the signed receipt. The institution signs outside CryptoForensics with its own protected signing key. A Lead or Administrator selects **Import signed record**. A separate Reviewer, Lead or Administrator checks it.

Example issuer configuration with a deliberately incomplete key

```json
{
  "42": {
    "institution-a": {
      "institution": "Example Custodian",
      "public_key": "-----BEGIN PUBLIC KEY-----\nREPLACE_WITH_PUBLIC_KEY\n-----END PUBLIC KEY-----\n"
    }
  }
}
```

## Receipt format for issuer integration

The complete envelope must fit within 16 KiB. Use a JSON object with three string fields. Do not repeat keys.

| Envelope field | Definition |
| --- | --- |
| issuer | Institution identifier from the trusted directory. Must equal the signed issuer. |
| payload | Standard Base64 encoding of the original UTF-8 JSON bytes containing the seven fields below. |
| signature | Standard Base64 encoding of the detached Ed25519 signature over the literal UTF-8 string `CryptoForensics account receipt v1`, one LF byte, then the original decoded payload bytes. Do not regenerate the JSON before verification. |

| Signed field | Definition |
| --- | --- |
| issuer | Same issuer as on the envelope |
| payment | The complete downloaded payment object, with original JSON types. Fields are format, scope, network, txid, vout, address, sats, block_hash and block_time. Amount, UTC block time in seconds and zero-based output index are integers. |
| issued_at | Integer UTC Unix seconds at or after block time and no later than the verification time |
| expires_at | Integer UTC Unix seconds after verification time and within 90 days of issue |
| account_ref | Institution’s opaque account reference |
| record_ref | Reference to the authorized custodian record |
| holder | Account holder as recorded by the custodian |

The final three fields are required strings of up to 140 characters without control or formatting characters. Use only the minimum authorized information. The application verifies the signature with the configured key. It cannot independently verify the issuer’s onboarding checks. See the [executable example](../spec/account_evidence_spec.rb) for a round trip with disposable test keys and fictional fields.

## Review safeguards

- The response must match an existing confirmed, positive-value payment with a decoded address. Sender-side inputs, nearby payments and other outputs do not inherit the link. No account record changes a risk score. The receipt and transaction evidence are checked again on viewing and support.
- Competing active records suspend support. Investigate them separately. Exclude an incorrect record with a reason and review the remaining evidence. Expired records and unavailable issuers cannot be opened or supported.
- Opening private details requires an authorized role, an active case, a recorded purpose and a fresh one-time code. The limit is five view attempts per account per minute. Support requires a recorded inspection within the previous ten minutes. Analysts and auditors can see case-scoped summaries only.
- The original signed envelope is encrypted with AES-256-GCM before evidence storage. The case, trace and report interfaces expose the institution, transaction and review metadata. Holder, customer reference and issuer record reference are omitted from those summaries. Manually entered notes and imported files are separate and can be exported. Never copy restricted fields into them.
- The current record status appears alongside frozen trace results. Report snapshots retain their own historical status. Independently validate the source ledger, dates, legal authority and any proposed attribution before using the material in proceedings.
