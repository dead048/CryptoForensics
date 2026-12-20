import React, { useEffect, useState } from "react";
import { Landmark, FileDown, LockKeyhole, Plus, Upload } from "lucide-react";
import {
  Badge,
  Button,
  Field,
  Form,
  Identifier,
  Link,
  Details,
  Table,
  api,
  btc,
  dt,
  dump,
  short,
  useApp,
} from "./ui";

const route = (c) => "cases/" + c.id + "/accounts";

function PickPayment({ c, transaction }: any) {
  const { mutate } = useApp();
  const simulated = c.accounts.mode === "Training";
  const [filter, filterBy] = useState("");
  const [choice, choose] = useState("");
  const payments = c.txs
    .filter(
      (tx) =>
        (!transaction || tx.txid === transaction) && tx.state === "Confirmed",
    )
    .flatMap((tx) =>
      tx.outputs
        .filter((o) => o.address && o.value > 0)
        .map((out) => ({
          txid: tx.txid,
          vout: out.index,
          address: out.address,
          sats: out.value,
          time: tx.time,
          key: tx.txid + ":" + out.index,
          label: c.labels.find((item) => item.address === out.address)?.label,
        })),
    )
    .filter((x) =>
      [x.key, x.address, x.label || ""].some((part) =>
        part.toLowerCase().includes(filter.trim().toLowerCase()),
      ),
    );
  const payment = payments.find((p) => p.key === choice) || payments[0];
  return (
    <Form
      submit={simulated ? "Add fictional record" : "Download payment reference"}
      btnDisabled={!payment}
      onSubmit={async () => {
        const data = { txid: payment.txid, vout: payment.vout };
        if (simulated)
          await mutate(
            route(c),
            { ...data, simulate: true },
            "Fictional record added for independent review",
          );
        else {
          const result = await mutate(
            route(c) + "/request",
            data,
            "Payment reference prepared",
          );
          dump(
            result,
            "payment-" + payment.txid.slice(0, 10) + "-" + payment.vout,
          );
        }
      }}
    >
      <p>
        {simulated
          ? "Practice matching a fictional custodian record to one confirmed payment. The example does not query any real customer database."
          : "Choose the exact payment the institution should check. The download contains this payment and a case token. Send it only through an authorized channel."}
      </p>
      <Field
        label="Find a payment"
        type="search"
        placeholder="Transaction ID, address or label"
        value={filter}
        optional
        onChange={(e) => filterBy(e.target.value)}
      />
      {payment ? (
        <>
          <Field
            label="Confirmed output"
            value={payment.key}
            onChange={(e) => choose(e.target.value)}
            options={payments.slice(0, 250).map((p) => ({
              id: p.key,
              name:
                short(p.txid, 8) +
                " · Output " +
                p.vout +
                " · " +
                btc(p.sats) +
                " BTC · " +
                (p.label || short(p.address)),
            }))}
            hint={
              payments.length > 250
                ? "Showing 250 results. Narrow the search to see a specific payment."
                : undefined
            }
          />
          <Details
            data={{
              transaction: payment.txid,
              output_index: payment.vout,
              receiving_address: payment.address,
              amount: payment.sats.toLocaleString("en-US") + " sat",
              confirmed_utc: dt(payment.time),
            }}
          />
        </>
      ) : (
        <div className="notice">
          No matching confirmed payments with a decoded address.
        </div>
      )}
    </Form>
  );
}

function ImportRecord({ c }: any) {
  const { mutate } = useApp();
  const [file, pick] = useState<File>();
  return (
    <Form
      submit="Verify and import"
      onSubmit={async () => {
        if (!file || file.size > 16384)
          throw Error("Choose a signed JSON receipt up to 16 KiB.");
        await mutate(
          route(c),
          { content: await file.text() },
          "Account evidence collected for review",
        );
      }}
    >
      <div className="notice">
        Use a signed account credit receipt from an approved institution. The
        server checks its signature, case, payment and validity period before
        encrypting the record.
      </div>
      <Field
        label="Signed receipt"
        type="file"
        accept=".json"
        onChange={(e) => pick(e.target.files?.[0])}
      />
      <small>
        Do not upload ID documents, private keys, or an ordinary customer
        spreadsheet.
      </small>
    </Form>
  );
}

function AccountDetails({ c, row }: any) {
  const { me, lead, mutate, h } = useApp();
  const [privateData, show] = useState<any>();
  const [inspected, mark] = useState(false);
  const path = route(c) + "/" + row.id;
  const allowed = c.status === "Active" && (lead || me.role === "Reviewer");
  const canInspect =
    allowed &&
    !["Source unavailable", "Expired", "Excluded"].includes(row.status);
  const maySupport =
    inspected &&
    ["Awaiting review", "Review again", "Disputed"].includes(row.status);
  const [decision, change] = useState("Disputed");
  const options = Object.keys(c.accounts.bases).filter(
    (key) => key !== "Supported" || maySupport,
  );
  useEffect(() => {
    if (!privateData) return;
    const hide = () => show(undefined);
    const timer = window.setTimeout(hide, 60000);
    document.addEventListener("visibilitychange", hide);
    return () => {
      window.clearTimeout(timer);
      document.removeEventListener("visibilitychange", hide);
    };
  }, [privateData]);
  return (
    <div className="stack">
      <div className="spread">
        <h3>{row.institution}</h3>
        <Badge>{row.status}</Badge>
      </div>
      <div className="notice">
        {row.training ? "Fictional example. " : ""}A credit identifies the
        account in the institution’s records. It cannot establish who sent the
        payment, controlled the keys or committed an offence.
      </div>
      <Details
        data={{
          payment: (
            <Link to={"/app/cases/" + c.id + "/transactions/" + row.txid}>
              {row.txid + " · Output " + row.vout}
            </Link>
          ),
          address: <Identifier full v={row.address} />,
          amount: row.sats.toLocaleString("en-US") + " sat",
          source: row.training
            ? "Simulation only"
            : "Signed institution record",
          issued_utc: dt(row.issued_at),
          expires_utc: dt(row.expires_at),
          evidence: "#" + row.evidence_item_id,
          stored_sha256: row.evidence_hash,
          ...(!row.training ? { issuer_key_sha256: row.fingerprint } : {}),
          collected_by:
            h.users.find((u) => u.id === row.user_id)?.name ||
            "#" + row.user_id,
        }}
      />
      {row.status === "Competing records" && (
        <div className="error">
          Two or more records describe the same payment. Check each source and
          exclude incorrect records before supporting any account link.
        </div>
      )}
      {privateData ? (
        <div className="restricted">
          <div className="spread">
            <h3>Restricted account details</h3>
            <Button small onClick={() => show(undefined)}>
              Hide details
            </Button>
          </div>
          <Details
            data={{
              account_holder: privateData.holder,
              account_reference: privateData.account_ref,
              institution_record: privateData.record_ref,
            }}
          />
          <small>
            Hidden after one minute or when switching tabs. Keep these fields
            out of notes and exports.
          </small>
        </div>
      ) : canInspect ? (
        <Form
          cancel={false}
          submit="View account details"
          onSubmit={async (data) => {
            const result = await api(path + "/disclose", data);
            if (document.hidden) return;
            show(result);
            mark(true);
          }}
        >
          <h3>Restricted account details</h3>
          <Field
            label="Review purpose"
            name="purpose"
            options={c.accounts.purposes}
            hint="This access is recorded in the case audit log."
          />
          {!row.training && (
            <Field
              name="otp"
              label="Fresh authenticator code"
              autoComplete="off"
              inputMode="numeric"
              pattern="[0-9]{6}"
              maxLength={6}
            />
          )}
        </Form>
      ) : null}
      {row.history.length > 0 && (
        <>
          <h3>Review history</h3>
          {row.history.map((d) => (
            <div key={d.id}>
              <Badge>{d.decision}</Badge> {d.basis} ·{" "}
              {h.users.find((u) => u.id === d.user_id)?.name || "#" + d.user_id}{" "}
              · {dt(d.created_at)}
            </div>
          ))}
        </>
      )}
      {allowed && row.user_id !== me.id && row.status !== "Excluded" ? (
        <Form
          submit="Record link decision"
          onSubmit={(data) =>
            mutate(path + "/review", data, "Independent review recorded")
          }
        >
          <h3>Independent review</h3>
          {!inspected && canInspect && (
            <small>
              View the restricted record before supporting this link.
            </small>
          )}
          <div className="formgrid">
            <Field
              name="decision"
              label="Account link"
              options={options}
              value={decision}
              onChange={(e) => change(e.target.value)}
            />
            <Field
              key={decision}
              name="basis"
              label="Decision basis"
              options={c.accounts.bases[decision]}
            />
          </div>
          {decision === "Excluded" && (
            <div className="error">
              Exclusion is final. The original record stays in the evidence
              history.
            </div>
          )}
        </Form>
      ) : row.user_id === me.id && allowed ? (
        <p>A different reviewer must assess your submission.</p>
      ) : null}
    </div>
  );
}

export function AccountPanel({ c, transaction }: any) {
  const { lead, open, h } = useApp();
  const mode = c.accounts?.mode || "Unavailable";
  const training = mode === "Training";
  const rows = (c.accounts?.records || []).filter(
    (r) => !transaction || r.txid === transaction,
  );
  const add = lead && c.status === "Active" && mode !== "Unavailable";
  if (transaction && !rows.length && !add) return null;
  return (
    <section className="panel accountPanel">
      <div className="accountIntro">
        <span className="accountIcon">
          <Landmark size={20} />
        </span>
        <div>
          <h2>Custodian records</h2>
          <p>
            {training
              ? "Match a fictional account credit to a specific Bitcoin output."
              : mode === "Signed"
                ? "Check a signed account credit against a confirmed payment."
                : h.demo
                  ? "Account matching is available only in fictional Demo cases here."
                  : "A private deployment with an approved issuer and encryption key is required."}
          </p>
        </div>
        {add && (
          <div className="tools">
            <Button
              icon={training ? Plus : FileDown}
              onClick={() =>
                open(
                  training
                    ? "Fictional account credit"
                    : "Prepare payment reference",
                  <PickPayment {...{ c, transaction }} />,
                  true,
                )
              }
            >
              {training ? "Add training record" : "Prepare reference"}
            </Button>
            {!training && (
              <Button
                primary
                icon={Upload}
                onClick={() =>
                  open("Import custodian record", <ImportRecord c={c} />)
                }
              >
                Import signed record
              </Button>
            )}
          </div>
        )}
      </div>
      {rows.length > 0 && (
        <Table
          rows={rows}
          onRow={(row) =>
            open("Account evidence", <AccountDetails c={c} row={row} />, true)
          }
          cols={[
            ["institution", "Institution"],
            [
              null,
              "Transaction output",
              (r) => (
                <span className="mono">{short(r.txid, 8) + ":" + r.vout}</span>
              ),
            ],
            [null, "Credit (BTC)", (r) => btc(r.sats)],
            ["status", "Account link", (r) => <Badge>{r.status}</Badge>],
            [
              null,
              "",
              () => (
                <Button small icon={LockKeyhole}>
                  Inspect record
                </Button>
              ),
            ],
          ]}
        />
      )}
    </section>
  );
}
