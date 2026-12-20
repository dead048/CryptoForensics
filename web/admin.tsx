import React, { useState } from "react";
import {
  Download,
  Plus,
  RefreshCw,
  ShieldCheck,
  Activity,
  Check,
} from "lucide-react";
import {
  api,
  Button,
  Head,
  Panel,
  Table,
  Data,
  FilterTable,
  Form,
  Field,
  Toggle,
  Select,
  Details,
  Link,
  Identifier,
  Badge,
  Empty,
  ErrorBox,
  useApp,
  dump,
  dt,
  short,
  today,
  title,
} from "./ui";

export function Administration({ page }: any) {
  const { admin, auditor, open, h, act, mutate, toast } = useApp();
  const url = "admin/" + page;
  const [auditPage, setPage] = useState(1);
  if (!admin && !(auditor && page == "audit-log"))
    return <Empty text="Administrator access required" />;
  const roles = ["Administrator", "Lead", "Analyst", "Reviewer", "Auditor"];
  const userForm = (u?: any) =>
    open(
      u ? "Edit member" : "Invite member",
      <Form
        submit={u ? "Save" : "Create invitation"}
        onSubmit={async (d) => {
          const result = await mutate(url, {
            ...d,
            id: u?.id,
            active: !!d.active,
          });
          if (result.path)
            open(
              "Invitation link",
              <div className="stack">
                Securely share this one-use link with the intended recipient.
                Expires in 48 hours.
                <Identifier full v={location.origin + result.path} />
              </div>,
            );
        }}
      >
        {!u ? (
          <Field type="email" name="email" label="Email" />
        ) : (
          <>
            <b>{u.name}</b>
            <Toggle label="Active" name="active" defaultChecked={u.active} />
          </>
        )}
        <Field
          label="Role"
          name="role"
          options={roles}
          defaultValue={u?.role || "Analyst"}
        />
      </Form>,
    );
  if (page == "users")
    return (
      <>
        <Head title="Users and roles">
          <Button primary icon={Plus} onClick={() => userForm()}>
            Invite member
          </Button>
        </Head>
        <FilterTable
          rows={h.users}
          filter="role"
          title="Members"
          cols={[
            ["name", "Name"],
            ["email", "Email"],
            ["role", "Role"],
            [null, "Last login", (u) => dt(u.last_login_at)],
            [
              null,
              "Access",
              (u) => <Badge>{u.active ? "Active" : "Disabled"}</Badge>,
            ],
            [
              null,
              "",
              (u) =>
                u.id != h.user.id && (
                  <Button small onClick={() => userForm(u)}>
                    Edit
                  </Button>
                ),
            ],
          ]}
        />
      </>
    );
  if (page == "audit-log")
    return (
      <>
        <Head title="Audit log" sub="Append-only records. Times shown in UTC.">
          <Button
            icon={ShieldCheck}
            onClick={async () => {
              const r = await act(url, {}, "");
              if (r)
                toast(
                  r.valid ? "Audit hashes verified" : "Integrity check failed",
                );
            }}
          >
            Verify hashes
          </Button>
        </Head>
        <Data path={url + "?per_page=100&page=" + auditPage}>
          {(rows) => (
            <FilterTable
              title={"Events · " + auditPage}
              tools={
                <>
                  <Button
                    small
                    disabled={auditPage <= 1}
                    onClick={() => setPage(auditPage - 1)}
                  >
                    Previous
                  </Button>
                  <Button
                    small
                    disabled={rows.length < 100}
                    onClick={() => setPage(auditPage + 1)}
                  >
                    Next
                  </Button>
                  <Button
                    small
                    icon={Download}
                    onClick={() => dump(rows, "audit-" + auditPage, "csv")}
                  >
                    CSV
                  </Button>
                </>
              }
              rows={rows}
              filter="actor"
              cols={[
                [null, "Time", (x) => dt(x.created_at)],
                ["actor", "Actor"],
                ["action", "Action"],
                ["resource", "Reference"],
                [
                  null,
                  "Case",
                  (x) =>
                    h.cases.find((c) => c.id == x.case_id)?.number ||
                    "Organization",
                ],
                [null, "Digest", (x) => <Identifier v={x.sha256} />],
              ]}
              onRow={(x) => open("Audit event", <Details data={x} />)}
            />
          )}
        </Data>
      </>
    );
  if (page == "system-health")
    return (
      <>
        <Head title="System health" />
        <Data path={url} ms={12000}>
          {(data) => (
            <>
              <Panel title={"CryptoForensics " + data.version}>
                <div className="pad">
                  <Details
                    data={{
                      database: data.database ? "Connected" : "Offline",
                      redis: data.redis ? "Connected" : "Offline",
                      workers: data.workers,
                      queued: data.queue,
                      storage: data.storage ? "Available" : "Unavailable",
                      job_failures: data.failures,
                    }}
                  />
                </div>
              </Panel>
              <FilterTable
                title="Job latency"
                rows={data.runs}
                filter="status"
                cols={[
                  ["id", "Run"],
                  ["kind", "Type"],
                  ["status", "State"],
                  [
                    null,
                    "Elapsed",
                    (x) =>
                      x.completed_at
                        ? Date.parse(x.completed_at) -
                          Date.parse(x.started_at) +
                          " ms"
                        : "—",
                  ],
                  ["error", "Error"],
                ]}
              />
            </>
          )}
        </Data>
      </>
    );
  return (
    <>
      <Head title={title(page)} />
      <Data path={url}>
        {({
          organization: o,
          settings: s,
          rules,
          labels,
          defaults,
          providers,
        }) => {
          switch (page) {
            case "organization":
              return (
                <Panel title="Organization profile">
                  <div className="pad wizard">
                    <Form
                      cancel={false}
                      onSubmit={(d) =>
                        mutate(url, { ...d, evaluation: !!d.evaluation })
                      }
                    >
                      <Field
                        label="Organization name"
                        name="name"
                        defaultValue={o.name}
                      />
                      <Field
                        name="jurisdiction"
                        label="Default jurisdiction"
                        defaultValue={o.jurisdiction}
                      />
                      <Field
                        type="number"
                        min={1}
                        name="retention"
                        label="Default retention review after (days)"
                        defaultValue={o.retention}
                        hint="Scheduled maintenance archives overdue cases unless a hold applies. Evidence is preserved."
                      />
                      <Toggle
                        name="evaluation"
                        label="Enable research evaluation for investigators"
                        defaultChecked={s.evaluation}
                      />
                    </Form>
                  </div>
                </Panel>
              );
            case "analysis-rules":
              return (
                <Panel title="Detection rules">
                  <div className="pad">
                    <Form
                      cancel={false}
                      onSubmit={(d, fd) =>
                        mutate(url, {
                          disabled: Object.keys(rules).filter(
                            (k) => !fd.getAll("enabled").includes(k),
                          ),
                        })
                      }
                    >
                      {Object.entries(rules).map(([k, r]: any) => (
                        <div className="setting" key={k}>
                          <Toggle
                            label={r[0] + " · v1.0"}
                            name="enabled"
                            value={k}
                            defaultChecked={!s.disabled?.includes(k)}
                          />
                          <p>
                            {r[1]} {r[2]} Base points · {r[3]}
                          </p>
                        </div>
                      ))}
                    </Form>
                  </div>
                </Panel>
              );
            case "providers":
              return (
                <Panel title="Bitcoin data providers">
                  <div className="pad">
                    <Form
                      cancel={false}
                      onSubmit={(d, fd) =>
                        mutate(url, { providers: fd.getAll("providers") })
                      }
                    >
                      {providers
                        .filter((p) => h.demo || p != "Demo")
                        .map((p) => (
                          <div className="spread" key={p}>
                            <Toggle
                              name="providers"
                              value={p}
                              defaultChecked={h.providers.includes(p)}
                              label={p}
                            />
                            <Button
                              icon={Activity}
                              onClick={async () => {
                                const r = await act(url, { check: p }, "");
                                if (r) toast(r.message + " · " + r.ms + " ms");
                              }}
                            >
                              Test connection
                            </Button>
                          </div>
                        ))}
                      <p>
                        Public provider limit · 30 requests per minute per
                        provider. Responses cached for 120 seconds. Disable a
                        source to prevent new cases using it.
                      </p>
                      <div className="notice">
                        Bitcoin Core RPC · Planned. Other chains and privacy
                        coins are unsupported.
                      </div>
                    </Form>
                  </div>
                </Panel>
              );
            case "risk-models":
              return <RiskEditor s={s} defaults={defaults} />;
            case "labels":
              return (
                <FilterTable
                  title="Organization labels"
                  rows={labels}
                  filter="category"
                  tools={
                    <Button
                      primary
                      icon={Plus}
                      onClick={() =>
                        open(
                          "Add entity label",
                          <Form
                            onSubmit={(d) =>
                              mutate(url, { ...d, verified: !!d.verified })
                            }
                          >
                            <Field label="Label" name="label" />
                            <Field name="address" label="Bitcoin address" />
                            <Field
                              label="Category"
                              name="category"
                              options={[
                                "Service",
                                "Exchange",
                                "Mixer",
                                "Ransomware",
                                "Other",
                              ]}
                            />
                            <Field
                              name="confidence"
                              label="Confidence"
                              options={["Medium", "Low", "High"]}
                            />
                            <Field
                              name="source"
                              type="url"
                              label="Source URL"
                            />
                            <Toggle
                              name="verified"
                              label="I independently verified this source and link"
                            />
                          </Form>,
                        )
                      }
                    >
                      Add label
                    </Button>
                  }
                  cols={[
                    ["label", "Entity"],
                    [null, "Address", (l) => <Identifier v={l.address} />],
                    ["category", "Category"],
                    ["confidence", "Confidence"],
                    [
                      null,
                      "Status",
                      (l) => (l.verified ? "Verified" : "Unverified"),
                    ],
                    [null, "Source", (l) => short(l.source, 24)],
                  ]}
                  onRow={(r) => open("Label metadata", <Details data={r} />)}
                />
              );
            default:
              return <Empty text="Unknown setting" />;
          }
        }}
      </Data>
    </>
  );
}
function RiskEditor({ s, defaults }: any) {
  const { mutate, act } = useApp(),
    url = "admin/risk-models";
  const model = s.model || "R1",
    models = s.models || { R1: defaults };
  const [weights, set] = useState(models[model]);
  return (
    <div className="two">
      <Panel title={"Active scoring model · " + model}>
        <div className="pad">
          <Form
            cancel={false}
            submit="Create and activate version"
            onSubmit={(d) => mutate(url, d)}
          >
            <div className="formgrid">
              {Object.keys(weights).map((k) => (
                <Field
                  type="number"
                  key={k}
                  label={title(k)}
                  name={k}
                  min={0}
                  max={50}
                  value={weights[k]}
                  onChange={(e) => set({ ...weights, [k]: +e.target.value })}
                />
              ))}
            </div>
            <div className="notice">
              Example score ·{" "}
              {Math.min(
                100,
                32 +
                  (Object.values(weights) as number[]).reduce(
                    (a, b) => a + b,
                    0,
                  ),
              )}
              /100 for a common-input observation with all signals and full data
              quality.
            </div>
          </Form>
        </div>
      </Panel>
      <Panel title="Versions">
        <div className="pad stack">
          {Object.keys(models).map((version) => (
            <div className="spread" key={version}>
              <b>{version}</b>
              <Button
                disabled={version == model}
                onClick={() => {
                  act(url, { version });
                  set(models[version]);
                }}
              >
                Activate
              </Button>
            </div>
          ))}
        </div>
      </Panel>
    </div>
  );
}
export function Evaluation() {
  const { h, me, mutate, open, close } = useApp();
  const [comparison, compare] = useState<string[]>([]);
  const [dataset, setDataset] = useState("");
  if (!h.evaluation || me.role == "Auditor")
    return <Empty text="Evaluation is disabled" />;
  return (
    <>
      <Head
        title="Research evaluation"
        sub="Compare labeled Bitcoin ledgers. Experiments are isolated from case findings."
      />
      <Panel title="Run experiment">
        <div className="pad">
          <Form
            cancel={false}
            submit="Evaluate"
            onSubmit={(d, fd) =>
              mutate(
                "evaluation",
                {
                  threshold: d.threshold,
                  disable: fd.getAll("disable"),
                  dataset: d.dataset ? JSON.parse(d.dataset) : null,
                },
                "Experiment saved",
              )
            }
          >
            <Field
              type="number"
              min={0}
              max={100}
              name="threshold"
              label="Confidence threshold (%)"
              defaultValue={45}
            />
            <div className="tools">
              <Toggle
                name="disable"
                value="multi"
                label="Exclude common-input clustering"
              />
              <Toggle
                name="disable"
                value="change"
                label="Exclude candidate change"
              />
            </div>
            <Field
              label="Load benchmark JSON"
              type="file"
              accept=".json"
              optional
              onChange={async (e) => {
                const f = e.target.files?.[0];
                if (f) setDataset(await f.text());
              }}
            />
            <Field
              value={dataset}
              onChange={(e) => setDataset(e.target.value)}
              name="dataset"
              label="Ground truth JSON · optional"
              area
              optional
              placeholder='{"version":"reference-1","clusters":[["address1","address2"]],"change":[],"transactions":[]}'
              hint="Leave blank to use the fictional ledger. Include seed and ledger (up to 500 Esplora transactions) to evaluate another dataset. Supply provider_attempts and provider_failures only if recorded."
            />
          </Form>
        </div>
      </Panel>
      <Data path="evaluation">
        {(rows) => (
          <Panel title="Experiment snapshots">
            <div className="pad stack">
              <small>
                Choose two runs to compare. Precision and recall use labeled
                pairs. Coverage measures reachable expected transactions.
                Latency measures local processing only.
              </small>
              {comparison.length === 2 && (
                <Comparison
                  rows={rows.filter((r) => comparison.includes(String(r.id)))}
                />
              )}
            </div>
            <Table
              rows={rows}
              onRow={(r) =>
                open(
                  "Experiment results",
                  <div className="stack">
                    <Data path={"evaluation/" + r.id}>
                      {(e) => (
                        <>
                          <Details
                            data={{ ...e.result, dataset_hash: e.sha256 }}
                          />
                          <Button
                            onClick={() => dump(e.dataset, "reference-" + e.id)}
                          >
                            Download dataset
                          </Button>
                          <Button
                            onClick={() => {
                              setDataset(JSON.stringify(e.dataset));
                              close();
                              window.scrollTo(0, 0);
                            }}
                          >
                            Reuse dataset
                          </Button>
                          <div className="tools">
                            <Button onClick={() => dump(e, "experiment")}>
                              JSON
                            </Button>
                            <Button
                              onClick={() =>
                                dump(
                                  { ...e.result, sha256: e.sha256 },
                                  "experiment",
                                  "csv",
                                )
                              }
                            >
                              CSV
                            </Button>
                          </div>
                        </>
                      )}
                    </Data>
                  </div>,
                  true,
                )
              }
              cols={[
                [
                  null,
                  "Compare",
                  (r) => (
                    <input
                      type="checkbox"
                      aria-label={"Compare run " + r.id}
                      checked={comparison.includes(String(r.id))}
                      onClick={(e) => e.stopPropagation()}
                      onChange={(e) =>
                        compare(
                          e.target.checked
                            ? [...comparison.slice(-1), String(r.id)]
                            : comparison.filter((id) => id !== String(r.id)),
                        )
                      }
                    />
                  ),
                ],
                [null, "Dataset", (r) => r.result.dataset],
                [null, "Threshold", (r) => r.result.threshold],
                [
                  null,
                  "Cluster precision",
                  (r) => r.result.clusters.precision.toFixed(3),
                ],
                [null, "Recall", (r) => r.result.clusters.recall.toFixed(3)],
                [
                  null,
                  "Trace coverage",
                  (r) => r.result.trace_coverage?.toFixed(3) ?? "—",
                ],
                [null, "Timestamp", (r) => dt(r.created_at)],
              ]}
            />
          </Panel>
        )}
      </Data>
    </>
  );
}

function Comparison({ rows }: any) {
  if (rows.length !== 2) return null;
  const [a, b] = rows;
  return (
    <>
      <div className="notice">
        {a.sha256 === b.sha256 && a.result.ledger_hash === b.result.ledger_hash
          ? "Same reference dataset"
          : "Different reference data. Treat changes as descriptive only."}
      </div>
      <Table
        rows={[
          ["Threshold", "threshold"],
          ["Cluster precision", "clusters.precision"],
          ["Cluster recall", "clusters.recall"],
          ["Change false positive rate", "change.false_positive_rate"],
          ["Trace coverage", "trace_coverage"],
          ["Disabled rules", "disabled"],
          ["Model", "model"],
        ]}
        cols={[
          [null, "Measure", (r) => r[0]],
          ...rows.map((e) => [
            null,
            "Run #" + e.id,
            (r) => {
              const v = r[1].split(".").reduce((a, k) => a?.[k], e.result);
              return Array.isArray(v)
                ? v.join(", ") || "None"
                : typeof v === "number"
                  ? Number(v.toFixed(4))
                  : (v ?? "—");
            },
          ]),
        ]}
      />
    </>
  );
}
