import { ScreenButton } from "./screen";
import { Expand } from "./expand";
import React, { useState } from "react";
import {
  Plus,
  Lock,
  Check,
  Download,
  RefreshCw,
  ExternalLink,
  Paperclip,
  Database,
  FilePlus,
  FileText,
  ShieldCheck,
  Upload,
} from "lucide-react";
import {
  api,
  go,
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
} from "./ui";
import { base, cp, canEdit } from "./case";
function UploadForm({ c, ingest }: any) {
  const { mutate } = useApp();
  const [file, setFile] = useState<any>(),
    [preview, show] = useState<any>();
  return (
    <Form
      submit={
        ingest
          ? preview
            ? "Confirm import"
            : "Preview import"
          : "Collect evidence"
      }
      onSubmit={async (d) => {
        if (!file || file.size > 2097152)
          throw Error("Select a file up to 2 MiB");
        const data = {
          ...d,
          name: file.name,
          content: new TextDecoder("utf-8", { fatal: true }).decode(
            await file.arrayBuffer(),
          ),
        };
        if (ingest && !preview) return show(await api(cp(c) + "preview", data));
        await mutate(
          cp(c) + (ingest ? "import" : "evidence"),
          { ...data, hash: preview?.hash },
          ingest ? "Imported" : "Evidence collected",
        );
      }}
    >
      <div className="notice">
        {ingest
          ? "CSV needs a seed header and one identifier per line (up to 50). For Esplora JSON, create an Import case and upload an array of up to 500 transactions."
          : "Plain text evidence only. Files are hashed and stored without rendering."}{" "}
        UTF-8 · 2 MiB maximum.
      </div>
      <Field
        label="Select evidence file"
        type="file"
        accept={ingest ? ".json,.csv" : ".txt,.json,.csv"}
        onChange={(e) => {
          setFile(e.target.files[0]);
          show(undefined);
        }}
      />
      {!ingest && <Field label="Source and collection context" name="source" />}
      {preview && (
        <>
          <Details data={{ records: preview.count, sha256: preview.hash }} />
          <pre>{JSON.stringify(preview.sample, null, 2)}</pre>
        </>
      )}
    </Form>
  );
}
export function Intake({ c, edit }: any) {
  const { open, mutate, h } = useApp();
  return (
    <>
      <Head
        title="Evidence intake"
        sub={"Bitcoin · " + c.provider + " provider"}
      >
        <Expand c={c} edit={edit} />
        {edit && (
          <>
            <Button
              icon={Upload}
              onClick={() =>
                open("Import records", <UploadForm c={c} ingest />)
              }
            >
              Import CSV / JSON
            </Button>
            <Button
              icon={Paperclip}
              onClick={() => open("Collect file", <UploadForm c={c} />)}
            >
              Add file
            </Button>
          </>
        )}
      </Head>
      <div className="two">
        <Panel title="Seed identifiers">
          <div className="pad stack">
            {edit ? (
              <Form
                submit="Add seeds"
                cancel={false}
                onSubmit={async (d) => {
                  await mutate(
                    cp(c) + "seeds",
                    { ...d, seeds: d.input.trim().split(/[\s,]+/) },
                    "Seeds recorded",
                  );
                  go(base(c) + "/traces");
                }}
              >
                <Field
                  name="input"
                  label="Bitcoin addresses or transaction IDs"
                  area
                  placeholder="Enter one identifier per line"
                />
                <Field label="Wallet label" name="label" optional />
                <div className="notice">
                  {c.provider == "Demo"
                    ? "Uses fictional transactions only."
                    : c.provider == "Import"
                      ? "Add JSON separately to collect transaction data."
                      : "Live requests disclose these public identifiers to " +
                        c.provider +
                        ". Use Collect history after initial intake to retrieve older pages and follow spends."}
                </div>
              </Form>
            ) : (
              <p>Read-only case.</p>
            )}
          </div>
        </Panel>
        <Panel title="Collection register">
          <div className="pad stack">
            {c.seeds.map((s) => (
              <div key={s}>
                <Identifier v={s} full />
                <small>{c.tags[s]}</small>
              </div>
            ))}
            {!c.seeds.length && <Empty text="No seeds collected" />}
            <Link to={base(c) + "/osint"}>Add an external reference</Link>
            <Link to={base(c) + "/notes"}>Open analyst notes</Link>
            <Link to={base(c) + "/evidence"}>View evidence manifest</Link>
          </div>
        </Panel>
      </div>
    </>
  );
}
export function Evidence({ c, edit }: any) {
  const { open, mutate, act, toast, auditor } = useApp();
  const download = async (f) => {
    try {
      await api(cp(c) + "evidence/" + f.id, {}, f.name);
      toast("Evidence verified and downloaded");
    } catch (e: any) {
      toast(e.message);
    }
  };
  return (
    <>
      <Head
        title="Evidence"
        sub="Original records and chain of custody. SHA-256 is checked before each file download."
      >
        <Button
          icon={ShieldCheck}
          onClick={() => act(cp(c) + "verify", {}, "All evidence hashes match")}
        >
          Verify integrity
        </Button>
        <Button
          icon={Download}
          onClick={async () => {
            if (
              await act(
                cp(c) + "export",
                { resource: "Manifest" },
                "Manifest exported",
              )
            )
              dump(
                {
                  case: c.number,
                  files: c.evidence,
                  custody: await api(cp(c) + "custody?per_page=500"),
                },
                c.number + "-manifest",
              );
          }}
        >
          Manifest
        </Button>
        {edit && (
          <Button
            primary
            icon={Plus}
            onClick={() => open("Collect file", <UploadForm c={c} />)}
          >
            Add file
          </Button>
        )}
      </Head>
      <FilterTable
        rows={c.evidence}
        title="Collected evidence"
        filter="kind"
        cols={[
          [
            null,
            "Artifact",
            (r) => (
              <b>
                #{r.id} · {r.name}
              </b>
            ),
          ],
          ["source", "Source"],
          ["kind", "Type"],
          [null, "SHA-256", (r) => <Identifier v={r.sha256} />],
          [null, "Collected", (r) => dt(r.created_at)],
          [
            null,
            "",
            (r) =>
              !auditor && (
                <Button
                  small
                  icon={Download}
                  onClick={(e) => {
                    e.stopPropagation();
                    download(r);
                  }}
                >
                  Original
                </Button>
              ),
          ],
        ]}
        onRow={(r) => open("Artifact metadata", <Details data={r} />)}
      />
      <FilterTable
        title="Chain of custody"
        rows={c.events}
        cols={[
          [null, "Time (UTC)", (r) => dt(r.created_at)],
          ["actor", "Actor"],
          ["action", "Event"],
          ["resource", "Reference"],
          [null, "Audit hash", (r) => <Identifier v={r.sha256} />],
        ]}
        onRow={(r) => open("Event", <Details data={r} />)}
      />
    </>
  );
}
export function Notes({ c }: any) {
  const { h, me, open, mutate } = useApp();
  return (
    <>
      <Head
        title="Analyst notes"
        sub="Case-visible comments. Mentions are recorded as text."
      >
        {c.status == "Active" && me.role != "Auditor" && (
          <Button
            primary
            icon={Plus}
            onClick={() =>
              open(
                "Add note",
                <Form
                  onSubmit={(d) => mutate(cp(c) + "notes", d, "Note added")}
                >
                  <Field
                    area
                    name="body"
                    label="Comment"
                    placeholder="Use @name to mention a colleague"
                  />
                  <Field name="subject" label="Related item" optional />
                  <Field
                    label="Review status"
                    name="status"
                    options={["Open", "Requires review", "Reviewed"]}
                  />
                </Form>,
              )
            }
          >
            Add note
          </Button>
        )}
      </Head>
      {!c.notes.length && <Empty />}
      {c.notes.map((n) => (
        <Panel
          key={n.id}
          title={h.users.find((u) => u.id == n.user_id)?.name}
          tools={
            <>
              <Badge>{n.status}</Badge>
              {dt(n.created_at)}
            </>
          }
        >
          <div className="pad">
            <p>{n.title}</p>
            <small>{n.subject}</small>
          </div>
        </Panel>
      ))}
    </>
  );
}
export function Osint({ c, edit }: any) {
  const { open, mutate } = useApp();
  const subjects = [
    ...c.seeds,
    ...c.wallets.map((w) => w.address),
    ...c.txs.map((t) => t.txid),
    ...c.findings.map((f) => "Finding #" + f.id),
    ...c.clusters.map((f) => "Edge #" + f.id),
  ];
  return (
    <>
      <Head
        title="OSINT observations"
        sub="Document public evidence or check a source list. Analyst links are never fetched."
      >
        <ScreenButton c={c} edit={edit} />
        {edit && (
          <Button
            primary
            icon={Plus}
            onClick={() =>
              open(
                "Add observation",
                <Form
                  submit="Save observation"
                  onSubmit={(d) =>
                    mutate(cp(c) + "osint", d, "Observation recorded")
                  }
                >
                  <Field label="Title" name="title" />
                  <Field label="Source URL" name="url" type="url" />
                  <div className="formgrid">
                    <Field
                      name="type"
                      label="Source type"
                      options={[
                        "Incident report",
                        "Public advisory",
                        "Research",
                        "Authorized archive",
                        "Court record",
                        "Other",
                      ]}
                    />
                    <Field
                      label="Confidence"
                      name="confidence"
                      options={["Medium", "High", "Low"]}
                    />
                    <Field
                      name="published"
                      type="date"
                      optional
                      label="Published"
                    />
                    <Field
                      name="accessed"
                      type="date"
                      label="Accessed"
                      defaultValue={today()}
                    />
                  </div>
                  <Field
                    name="subject"
                    label="Related address, transaction, edge or finding"
                    list="subjects"
                    placeholder="Type to search or enter an entity"
                  />
                  <datalist id="subjects">
                    {[...new Set(subjects)].map((s: any) => (
                      <option key={s}>{s}</option>
                    ))}
                  </datalist>
                  <Field name="quote" label="Quoted observation" area />
                  <Field name="notes" label="Analyst notes" optional />
                </Form>,
                true,
              )
            }
          >
            Add observation
          </Button>
        )}
      </Head>
      <FilterTable
        title="Source register"
        rows={c.observations}
        cols={[
          ["title", "Title", (r) => <b>{r.title}</b>],
          [null, "Source type", (r) => r.info.type],
          [null, "Linked subject", (r) => short(r.subject, 12)],
          [null, "Confidence", (r) => r.info.confidence],
          [null, "Accessed", (r) => r.info.accessed],
          [null, "Source hash", (r) => <Identifier v={r.sha256} />],
        ]}
        onRow={(r) =>
          open(
            "Analyst observation",
            <div className="stack">
              <Badge>Analyst observation</Badge>
              <Details data={{ ...r.info, sha256: r.sha256 }} />
            </div>,
          )
        }
      />
    </>
  );
}
const sections = [
  "Transactions",
  "Findings",
  "Clusters",
  "OSINT",
  "Evidence",
  "Custody",
  "Graph",
  "Timeline",
  "Notes",
];
function ReportForm({ c }: any) {
  const { me, mutate } = useApp();
  const [select, set] = useState("all");
  return (
    <Form
      submit="Create draft"
      onSubmit={async (d, fd) => {
        const payload = {
          ...d,
          sections: fd.getAll("sections"),
          findings:
            select == "all"
              ? c.findings.map((f) => f.id)
              : fd.getAll("findings"),
        };
        await mutate(cp(c) + "reports", payload, "Report snapshot created");
        go(base(c) + "/reports");
      }}
    >
      <Field
        label="Report title"
        name="title"
        defaultValue={c.title + " · Bitcoin flow analysis"}
      />
      <div className="notice">
        {c.number} · {me.name} · {c.jurisdiction} · {c.classification}
      </div>
      <Field
        name="scope"
        area
        label="Scope and questions"
        defaultValue={c.description}
        optional
      />
      <div className="formgrid">
        <Field
          label="Audience"
          name="audience"
          options={[
            "Investigative review",
            "Legal counsel",
            "Court preparation",
            "Internal briefing",
          ]}
        />
        <Field
          label="Findings"
          options={[
            { id: "all", name: "All findings" },
            { id: "some", name: "Select findings" },
          ]}
          onChange={(e) => set(e.target.value)}
        />
        <Field name="from" type="date" label="From" optional />
        <Field name="to" label="Through" type="date" optional />
      </div>
      {select == "some" && (
        <div className="scroll">
          {c.findings.map((f) => (
            <Toggle
              key={f.id}
              name="findings"
              value={f.id}
              label={"#" + f.id + " · " + f.title + " · " + f.status}
              defaultChecked={f.status == "Accepted"}
            />
          ))}
        </div>
      )}
      <h3>Include sections</h3>
      <div className="formgrid">
        {sections.map((n) => (
          <Toggle key={n} label={n} name="sections" value={n} defaultChecked />
        ))}
      </div>
      <Field
        area
        optional
        name="conclusion"
        label="Analyst conclusions"
        placeholder="Separate supported facts from hypotheses."
      />
      <Field
        label="Evidentiary disclaimer"
        name="disclaimer"
        defaultValue="For authorized review. Independent corroboration required."
      />
    </Form>
  );
}
function ReportDetails({ c, r }: any) {
  const { me, lead, mutate, auditor, toast } = useApp();
  const url = cp(c) + "reports/" + r.id;
  const [filehash, hash] = useState("");
  async function download(format) {
    try {
      const v = await api(
        url + "/export",
        { format },
        c.number + "-v" + r.version + "." + format,
      );
      hash(v);
      toast(format.toUpperCase() + " exported");
    } catch (e: any) {
      toast(e.message);
    }
  }
  return (
    <div className="stack">
      <div className="spread">
        <h3>{r.title}</h3>
        <Badge>{r.status}</Badge>
      </div>
      <Details
        data={{
          case: c.number,
          version: r.version,
          snapshot: r.sha256,
          approved: r.locked_at ? dt(r.locked_at) : "Pending",
          seal: r.seal,
          signature: r.signature
            ? "Ed25519 · " + r.signature.key_id
            : r.locked_at
              ? "Digest only"
              : "Pending review",
        }}
      />
      <Data path={url}>
        {(full) => (
          <>
            <Details
              data={{
                author: full.snapshot.author,
                scope: full.snapshot.scope,
                sections: full.snapshot.sections,
                conclusions: full.snapshot.conclusion || "None submitted",
                ...(full.snapshot.account_links?.length
                  ? {
                      custodian_records: full.snapshot.account_links
                        .map(
                          (r) =>
                            r.institution +
                            " · " +
                            r.status +
                            " · " +
                            short(r.txid) +
                            ":" +
                            r.vout,
                        )
                        .join(" / "),
                    }
                  : {}),
              }}
            />
            <details>
              <summary>Inspect snapshot</summary>
              <pre>{JSON.stringify(full.snapshot, null, 2)}</pre>
            </details>
          </>
        )}
      </Data>
      {r.reviews.map((v, i) => (
        <div className="notice" key={i}>
          {v.name} · {v.decision} · {dt(v.time)}
          <p>{v.reason}</p>
        </div>
      ))}
      {(!auditor || r.locked_at) && (
        <div className="tools">
          {["pdf", "json", "csv", "html"].map((fmt) => (
            <Button
              small
              key={fmt}
              icon={Download}
              onClick={() => download(fmt)}
            >
              {fmt.toUpperCase()}
            </Button>
          ))}
        </div>
      )}
      {filehash && (
        <Details data={{ file_sha256: <Identifier v={filehash} full /> }} />
      )}
      {!r.locked_at &&
        c.status == "Active" &&
        (lead || me.role == "Reviewer") && (
          <Form
            submit="Submit review"
            onSubmit={(d) => mutate(url + "/review", d, "Review recorded")}
          >
            <Field
              label="Review decision"
              name="status"
              options={[
                "Comment",
                "Changes requested",
                "Rejected",
                ...(me.id != r.user_id ? ["Approved"] : []),
              ]}
            />
            <Field area label="Review note" name="reason" />
            <small>
              Approval seals this version. A different reviewer must approve a
              draft.
            </small>
          </Form>
        )}
    </div>
  );
}
export function Reports({ c }: any) {
  const { me, h, open } = useApp(),
    cases = h.cases.filter((x) => canEdit(x, me));
  function start(x) {
    open(
      "Create report",
      <Data path={cp(x).slice(0, -1)}>
        {(record) => <ReportForm c={record} />}
      </Data>,
      true,
    );
  }
  return (
    <>
      <Head
        title="Reports"
        sub="Versioned investigation snapshots and reviewer sign-off."
      >
        {(c ? canEdit(c, me) : !!cases.length) && (
          <Button
            icon={Plus}
            primary
            onClick={() =>
              c
                ? start(c)
                : open(
                    "Choose a case",
                    <div className="menuList">
                      {cases.map((x) => (
                        <button key={x.id} onClick={() => start(x)}>
                          {x.number} · {x.title}
                        </button>
                      ))}
                    </div>,
                  )
            }
          >
            Create report
          </Button>
        )}
      </Head>
      <FilterTable
        rows={c?.reports || h.reports}
        title="Report versions"
        filter="status"
        cols={[
          [null, "Title", (r) => <b>{r.title}</b>],
          [null, "Case", (r) => h.cases.find((x) => x.id == r.case_id)?.number],
          ["version", "Version"],
          ["status", "Review", (r) => <Badge>{r.status}</Badge>],
          [null, "Snapshot", (r) => <Identifier v={r.sha256} />],
          [null, "Created", (r) => dt(r.created_at)],
          [
            null,
            "",
            (r) => (
              <Button small icon={r.locked_at ? Lock : FileText}>
                View
              </Button>
            ),
          ],
        ]}
        onRow={(r) =>
          open(
            "Report version",
            <ReportDetails r={r} c={h.cases.find((x) => x.id == r.case_id)} />,
            true,
          )
        }
      />
    </>
  );
}
export function Settings({ c }: any) {
  const { h, lead, open, mutate } = useApp();
  const users = h.users.filter(
    (u) => u.active && ["Administrator", "Analyst", "Lead"].includes(u.role),
  );
  if (!lead)
    return (
      <Panel title="Case settings">
        <div className="pad">
          <Details
            data={{
              owner: c.owner,
              scope: c.description,
              status: c.status,
              retention: c.retention,
            }}
          />
          <p>Only leads and administrators may edit these settings.</p>
        </div>
      </Panel>
    );
  return (
    <div className="wizard">
      <Head title="Case settings" />
      <Panel title="Retention and preservation">
        <div className="pad stack">
          <div className="spread">
            <p>
              Review due {dt(c.review_due, false)} · {c.retention} days
            </p>
            <Badge>
              {c.hold_reason ? "On hold" : c.overdue ? "Overdue" : "Scheduled"}
            </Badge>
          </div>
          <p>
            {c.hold_reason ||
              "Scheduled maintenance archives overdue cases after active jobs finish. A preservation hold blocks archiving. Evidence is retained."}
          </p>
          <div className="tools">
            {[
              ["extend", "Renew retention"],
              c.hold_reason
                ? ["release", "Release hold"]
                : ["hold", "Place hold"],
            ].map(([action, label]) => (
              <Button
                key={action}
                onClick={() =>
                  open(
                    label,
                    <Form
                      submit="Confirm"
                      onSubmit={(d) =>
                        mutate(
                          cp(c) + "retention",
                          { action, ...d },
                          "Retention updated",
                        )
                      }
                    >
                      <Field
                        label="Reason"
                        name="reason"
                        area
                        maxLength={500}
                      />
                    </Form>,
                  )
                }
              >
                {label}
              </Button>
            ))}
          </div>
        </div>
      </Panel>
      <Panel title="Case lifecycle">
        <div className="pad tools">
          {["Active", "Locked", "Archived"]
            .filter((s) => s != c.status && !(s == "Archived" && c.hold_reason))
            .map((s) => (
              <Button
                key={s}
                onClick={() =>
                  open(
                    "Change status to " + s,
                    <Form
                      submit="Confirm"
                      onSubmit={(d) =>
                        mutate(
                          cp(c) + "settings",
                          { ...d, status: s },
                          "Case updated",
                        )
                      }
                    >
                      <Field label="Reason" area name="reason" />
                    </Form>,
                  )
                }
              >
                {s == "Active"
                  ? "Reopen"
                  : s == "Locked"
                    ? "Lock case"
                    : "Archive"}
              </Button>
            ))}
        </div>
      </Panel>
      {c.status == "Active" && (
        <Panel title="Scope and membership">
          <div className="pad">
            <Form
              cancel={false}
              onSubmit={(d, fd) =>
                mutate(cp(c) + "settings", {
                  ...d,
                  members: fd.getAll("members"),
                })
              }
            >
              <Field label="Case title" name="title" defaultValue={c.title} />
              <Field
                name="description"
                label="Scope"
                area
                optional
                defaultValue={c.description}
              />
              <div className="formgrid">
                <Field
                  label="Investigator"
                  name="owner_id"
                  defaultValue={c.owner_id}
                  options={users}
                />
                <Field
                  name="priority"
                  label="Priority"
                  defaultValue={c.priority}
                  options={["Low", "Medium", "High", "Critical"]}
                />
                <Field
                  name="classification"
                  label="Classification"
                  defaultValue={c.classification}
                />
                <Field
                  label="Retention review (days)"
                  name="retention"
                  type="number"
                  min={1}
                  defaultValue={c.retention}
                />
              </div>
              <h3>Case members</h3>
              {users.map((u) => (
                <Toggle
                  name="members"
                  label={u.name + " · " + u.role}
                  key={u.id}
                  value={u.id}
                  defaultChecked={c.members.includes(u.id)}
                />
              ))}
            </Form>
          </div>
        </Panel>
      )}
    </div>
  );
}
