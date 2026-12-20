import React, { useState } from "react";
import { area, line, curveMonotoneX } from "d3-shape";
import {
  FolderClosed,
  FolderOpen,
  Wallet,
  ArrowLeftRight,
  TriangleAlert,
  Plus,
  CalendarDays,
  ArrowRight,
  ShieldAlert,
  ChevronRight,
  Maximize2,
  Layers,
  ArrowUpRight,
  ScanSearch,
  Activity,
  TrendingUp,
  Flag,
  Route,
  GitFork,
  GitMerge,
  Copy,
  FileText,
  Database,
  RefreshCw,
  CircleCheck,
  Timer,
  ShieldCheck,
  Globe,
  Bitcoin,
  Landmark,
} from "lucide-react";
import { Flow } from "./Graph";
import {
  Panel,
  Button,
  Head,
  Icon,
  Data,
  Link,
  Avatar,
  Badge,
  Select,
  Table,
  Form,
  Field,
  Empty,
  Toggle,
  FilterTable,
  useApp,
  go,
  dt,
  api,
  today,
  num,
  short,
  btc,
} from "./ui";
function Spark({ values, color, id }: any) {
  const min = Math.min(...values),
    max = Math.max(...values);
  const points: [number, number][] = values.map((x, i) => [
    (i * 112) / (values.length - 1),
    36 - ((x - min) * 30) / Math.max(1, max - min),
  ]);
  const l = line().curve(curveMonotoneX),
    a = area()
      .x((d) => d[0])
      .y0(44)
      .y1((d) => d[1])
      .curve(curveMonotoneX);
  return (
    <svg
      viewBox="0 0 114 45"
      className="spark"
      role="img"
      aria-label="Activity trend"
    >
      <defs>
        <linearGradient id={id} x1="0" x2="0" y1="0" y2="1">
          <stop offset="0" stopColor={color} stopOpacity=".23" />
          <stop offset="1" stopColor={color} stopOpacity=".01" />
        </linearGradient>
      </defs>
      <path d={a(points)!} fill={"url(#" + id + ")"} />
      <path
        d={l(points)!}
        fill="none"
        stroke={color}
        strokeWidth="2.25"
        strokeLinecap="round"
      />
    </svg>
  );
}
function Metrics({ cases, alerts, records, days }: any) {
  const { base, h } = useApp();
  const txs = (h.activity?.payments || []).map(([id, time]) => ({ id, time })),
    wallets = (h.activity?.addresses || []).map(([id, first_seen]) => ({
      id,
      first_seen,
    }));
  const series = (list, field) => {
    const buckets = Array(16).fill(0);
    list.forEach((x) => {
      if (!x[field]) return;
      const i = Math.floor(
        16 * (1 - (Date.now() - Date.parse(x[field])) / (days * 86400000)),
      );
      if (i >= 0 && i < 16) buckets[i]++;
    });
    return buckets.map((x) => Math.log(1 + x));
  };
  const groups: any[] = [
    [
      "Active cases",
      cases.filter((c) => c.status == "Active").length,
      FolderOpen,
      "#3275f5",
      "/app/cases",
      series(
        txs.filter((t) =>
          cases.some((c) => c.status == "Active" && c.id == t.id),
        ),
        "time",
      ),
      "Activity in active cases",
    ],
    [
      "Transactions",
      cases.reduce((n, c) => n + c.transactions, 0),
      ArrowLeftRight,
      "#8854e8",
      base + "/transactions",
      series(txs, "time"),
      "Observed transactions",
    ],
    [
      "Addresses tracked",
      cases.reduce((n, c) => n + c.addresses, 0),
      Wallet,
      "#0aaa91",
      base + "/addresses",
      series(wallets, "first_seen"),
      "Addresses first observed",
    ],
    [
      "High-risk alerts",
      alerts.length,
      ShieldAlert,
      "#f05260",
      "/app/findings",
      series(
        alerts.map((a) => a.info),
        "time",
      ),
      "High-risk transaction activity",
    ],
  ];
  return (
    <div className="metrics">
      {groups.map(([text, n, I, color, to, values, hint], i) => (
        <Link
          key={text}
          to={to}
          className="metric"
          title={hint + " · last " + days + " days"}
        >
          <div>
            <div className="metricLabel">
              <span style={{ background: color + "16", color }}>
                <I size={19} />
              </span>
              {text}
            </div>
            <strong>{num(n)}</strong>
          </div>
          <Spark id={"s" + i} color={color} values={values} />
        </Link>
      ))}
    </div>
  );
}
export function CaseTable({ rows, filter = false }: any) {
  const cols = [
    [
      null,
      "Case name",
      (r) => (
        <div className="rowtitle">
          <div className="folderIcon">
            <FolderClosed size={18} />
          </div>
          <b>{r.title}</b>
        </div>
      ),
    ],
    ["number", "Case ID", (r) => <span className="mono">{r.number}</span>],
    ["status", "Status", (r) => <Badge dot>{r.status}</Badge>],
    [
      "priority",
      "Priority",
      (r) => (
        <span className={"priority " + r.priority.toLowerCase()}>
          <Flag size={14} fill="currentColor" />
          {r.priority}
        </span>
      ),
    ],
    [
      "owner",
      "Investigator",
      (r) => (
        <div className="rowtitle">
          <Avatar name={r.owner} />
          {r.owner}
        </div>
      ),
    ],
    ["updated_at", "Last updated", (r) => dt(r.updated_at)],
    [null, "", () => <ChevronRight size={16} />],
  ];
  const opts = {
    rows,
    cols,
    onRow: (r) => go("/app/cases/" + r.id),
    empty: "No cases yet",
  };
  return filter ? (
    <FilterTable {...opts} filter="status" title="All cases" />
  ) : (
    <Table {...opts} />
  );
}
export function Cases() {
  const { h, lead } = useApp();
  return (
    <>
      <Head
        title="Cases"
        sub={h.cases.length + " investigations in your workspace"}
      >
        {lead && (
          <Button primary icon={Plus} onClick={() => go("/app/cases/new")}>
            New case
          </Button>
        )}
      </Head>
      <CaseTable rows={h.cases} filter />
    </>
  );
}
export function AlertList({ alerts, h }: any) {
  const icons = {
    mixer: GitFork,
    high: ArrowUpRight,
    report: ShieldAlert,
    split: GitFork,
    peel: Layers,
    cashout: Landmark,
    multi: GitMerge,
    fanin: GitMerge,
    service: Globe,
    change: Wallet,
  };
  const chosen: any[] = [];
  for (const f of alerts) {
    if (!chosen.some((x) => x.info.rule == f.info.rule)) chosen.push(f);
  }
  const list = [...chosen, ...alerts.filter((a) => !chosen.includes(a))].slice(
    0,
    5,
  );
  return (
    <div className="alertlist">
      {list.map((f, i) => {
        const I = icons[f.info.rule] || TriangleAlert,
          level = f.info.severity;
        return (
          <Link key={f.id} to={"/app/cases/" + f.case_id + "/findings/" + f.id}>
            <span className={"alerticon " + level.toLowerCase()}>
              <I size={18} />
            </span>
            <div className="alerttitle">
              <b>{f.title}</b>
              <span>
                {h.cases.find((x) => x.id === f.case_id)?.number} <em>·</em>{" "}
                {dt(f.info.time, false).slice(0, 6)}
              </span>
            </div>
            <Badge>{level}</Badge>
          </Link>
        );
      })}
      {!list.length && <Empty text="No pending alerts" />}
    </div>
  );
}
export function Dashboard() {
  const { h, lead, c, alerts, choose, base, admin } = useApp();
  const [days, setDays] = useState(30);
  const cases = h.cases,
    choices = cases.filter((c) => c.transactions);
  const current = choices.find((x) => x.id == c?.id) || choices[0];
  const pending = h.findings.filter(
    (f) =>
      f.status == "Requires review" &&
      cases.some((r) => r.id == f.case_id && r.status == "Active"),
  );
  const activeJobs = h.jobs.filter((r) =>
    ["Queued", "Running", "Failed", "Paused"].includes(r.status),
  );
  return (
    <div className="dashboard">
      <Head title="Investigation overview">
        <div className="dates">
          <CalendarDays size={16} />
          <Select
            aria-label="Activity period"
            options={[7, 30, 60, 90].map((n) => ({
              id: n,
              name: "Last " + n + " days",
            }))}
            value={days}
            onChange={(e) => setDays(+e.target.value)}
          />
        </div>
        {lead && (
          <Button primary icon={Plus} onClick={() => go("/app/cases/new")}>
            New case
          </Button>
        )}
      </Head>
      <Metrics cases={cases} days={days} alerts={alerts} />
      <div className="dashboardGrid">
        <Panel
          className="flowpanel"
          title="Transaction flow"
          tools={
            current && (
              <>
                <Select
                  aria-label="Graph case"
                  options={choices.map((c) => ({ id: c.id, name: c.number }))}
                  value={current.id}
                  onChange={(e) => choose(e.target.value)}
                />
                <Icon
                  icon={Maximize2}
                  label="Open transaction graph"
                  onClick={() => go("/app/cases/" + current.id + "/graph")}
                />
              </>
            )
          }
        >
          {current ? (
            <Data path={"cases/" + current.id}>
              {(d) => <Flow key={d.id} small c={d} />}
            </Data>
          ) : (
            <Empty text="No transaction data">
              <Link to={c ? base + "/intake" : "/app/cases/new"}>
                Start an investigation
              </Link>
            </Empty>
          )}
        </Panel>
        <Panel
          title="Priority alerts"
          className="alertsPanel"
          tools={
            <Link to="/app/findings">
              View all <ArrowRight size={14} />
            </Link>
          }
        >
          <AlertList alerts={pending} h={h} />
        </Panel>
      </div>
      <Panel
        title="Recent cases"
        tools={
          <Link to="/app/cases">
            View all cases <ArrowRight size={14} />
          </Link>
        }
      >
        <CaseTable rows={cases.slice(0, 5)} />
      </Panel>
      <div className="dashboardGrid lower">
        <Panel
          title="Processing jobs"
          tools={
            current && (
              <Link to={base + "/traces"}>
                View runs <ArrowRight size={14} />
              </Link>
            )
          }
        >
          <Table
            rows={activeJobs.length ? activeJobs : h.jobs.slice(0, 3)}
            cols={[
              [
                null,
                "Case",
                (j) => cases.find((c) => c.id == j.case_id)?.number,
              ],
              ["kind", "Job"],
              [null, "Status", (j) => <Badge>{j.status}</Badge>],
              [null, "Started (UTC)", (j) => dt(j.created_at)],
            ]}
            onRow={(j) => go("/app/cases/" + j.case_id + "/traces")}
          />
        </Panel>
        <Panel title="Workspace health">
          <div className="pad stack">
            <div className="spread">
              Evidence register{" "}
              <b>{cases.reduce((n, c) => n + c.files, 0)} hashed files</b>
            </div>
            <div className="spread">
              Cases with collection errors{" "}
              <b>
                {
                  new Set(
                    h.jobs
                      .filter((j) => j.status == "Failed")
                      .map((j) => j.case_id),
                  ).size
                }
              </b>
            </div>
            <div className="spread">
              Data providers <b>{h.providers.length} enabled</b>
            </div>
            {admin && (
              <Link to="/app/admin/providers">
                Check provider health <ArrowRight size={14} />
              </Link>
            )}
          </div>
        </Panel>
      </div>
    </div>
  );
}
export function NewCase() {
  const { h, me, mutate } = useApp();
  const [step, next] = useState(0),
    [p, provider] = useState(
      h.demo ? "Demo" : h.providers.find((x) => x != "Demo"),
    ),
    [input, seed] = useState("");
  const [number] = useState(
    "CF-" +
      new Date().getFullYear() +
      "-" +
      String(
        Math.max(
          0,
          ...h.cases.map((c) => parseInt(c.number.split("-").pop()) || 0),
        ) + 1,
      ).padStart(3, "0"),
  );
  return (
    <div className="wizard">
      <Head
        title="New case"
        sub="Define the scope and choose how to collect Bitcoin evidence."
      />
      <Panel
        title={["1. Case details", "2. Evidence collection"][step]}
        tools={<small>Step {step + 1} of 2</small>}
      >
        <div className="pad">
          <Form
            cancel={false}
            submit={step ? "Create case" : "Continue"}
            extra={
              <Button onClick={() => (step ? next(0) : go("/app/cases"))}>
                {step ? "Back" : "Cancel"}
              </Button>
            }
            onSubmit={async (d) => {
              if (!step) return next(1);
              const c = await mutate(
                "cases",
                {
                  ...d,
                  provider: p,
                  seeds: input.trim() ? input.trim().split(/[\s,]+/) : [],
                },
                "Case created",
              );
              go(
                "/app/cases/" +
                  c.id +
                  (input && p != "Import" ? "/traces" : "/intake"),
              );
            }}
          >
            <div hidden={step == 1}>
              <div className="formgrid">
                <Field
                  label="Case title"
                  name="title"
                  placeholder="Incident or organization"
                />
                <Field
                  label="Case number"
                  name="number"
                  defaultValue={number}
                />
                <Field
                  label="Jurisdiction"
                  name="jurisdiction"
                  defaultValue={h.org.jurisdiction}
                />
                <Field
                  label="Investigator"
                  name="owner_id"
                  options={h.users.filter(
                    (u) =>
                      u.active &&
                      ["Administrator", "Lead", "Analyst"].includes(u.role),
                  )}
                  defaultValue={me.id}
                />
                <Field
                  label="Incident date"
                  type="date"
                  name="incident"
                  max={today()}
                  defaultValue={today()}
                />
                <Field
                  label="Suspected family"
                  name="family"
                  optional
                  placeholder="Unknown"
                />
                <Field
                  label="Priority"
                  name="priority"
                  options={["Medium", "Low", "High", "Critical"]}
                />
                <Field
                  label="Classification"
                  name="classification"
                  options={["Confidential", "Restricted", "Internal", "Public"]}
                />
              </div>
              <br />
              <Field
                area
                label="Description and scope"
                name="description"
                optional
              />
            </div>
            {step == 1 && (
              <>
                <Field
                  label="Bitcoin provider"
                  name="provider"
                  options={h.providers.filter((x) => h.demo || x != "Demo")}
                  value={p}
                  onChange={(e) => {
                    provider(e.target.value);
                    seed("");
                  }}
                />
                <div className="notice">
                  {p == "Demo"
                    ? "Synthetic Bitcoin transactions. Never send funds to these addresses."
                    : p == "Import"
                      ? "Supply investigator-collected Esplora JSON during intake."
                      : "Live collection sends these identifiers to " +
                        p +
                        ". Only recent history is retrieved. Use authorized public identifiers."}
                </div>
                <Field
                  label="Bitcoin addresses or transaction IDs"
                  area
                  value={input}
                  onChange={(e) => seed(e.target.value)}
                  optional
                  placeholder="One per line, or add later"
                />
                {p == "Demo" && (
                  <Button icon={Bitcoin} onClick={() => seed(h.seed)}>
                    Use sample address
                  </Button>
                )}
                <small>
                  Bitcoin mainnet only. Privacy coins and cross-chain transfers
                  are unsupported.
                </small>
              </>
            )}
          </Form>
        </div>
      </Panel>
    </div>
  );
}
