import { AccountPanel } from "./accounts";
import { ScreenButton } from "./screen";
import { Expand } from "./expand";
import React, { useState } from "react";
import {
  Plus,
  Play,
  FilePlus,
  FolderOpen,
  ArrowRight,
  Download,
  ShieldCheck,
  Route,
  Network,
  Pause,
  Check,
  X,
  Activity,
  Copy,
  Upload,
  Link2,
  ScanSearch,
  Clock,
  ChevronRight,
  Flag,
  Lock,
  RefreshCw,
  FileDown,
  GitMerge,
  Eye,
  Filter,
  Book,
  Undo2,
} from "lucide-react";
import {
  api,
  go,
  Data,
  Panel,
  Button,
  Head,
  Form,
  Field,
  Toggle,
  FilterTable,
  Table,
  Link,
  Identifier,
  Details,
  Select,
  Badge,
  Icon,
  ErrorBox,
  Empty,
  useApp,
  short,
  dt,
  btc,
  dump,
  today,
  title,
} from "./ui";
import { Flow, GraphPage } from "./Graph";
import { AlertList } from "./dashboard";
import { Intake, Notes, Osint, Evidence, Reports, Settings } from "./records";
export { Reports } from "./records";
const who = (h, id) => h.users.find((u) => u.id === id)?.name;
export const base = (c) => "/app/cases/" + c.id;
export const cp = (c) => "cases/" + c.id + "/";
const txLink = (c, id) => (
  <Link className="mono" to={base(c) + "/transactions/" + id}>
    {short(id, 10)}
  </Link>
);
const addrLink = (c, id) =>
  id ? (
    <Link className="mono" to={base(c) + "/addresses/" + id}>
      {short(id, 9)}
    </Link>
  ) : (
    "Unknown script"
  );
export function canEdit(c, me) {
  return (
    c.status == "Active" &&
    ["Administrator", "Lead", "Analyst"].includes(me.role)
  );
}
function MiniStats({ data }: any) {
  return (
    <div className="minis">
      {Object.entries(data).map(([k, v]: any) => (
        <div key={k}>
          <small>{title(k)}</small>
          <strong>{v}</strong>
        </div>
      ))}
    </div>
  );
}
export function CasePage({ c, tab, detail }: any) {
  const { me, open, h } = useApp(),
    edit = canEdit(c, me);
  const run = (trace = false, subject = "") =>
    open(
      trace ? "Trace funds" : "Run analysis",
      <JobForm {...{ c, trace, subject }} />,
      true,
    );
  const props = { c, edit, run, detail };
  const Page = {
    attribution: Attribution,
    intake: Intake,
    notes: Notes,
    addresses: Ledger,
    transactions: Ledger,
    findings: Findings,
    graph: GraphPage,
    traces: Runs,
    timeline: Timeline,
    clusters: Clusters,
    osint: Osint,
    evidence: Evidence,
    settings: Settings,
    reports: Reports,
  }[tab];
  if (Page) return <Page {...props} addresses={tab == "addresses"} />;
  if (tab != "overview") return <Empty text="Page not found" />;
  const active = c.runs.find(
    (j) => j.status == "Completed" && j.kind != "Trace",
  );
  const findings = c.findings
    .filter((f) => f.status == "Requires review")
    .sort((a, b) => b.info.score - a.info.score);
  return (
    <>
      <Head title={c.title} sub={c.description || "No case description"}>
        {edit && (
          <>
            <Button
              icon={Route}
              onClick={() => run(true)}
              disabled={!c.txs.length}
            >
              Trace funds
            </Button>
            <Button
              primary
              icon={Play}
              disabled={!c.txs.length}
              onClick={() => run()}
            >
              Run analysis
            </Button>
          </>
        )}
      </Head>
      <MiniStats
        data={{
          transactions: c.transactions,
          addresses: c.addresses,
          "data quality": active ? active.quality + "%" : "—",
          "requires review": findings.length,
        }}
      />
      {c.runs[0]?.status == "Failed" && (
        <div className="error">
          {c.runs[0].error} <Link to={base(c) + "/traces"}>Review job</Link>
        </div>
      )}
      <div className="dashboardGrid">
        <Panel
          className="flowpanel"
          title="Transaction flow"
          tools={
            <Link to={base(c) + "/graph"}>
              Open graph <ArrowRight size={14} />
            </Link>
          }
        >
          <Flow small c={c} />
        </Panel>
        <Panel title="Case details">
          <div className="pad stack">
            <Details
              data={{
                owner: c.owner,
                jurisdiction: c.jurisdiction,
                incident: dt(c.incident, false),
                priority: <Badge>{c.priority}</Badge>,
                classification: c.classification,
                provider: c.provider,
                collected: dt(active?.completed_at),
              }}
            />
            <h3>Seed identifiers</h3>
            {c.seeds.map((s) => (
              <Identifier key={s} v={s} />
            ))}
            <Link to={base(c) + "/intake"}>
              Open intake <ArrowRight size={14} />
            </Link>
          </div>
        </Panel>
      </div>
      <div className="dashboardGrid">
        <Panel title="Recent activity">
          <Table
            rows={c.events.slice(0, 6)}
            cols={[
              [null, "Action", (x) => x.action],
              ["actor", "Actor"],
              [null, "Time (UTC)", (x) => dt(x.created_at)],
            ]}
          />
        </Panel>
        <Panel
          title="Risk distribution"
          tools={
            <Link to={base(c) + "/findings"}>
              Findings <ArrowRight size={14} />
            </Link>
          }
        >
          <div className="pad stack">
            {["Critical", "High", "Medium", "Low"].map((x) => (
              <div className="riskbar" key={x}>
                <Badge>{x}</Badge>
                <progress value={c.risks[x] || 0} max={findings.length || 1} />
                <b>{c.risks[x] || 0}</b>
              </div>
            ))}
            <small>{active?.warnings.join(" · ")}</small>
          </div>
        </Panel>
      </div>
    </>
  );
}
function JobForm({ c, trace, subject }: any) {
  const { mutate, h } = useApp(),
    seed = subject || c.seeds[0];
  return (
    <Form
      submit={trace ? "Start trace" : "Start analysis"}
      onSubmit={async (d, fd) => {
        await mutate(
          cp(c) + (trace ? "traces" : "analysis"),
          {
            ...d,
            stop: fd.getAll("stop"),
            rules: fd.getAll("rules"),
            change: !!d.change,
            exclude_mixing: !!d.exclude_mixing,
          },
          "Run queued",
        );
        if (!location.pathname.endsWith("/traces")) go(base(c) + "/traces");
      }}
    >
      <div className="notice">
        Bitcoin · {c.provider} · {c.transactions} collected transactions. This
        run uses a frozen snapshot. Add further history through Intake.
      </div>
      <Field
        label="Seed address or transaction ID"
        name="seed"
        defaultValue={seed}
        list="seeds"
      />
      <datalist id="seeds">
        {[
          ...new Set([
            ...c.seeds,
            ...c.wallets.map((w) => w.address),
            ...c.txs.map((t) => t.txid),
          ]),
        ].map((s: any) => (
          <option key={s}>{s}</option>
        ))}
      </datalist>
      <div className="formgrid">
        <Field
          type="number"
          defaultValue={6}
          min={1}
          max={25}
          name="hops"
          label="Maximum hops"
        />
        <Field
          type="number"
          defaultValue={10000}
          min={0}
          name="minimum"
          label="Minimum value (sats)"
        />
        {trace && (
          <>
            <Field
              type="number"
              name="retain"
              min="0"
              max="100"
              defaultValue={0}
              label="Minimum output share (%)"
            />
            <Field
              type="number"
              name="limit"
              defaultValue={100}
              min="1"
              max="1000"
              label="Transactions per hop"
            />
          </>
        )}
        <Field type="date" label="From" name="from" optional />
        <Field type="date" label="Through" name="to" optional />
      </div>
      <Toggle label="Include candidate change" name="change" defaultChecked />
      {trace ? (
        <>
          <Field label="Stop at this address" optional name="boundary" />
          <div className="tools">
            Stop at verified labels{" "}
            {["Mixer", "Exchange", "Service"].map((x) => (
              <Toggle key={x} label={x} name="stop" value={x} />
            ))}
          </div>
        </>
      ) : (
        <>
          <Toggle
            name="exclude_mixing"
            defaultChecked
            label="Exclude possible CoinJoin from common-input clustering"
          />
          <details>
            <summary>Enabled rules</summary>
            <div className="formgrid">
              {Object.entries(h.rules).map(([k, r]: any) => (
                <Toggle
                  key={k}
                  value={k}
                  name="rules"
                  label={r[0]}
                  defaultChecked
                />
              ))}
            </div>
          </details>
        </>
      )}
    </Form>
  );
}
function RunDetails({ r, c, edit }: any) {
  const { open, mutate, act } = useApp(),
    url = cp(c) + "runs/" + r.id;
  const op = (action) => act(url, { action }, "Job updated");
  const trace = r.kind == "Trace";
  const credits = c.accounts?.records || [];
  function paymentEvidence(path) {
    const exact = credits.filter(
      (record) =>
        record.txid === path.txid &&
        record.vout === path.output_index &&
        record.address === path.address &&
        record.sats === path.value,
    );
    return exact.length ? (
      <Link to={base(c) + "/transactions/" + path.txid}>
        {exact
          .map((record) => "#" + record.id + " · " + record.status)
          .join(" / ")}
      </Link>
    ) : (
      "—"
    );
  }
  return (
    <div className="stack">
      <div className="spread">
        <h3>
          Run #{r.id} · {r.kind}
        </h3>
        <Badge>{r.status}</Badge>
      </div>
      {r.error && <ErrorBox error={r.error} />}
      <Details
        data={{
          snapshot: <Identifier v={r.sha256} full />,
          provider: r.config.provider + " · " + r.config.provider_version,
          quality: r.quality + "%",
          model: r.config.model,
          application: r.config.app,
          window:
            (r.config.from || "Earliest") + " – " + (r.config.to || "Latest"),
          started: dt(r.started_at),
          completed: dt(r.completed_at),
          rules: r.config.rules,
          parameters: { ...r.config, rules: undefined },
          ...(r.collection ? { collection: r.collection } : {}),
        }}
      />
      <small>{r.warnings.join(" · ")}</small>
      <div className="tools">
        {edit && r.status == "Completed" && (
          <Button icon={Copy} onClick={() => op("clone")}>
            Clone run
          </Button>
        )}
        {r.status == "Completed" && (
          <Button
            icon={Download}
            onClick={async () =>
              dump(await api(url + "/snapshot"), "run-" + r.id)
            }
          >
            Snapshot
          </Button>
        )}
        {trace && edit && r.status == "Completed" && (
          <Button
            primary
            icon={Plus}
            onClick={() =>
              open(
                "Save as finding",
                <Form
                  onSubmit={(d) =>
                    mutate(url, { ...d, action: "save" }, "Finding saved")
                  }
                >
                  <Field name="title" label="Title" />
                  <Field
                    name="reason"
                    label="Observation and limitations"
                    area
                  />
                </Form>,
              )
            }
          >
            Save as finding
          </Button>
        )}
      </div>
      {trace && credits.length > 0 && (
        <div className="notice">
          Current account evidence is matched by transaction, output index,
          address and amount. The original trace stays frozen. A credit cannot
          identify the sender.
        </div>
      )}
      {trace ? (
        <Data
          path={url + "/paths?per_page=500"}
          ms={r.status == "Running" ? 1000 : false}
        >
          {(rows) => (
            <FilterTable
              title="Trace paths"
              rows={rows}
              filter="reason"
              cols={[
                ["hop", "Hop"],
                [null, "Parent", (x) => short(x.parent)],
                [null, "Transaction", (x) => txLink(c, x.txid)],
                ["output_index", "Index"],
                ...(credits.length
                  ? [[null, "Current account evidence", paymentEvidence]]
                  : []),
                [
                  null,
                  "Output",
                  (x) => (x.address ? addrLink(c, x.address) : "Script"),
                ],
                [
                  null,
                  "Recorded spender",
                  (x) => (x.spending_txid ? txLink(c, x.spending_txid) : "—"),
                ],
                [null, "BTC", (x) => btc(x.value)],
                ["retained", "Share %"],
                ["reason", "Stop reason"],
                [null, "Time", (x) => dt(x.time)],
              ]}
            />
          )}
        </Data>
      ) : (
        <Data path={url}>
          {(data) => (
            <Table
              rows={data.results}
              cols={[
                ["title", "Finding"],
                ["status", "Decision"],
                [null, "Score", (f) => f.info.score],
                [null, "Source", (f) => txLink(c, f.subject)],
              ]}
            />
          )}
        </Data>
      )}
    </div>
  );
}
function Runs({ c, run, edit }: any) {
  const { open, act } = useApp();
  return (
    <>
      <Head
        title="Fund tracing"
        sub="Breadth-first traversal of collected Bitcoin outputs. Each completed hop is checkpointed."
      >
        {edit && (
          <>
            <Button icon={Play} disabled={!c.txs.length} onClick={() => run()}>
              Run analysis
            </Button>
            <Button
              primary
              icon={Route}
              disabled={!c.txs.length}
              onClick={() => run(true)}
            >
              Trace funds
            </Button>
          </>
        )}
        <Expand c={c} edit={edit} />
        <Link to={base(c) + "/overview"} className="btn">
          Case overview
        </Link>
      </Head>
      <FilterTable
        title="Analysis and trace jobs"
        filter="status"
        rows={c.runs}
        onRow={(r) =>
          open("Run details", <RunDetails {...{ c, r, edit }} />, true)
        }
        cols={[
          [
            null,
            "Run",
            (r) => (
              <b>
                #{r.id} · {r.kind}
              </b>
            ),
          ],
          [null, "Created", (r) => dt(r.created_at)],
          [
            null,
            "Progress",
            (r) => (
              <div className="stack tight">
                <Badge>{r.status}</Badge>
                {r.kind == "Trace" && (
                  <small>
                    Hop {r.hop} / {r.config.hops}
                  </small>
                )}
                {r.collection && (
                  <small>
                    {r.collection.pages} pages · {r.collection.added || 0} added
                    · {r.collection.pending} pending
                  </small>
                )}
                {r.error && <small className="warn">{r.error}</small>}
              </div>
            ),
          ],
          [null, "Quality", (r) => r.quality + "%"],
          [null, "Snapshot", (r) => short(r.sha256)],
          [
            null,
            "Actions",
            (r) => (
              <div className="tools">
                {edit &&
                  (
                    {
                      Queued: ["pause", "cancel"],
                      Running: r.kind == "Ingestion" ? [] : ["pause", "cancel"],
                      Paused: ["resume", "cancel"],
                      Failed: ["resume", "cancel"],
                    }[r.status] || []
                  ).map((a) => (
                    <Button
                      small
                      key={a}
                      onClick={(e) => {
                        e.stopPropagation();
                        act(
                          cp(c) + "runs/" + r.id,
                          { action: a },
                          "Job updated",
                        );
                      }}
                    >
                      {a == "resume" && r.status == "Failed"
                        ? "Retry"
                        : title(a)}
                    </Button>
                  ))}
                <Button small>
                  {r.kind == "Trace" ? "View paths" : "Details"}
                </Button>
              </div>
            ),
          ],
        ]}
      />
      {c.runs[0]?.status == "Completed" && (
        <div className="notice spread">
          Run complete · {c.runs[0].warnings.join(" · ")}{" "}
          <Link to={base(c) + "/graph"}>
            Inspect graph <ArrowRight size={15} />
          </Link>
        </div>
      )}
    </>
  );
}
function Ledger({ c, edit, run, detail, addresses }: any) {
  const [checked, set] = useState<string[]>([]);
  const { open, mutate, act, auditor } = useApp();
  const rows = addresses ? c.wallets : c.txs,
    k = addresses ? "address" : "txid",
    name = addresses ? "Addresses" : "Transactions",
    url = base(c) + (addresses ? "/addresses/" : "/transactions/");
  const subjects = (address) =>
    c.txs.filter((t) =>
      [...t.inputs, ...t.outputs].some((v) => v.address == address),
    );
  const label = (x) =>
    c.tags[x] || c.labels.find((l) => l.address == x)?.label || "—";
  const tag = (ids) =>
    open(
      "Tag records",
      <Form onSubmit={(d) => mutate(cp(c) + "tags", { ...d, ids })}>
        <Field label="Tag" name="tag" />
      </Form>,
    );
  const basic = [
    [null, "Transaction", (t) => txLink(c, t.txid)],
    [
      null,
      "Value (BTC)",
      (t) => btc(t.outputs.reduce((s, o) => s + o.value, 0)),
    ],
    ["height", "Block"],
    [null, "Confirmed (UTC)", (t) => dt(t.time)],
    [null, "State", (t) => <Badge>{t.state}</Badge>],
  ];
  if (detail) {
    const item = rows.find((r) => r[k] == detail);
    if (!item) return <Empty text="Record outside collected history" />;
    const related = addresses ? subjects(detail) : [item];
    const ids = related.map((t) => t.txid);
    const file = c.evidence.find((f) => f.id == item.evidence_item_id);
    let net = 0;
    const io = [
      [null, "Address", (x) => addrLink(c, x.address)],
      [null, "Value (BTC)", (x) => btc(x.value)],
      ["script", "Script"],
      [
        null,
        addresses ? "" : "Outpoint",
        (x) => (x.prev ? short(x.prev) + ":" + x.vout : "Output " + x.index),
      ],
    ];
    return (
      <>
        <Head
          title={addresses ? "Address details" : "Transaction details"}
          sub={<Identifier v={detail} full />}
        >
          {edit && (
            <>
              <Button onClick={() => tag([detail])}>Tag</Button>
              <Button icon={Play} onClick={() => run(false, detail)}>
                Run analysis
              </Button>
              <Button primary icon={Route} onClick={() => run(true, detail)}>
                Trace funds
              </Button>
            </>
          )}
          <Link to={base(c) + "/graph?node=" + detail} className="btn">
            Graph
          </Link>
        </Head>
        {addresses ? (
          <>
            <MiniStats
              data={{
                "received BTC": btc(item.received),
                "sent BTC": btc(item.sent),
                "observed net BTC": btc(item.received - item.sent),
                transactions: item.count,
              }}
            />
            <Panel title="Address context">
              <div className="pad">
                <Details
                  data={{
                    script: item.script,
                    first_seen: dt(item.first_seen),
                    last_seen: dt(item.last_seen),
                    source: c.provider,
                    label: label(detail),
                    references: c.labels
                      .filter((l) => l.address == detail)
                      .map((l) => [l.label, l.source, l.verified]),
                    clusters: c.clusters
                      .filter((f) => f.info.members.includes(detail))
                      .map((f) => [f.id, f.status]),
                  }}
                />
              </div>
            </Panel>
            <Panel title="Observed balance history">
              <Table
                rows={related.map((t) => {
                  const value = (xs) =>
                    xs
                      .filter((o) => o.address == detail)
                      .reduce((a, b) => a + b.value, 0);
                  net += value(t.outputs) - value(t.inputs);
                  return { ...t, net };
                })}
                cols={[
                  ...basic,
                  [null, "Running net", (t) => btc(t.net)],
                  [
                    null,
                    "Counterparties",
                    (t) =>
                      [
                        ...new Set(
                          [...t.inputs, ...t.outputs]
                            .map((x) => x.address)
                            .filter((a) => a && a != detail),
                        ),
                      ].map((a) => <div key={a}>{addrLink(c, a)}</div>),
                  ],
                ]}
              />
            </Panel>
          </>
        ) : (
          <>
            <AccountPanel c={c} transaction={item.txid} />
            <Panel title="Normalized record">
              <div className="pad">
                <Details
                  data={{
                    block: item.height,
                    block_hash: item.block_hash,
                    confirmed: dt(item.time),
                    fee_sats: item.fee_sats,
                    size_bytes: item.bytes,
                    source: c.provider,
                    tag: label(detail),
                    artifact: file?.name,
                    raw_hash: file?.sha256,
                    normalized_hash: item.normalized_hash,
                  }}
                />
              </div>
            </Panel>
            <div className="two">
              <Panel title="Inputs">
                <Table rows={item.inputs} cols={io} />
              </Panel>
              <Panel title="Outputs">
                <Table rows={item.outputs} cols={io} />
              </Panel>
            </div>
          </>
        )}
        <Panel title="Related findings">
          <Table
            rows={c.findings.filter((f) => ids.includes(f.subject))}
            onRow={(r) => go(base(c) + "/findings/" + r.id)}
            cols={[
              ["title", "Finding"],
              ["status", "Review"],
              [null, "Score", (f) => f.info.score],
            ]}
          />
        </Panel>
      </>
    );
  }
  return (
    <>
      <Head
        title={name}
        sub={
          rows.length +
          " records · " +
          c.provider +
          " · " +
          (addresses
            ? "Net values reflect collected activity only."
            : "Amounts are total transaction outputs.")
        }
      >
        {edit && checked.length > 0 && (
          <Button onClick={() => tag(checked)}>
            Tag selected ({checked.length})
          </Button>
        )}
        {!auditor && (
          <Button
            icon={Download}
            onClick={async () => {
              if (
                await act(
                  cp(c) + "export",
                  { resource: name },
                  "Export recorded",
                )
              )
                dump(
                  checked.length
                    ? rows.filter((r) => checked.includes(r[k]))
                    : rows,
                  c.number + "-" + name,
                  "csv",
                );
            }}
          >
            Export CSV
          </Button>
        )}
      </Head>
      <FilterTable
        title={name}
        rows={rows}
        filter={addresses ? "script" : "state"}
        onRow={(r) => go(url + r[k])}
        cols={[
          ...(edit
            ? [
                [
                  null,
                  "",
                  (r) => (
                    <input
                      type="checkbox"
                      aria-label={"Select " + r[k]}
                      checked={checked.includes(r[k])}
                      onClick={(e) => e.stopPropagation()}
                      onChange={() =>
                        set(
                          checked.includes(r[k])
                            ? checked.filter((v) => v != r[k])
                            : [...checked, r[k]],
                        )
                      }
                    />
                  ),
                ],
              ]
            : []),
          ...(addresses
            ? [
                [null, "Address", (r) => addrLink(c, r.address)],
                ["script", "Type"],
                ["count", "Txs"],
                [null, "Net BTC", (r) => btc(r.received - r.sent)],
                [null, "First seen", (r) => dt(r.first_seen, false)],
                [null, "Last seen", (r) => dt(r.last_seen, false)],
                [
                  null,
                  "Cluster",
                  (r) =>
                    c.clusters.find((f) => f.info.members.includes(r.address))
                      ?.status || "—",
                ],
                [
                  null,
                  "Risk",
                  (r) =>
                    Math.max(
                      0,
                      ...c.findings
                        .filter((f) =>
                          subjects(r.address).some((t) => t.txid == f.subject),
                        )
                        .map((f) => f.info.score),
                    ),
                ],
              ]
            : basic),
          [null, "Label", (r) => label(r[k])],
        ]}
      />
    </>
  );
}
function Decision({ row, c, cluster = false }: any) {
  const { me, mutate } = useApp(),
    i = row.info;
  return (
    <div className="stack">
      <div className="spread">
        <h3>{row.title}</h3>
        <Badge>{row.status}</Badge>
      </div>
      <div className="notice">
        {i.explanation} {i.warning}
      </div>
      {cluster && i.members.map((a) => <div key={a}>{addrLink(c, a)}</div>)}
      <Details
        data={{
          rule: i.rule + " " + (i.version || ""),
          confidence: i.confidence + "%",
          transaction: i.trace ? (
            <Link to={base(c) + "/traces"}>Trace #{i.trace}</Link>
          ) : (
            txLink(c, row.subject)
          ),
          evidence: (
            <Link to={base(c) + "/evidence"}>
              Evidence {i.evidence ? "#" + i.evidence : "manifest"}
            </Link>
          ),
          ...(!cluster
            ? {
                severity: <Badge>{i.severity}</Badge>,
                score: i.score + " / 100",
                model: i.model || "Analyst",
                quality: i.quality ? i.quality + "%" : "—",
                related: i.subject || i.related,
                observations: i.sources,
              }
            : {}),
          created: dt(row.created_at),
        }}
      />
      {i.signals && (
        <>
          <h3>Risk breakdown</h3>
          {Object.entries(i.signals).map(([key, v]: any) => (
            <div className="riskbar" key={key}>
              <span>{title(key)}</span>
              <progress max={100} value={v} />
              <b>+{v}</b>
            </div>
          ))}
          <small>
            Points are capped at 100, then scaled by data quality. Risk is a
            triage indicator. Identity requires independent corroboration.
          </small>
        </>
      )}
      {i.decisions?.map((d, j) => (
        <div className="notice" key={j}>
          <b>{d.decision}</b> · {d.actor} · {dt(d.at)}
          <p>{d.reason}</p>
        </div>
      ))}
      {c.status == "Active" && me.role != "Auditor" && (
        <Form
          submit="Record decision"
          onSubmit={(d) =>
            mutate(
              cp(c) + (cluster ? "clusters/" : "findings/") + row.id,
              d,
              "Decision recorded",
            )
          }
        >
          <Field
            label="Analyst decision"
            name="status"
            options={
              cluster
                ? ["Unresolved", "Accepted", "Rejected"]
                : ["Under review", "Accepted", "Rejected", "Requires review"]
            }
          />
          <Field name="reason" label="Reason and supporting evidence" area />
        </Form>
      )}
    </div>
  );
}
export function Findings({ c, detail }: any) {
  const { h, open } = useApp(),
    all = (c?.findings || h.findings)
      .map((f) => ({
        ...f,
        score: f.info.score,
        severity: f.info.severity,
        case: h.cases.find((x) => x.id == f.case_id),
      }))
      .sort(
        (a, b) =>
          (a.status == "Requires review" ? 0 : 1) -
            (b.status == "Requires review" ? 0 : 1) || b.score - a.score,
      );
  const [status, set] = useState("All");
  const row = all.find((f) => f.id == detail);
  if (detail)
    return row ? (
      <div className="wizard">
        <Head title="Finding review">
          <Link to={base(c) + "/findings"}>All findings</Link>
        </Head>
        <Panel>
          <div className="pad">
            <Decision row={row} c={c} />
          </div>
        </Panel>
      </div>
    ) : (
      <Empty text="This finding belongs to an earlier run. View the run details." />
    );
  return (
    <>
      <Head
        title={c ? "Findings" : "Alerts"}
        sub="Review risk indicators and record evidence-based decisions."
      />
      <FilterTable
        title="Triage queue"
        filter="severity"
        tools={
          <Select
            aria-label="Review status"
            options={[
              "All",
              "Requires review",
              "Under review",
              "Accepted",
              "Rejected",
            ]}
            onChange={(e) => set(e.target.value)}
          />
        }
        rows={all.filter((r) => status == "All" || r.status == status)}
        onRow={(f) => go(base(f.case) + "/findings/" + f.id)}
        cols={[
          ["title", "Finding", (r) => <b>{r.title}</b>],
          [null, "Case", (r) => r.case.number],
          ["severity", "Severity", (r) => <Badge>{r.severity}</Badge>],
          ["score", "Risk score"],
          [null, "Confidence", (r) => r.info.confidence + "%"],
          ["status", "Review"],
          [null, "Observed", (r) => dt(r.info.time || r.created_at)],
          [null, "", () => <ChevronRight size={15} />],
        ]}
      />
    </>
  );
}
function Clusters({ c }: any) {
  const { open } = useApp();
  return (
    <>
      <Head
        title="Candidate clusters"
        sub="Common inputs suggest possible shared control. Collaborative spending can create false links."
      />
      <FilterTable
        title="Cluster edges"
        filter="status"
        rows={c.clusters}
        onRow={(row) =>
          open("Review cluster edge", <Decision cluster row={row} c={c} />)
        }
        cols={[
          [null, "Candidate", (r) => "Edge #" + r.id],
          [
            null,
            "Addresses",
            (r) =>
              r.info.members.map((a) => <div key={a}>{addrLink(c, a)}</div>),
          ],
          [null, "Transaction", (r) => txLink(c, r.subject)],
          [null, "Confidence", (r) => r.info.confidence + "%"],
          ["status", "Decision", (r) => <Badge>{r.status}</Badge>],
          [null, "", () => <Button small>Review</Button>],
        ]}
      />
    </>
  );
}
function Timeline({ c }: any) {
  const [filter, set] = useState("All"),
    [count, more] = useState(30);
  const data = [
    ...c.txs.map((t) => [
      t.time,
      "Payment",
      btc(t.outputs.reduce((s, x) => s + x.value, 0)) + " BTC",
      txLink(c, t.txid),
    ]),
    ...c.findings.map((f) => [
      f.info.time || f.created_at,
      "Finding",
      f.title,
      <Link to={base(c) + "/findings/" + f.id}>
        {f.info.hop != null ? "Hop " + f.info.hop + " · " : ""}
        {f.info.severity}
      </Link>,
    ]),
    ...c.events.map((e) => [e.created_at, "Activity", e.action, e.actor]),
    ...c.observations.map((o) => [
      o.info.accessed,
      "OSINT",
      o.title,
      o.info.confidence,
    ]),
  ]
    .filter((x) => filter == "All" || x[1] == filter)
    .sort((a, b) => Date.parse(b[0]) - Date.parse(a[0]));
  return (
    <>
      <Head
        title="Case timeline"
        sub="Transactions, observations and analyst activity in UTC."
      />
      <Panel
        title="Events"
        tools={
          <Select
            options={["All", "Payment", "Finding", "Activity", "OSINT"]}
            onChange={(e) => set(e.target.value)}
          />
        }
      >
        <div className="timeline">
          {data.slice(0, count).map(([time, type, name, sub], i) => (
            <div key={i}>
              <time>{dt(time)}</time>
              <i />
              <Badge>{type}</Badge>
              <b>{name}</b>
              <span>{sub}</span>
            </div>
          ))}
          {!data.length && <Empty />}
          {data.length > count && (
            <Button onClick={() => more(count + 30)}>Load more</Button>
          )}
        </div>
      </Panel>
    </>
  );
}

function Attribution({ c, edit }: any) {
  const { open, admin, mutate } = useApp();
  const subjects = new Set<string>(
    [
      ...c.seeds,
      ...c.labels.map((l) => l.address),
      ...c.observations.map((o) => o.subject),
      ...(c.accounts?.records || []).map((r) => r.address),
    ].filter((a) => c.wallets.some((w) => w.address == a)),
  );
  const results = Array.from(subjects).map((address) => {
    const labels = c.labels.filter((l) => l.address === address);
    const direct = c.observations.filter((o) => o.subject === address);
    const verified = labels.filter((l) => l.verified);
    const listed = [
      ...new Set(direct.map((o) => o.info.entity).filter(Boolean)),
    ];
    const entities = [...new Set([...verified.map((l) => l.label), ...listed])];
    const txids = c.txs
      .filter((t) =>
        [...t.inputs, ...t.outputs].some((io) => io.address === address),
      )
      .map((t) => t.txid);
    const context = c.observations.filter((o) => txids.includes(o.subject));
    const edges = c.clusters.filter((k) => k.info.members.includes(address));
    const reviews = c.notes.filter((n) => n.subject === address);
    const state =
      entities.length > 1
        ? listed.length
          ? "Multiple candidates"
          : "Conflicting labels"
        : verified.length
          ? "Verified label"
          : labels.length
            ? "Unverified label"
            : direct.length
              ? "Observation only"
              : "Unknown";
    return {
      address,
      candidate: entities.join(" / ") || "Unattributed",
      state,
      labels,
      direct,
      context,
      edges,
      txids,
      reviews,
    };
  });
  function inspect(row) {
    open(
      "Attribution evidence",
      <div className="stack">
        <div className="spread">
          <h3>{row.candidate}</h3>
          <Badge>{row.state}</Badge>
        </div>
        <Identifier full v={row.address} />
        <div className="notice">
          Labels describe a possible entity or service interaction. Only exact
          address matches are shown. A service may control funds for many
          customers. Ownership and personal identity remain unconfirmed.
        </div>
        {row.labels.map((l) => (
          <Panel
            key={l.id}
            title={l.label}
            tools={
              <Badge>{l.verified ? "Verified source" : "Unverified"}</Badge>
            }
          >
            <div className="pad">
              <Details
                data={{
                  category: l.category,
                  confidence: l.confidence,
                  reference: l.source,
                  recorded: dt(l.created_at),
                }}
              />
            </div>
          </Panel>
        ))}
        {[...row.direct, ...row.context].map((o) => (
          <Panel key={o.id} title={o.title}>
            <div className="pad">
              <Details
                data={{
                  link:
                    o.subject == row.address
                      ? "Exact address"
                      : "Related transaction only",
                  quote: o.info.quote,
                  confidence: o.info.confidence,
                  source: o.info.url,
                  hash: o.sha256,
                }}
              />
            </div>
          </Panel>
        ))}
        {row.reviews.map((n) => (
          <div className="notice" key={n.id}>
            {dt(n.created_at)} · {n.title}
          </div>
        ))}
        <div className="tools">
          {addrLink(c, row.address)}
          <Link to={base(c) + "/graph?node=" + row.address}>Inspect flow</Link>
          <Link to={base(c) + "/osint"}>Source register</Link>
        </div>
        {edit && (
          <Form
            submit="Record assessment"
            onSubmit={(d) =>
              mutate(
                cp(c) + "notes",
                {
                  subject: row.address,
                  status: "Reviewed",
                  body:
                    "Attribution assessment · " +
                    row.address +
                    " · " +
                    d.verdict +
                    " · " +
                    d.basis,
                },
                "Assessment recorded in case notes",
              )
            }
          >
            <Field
              name="verdict"
              label="Assessment"
              options={[
                "Insufficient evidence",
                "Possible association",
                "Association disputed",
              ]}
            />
            <Field name="basis" label="Evidence and limitations" area />
          </Form>
        )}
      </div>,
      true,
    );
  }
  return (
    <>
      <Head
        title="Candidate attribution"
        sub="Compare exact address labels, analyst observations and transaction context."
      >
        <ScreenButton c={c} edit={edit} />
        {admin && (
          <Link className="btn" to="/app/admin/labels">
            Entity labels
          </Link>
        )}
        <Link className="btn primary" to={base(c) + "/osint"}>
          Source register
        </Link>
      </Head>
      <AccountPanel c={c} />
      <FilterTable
        title="Evidence by address"
        filter="state"
        rows={results}
        onRow={inspect}
        empty="No matches. Collect a seed or link an observation to an address."
        cols={[
          [null, "Bitcoin address", (r) => addrLink(c, r.address)],
          ["candidate", "Candidate entity"],
          ["state", "Source status", (r) => <Badge>{r.state}</Badge>],
          [null, "Direct observations", (r) => r.direct.length],
          [null, "Cluster edges", (r) => r.edges.length],
          [null, "", () => <Button small>Inspect</Button>],
        ]}
      />
      <p>
        Attribution is limited to this case and the organization’s source
        register. An unknown address has no verified label here. Risk and
        common-input signals alone cannot identify a person.
      </p>
    </>
  );
}
