import { SecuritySettings } from "./security";
import React, { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import { QueryClientProvider, useQuery } from "@tanstack/react-query";
import {
  LayoutDashboard,
  FolderClosed,
  Bell,
  FileBarChart,
  Network,
  Wallet,
  ArrowLeftRight,
  Route,
  Layers,
  History,
  Globe,
  Database,
  Settings,
  PanelLeft,
  ChevronDown,
  ChevronRight,
  FlaskConical,
  ShieldCheck,
  FileText,
  LogOut,
  Menu,
  Search,
  X,
  Check,
  BookOpen,
  Users,
  Activity,
  ArrowUpRight,
  FolderOpen,
  Inbox,
  NotebookPen,
  SquareArrowOutUpRight,
  CircleHelp,
  Shield,
  Landmark,
  ScrollText,
  FileSearch,
  ChartNoAxesCombined,
  Building2,
  Tags,
  SlidersHorizontal,
  Workflow,
} from "lucide-react";
import {
  query,
  api,
  go,
  usePath,
  client,
  Ctx,
  Modal,
  Link,
  Icon,
  Button,
  Avatar,
  Loading,
  ErrorBox,
  Data,
  Field,
  Form,
  Toggle,
  useApp,
  SearchBox,
  short,
  Badge,
  Empty,
  dt,
  title,
} from "./ui";
import { Dashboard, Cases, NewCase } from "./dashboard";
import { CasePage, Findings, Reports } from "./case";
import { Administration, Evaluation } from "./admin";
import "@fontsource-variable/inter/index.css";
import "./styles.css";

const workspace: any = [
  ["dashboard", "Dashboard", LayoutDashboard],
  ["cases", "Cases", FolderClosed],
  ["findings", "Alerts", Bell],
  ["reports", "Reports", FileBarChart],
];
const tools: any = [
  ["graph", "Transaction graph", Network],
  ["transactions", "Transactions", ArrowLeftRight],
  ["addresses", "Addresses", Wallet],
  ["clusters", "Clusters", Layers],
  ["traces", "Fund tracing", Route],
  ["timeline", "Timeline", History],
];
const intel: any = [
  ["osint", "OSINT", Globe],
  ["evidence", "Evidence", Database],
  ["notes", "Notes", NotebookPen],
];
const caseNav: any = [
  ["overview", "Case overview", FolderOpen],
  ["intake", "Intake", Inbox],
  ["attribution", "Attribution", FileSearch],
  ["findings", "Findings", ShieldCheck],
  ["reports", "Case reports", FileText],
  ["settings", "Case settings", Settings],
];
const adminNav: any = [
  ["organization", "Organization", Building2],
  ["users", "Users & roles", Users],
  ["providers", "Providers", Database],
  ["labels", "Entity labels", Tags],
  ["risk-models", "Risk models", SlidersHorizontal],
  ["analysis-rules", "Analysis rules", Workflow],
  ["audit-log", "Audit log", ScrollText],
  ["system-health", "System health", Activity],
];
const Brand = () => (
  <span className="brand">
    <img src="/mark.svg" alt="" />
    CryptoForensics
  </span>
);
function Auth({ path, session }: any) {
  const [result, set] = useState<any>(),
    [role, change] = useState("Administrator");
  const p = path.split("/")[1],
    invite = p == "invite",
    reset = p == "reset-password",
    forgot = p == "forgot-password";
  const sign = async (k: string, d: any) => {
    const r = await api("session/" + k, d);
    if (k == "forgot") return set(r);
    client.clear();
    location.href = "/app/dashboard";
  };
  return (
    <div className="auth">
      <div className="authShell">
        <div className="hero">
          <Link to="/welcome">
            <Brand />
          </Link>
          <div>
            <ShieldCheck size={38} />
            <h1>
              Follow the funds.
              <br />
              Preserve the evidence.
            </h1>
            <p>
              A Bitcoin investigation workspace for authorized forensic teams.
              Trace payments, document observations and review the evidence
              behind every finding.
            </p>
          </div>
          <div className="tools">
            <Link to="/terms">Terms of use</Link> ·{" "}
            <Link to="/privacy">Privacy</Link>
          </div>
        </div>
        <div className="authForm stack">
          {["terms", "privacy", "welcome", ""].includes(p) ? (
            <>
              <h1>
                {p == "terms"
                  ? "Authorized use"
                  : p == "privacy"
                    ? "Data handling"
                    : "Investigate Bitcoin payments"}
              </h1>
              <p>
                {p == "terms"
                  ? "Use only on lawfully obtained evidence within your authority. Independently verify all findings. Access, review and exports are logged. Do not submit private keys, secrets or unauthorized personal data."
                  : p == "privacy"
                    ? "Case evidence and source records are stored in the investigation workspace. Retention follows organization policy. Live providers receive the public addresses and transaction IDs you submit. The demo is shared across role logins. Only use fictional evidence in demo mode."
                    : "Collect transaction evidence, trace unspent outputs and review candidate clusters. Export a versioned record with citations, decisions and hashes."}
              </p>
              <p>
                Risk scores and clustering are probabilistic. They cannot
                identify a person. Cross-chain and privacy-coin tracing are
                unsupported.
              </p>
              <Link className="btn primary" to="/login">
                Sign in
              </Link>
            </>
          ) : (
            <>
              <h1>
                {invite
                  ? "Accept invitation"
                  : reset
                    ? "Reset password"
                    : forgot
                      ? "Forgot password"
                      : "Sign in"}
              </h1>
              <Form
                cancel={false}
                submit={
                  forgot
                    ? "Request reset"
                    : invite
                      ? "Join organization"
                      : reset
                        ? "Set password"
                        : "Sign in"
                }
                onSubmit={(d) =>
                  sign(
                    invite
                      ? "invite"
                      : reset
                        ? "reset"
                        : forgot
                          ? "forgot"
                          : "login",
                    { ...d, token: path.split("/")[2] },
                  )
                }
              >
                {invite && <Field label="Name" name="name" />}
                {!reset && !invite && (
                  <Field label="Email address" type="email" name="email" />
                )}
                {!forgot && (
                  <Field
                    label={
                      reset || invite
                        ? "New password (12+ characters)"
                        : "Password"
                    }
                    type="password"
                    name="password"
                    minLength={reset || invite ? 12 : 1}
                  />
                )}
                {(p == "login" || reset) && (
                  <Field
                    optional
                    label="Authenticator code if enabled"
                    inputMode="numeric"
                    autoComplete="one-time-code"
                    name="otp"
                    pattern="[0-9]{6}"
                  />
                )}
                {p == "login" && (
                  <div className="spread">
                    <Toggle label="Remember me" name="remember" />
                    <Link to="/forgot-password">Forgot password?</Link>
                  </div>
                )}
              </Form>
              {result && (
                <div className="notice">
                  {result.message}{" "}
                  {result.path && (
                    <Link to={result.path}>Open demo reset link</Link>
                  )}
                </div>
              )}
              {session.demo && p == "login" ? (
                <div className="demoLogin stack">
                  <Field
                    label="Demo role"
                    options={session.roles}
                    value={role}
                    onChange={(e) => change(e.target.value)}
                  />
                  <Button
                    icon={FlaskConical}
                    onClick={() => sign("demo", { role })}
                  >
                    Enter demo workspace
                  </Button>
                </div>
              ) : (
                <Link to="/login">Back to sign in</Link>
              )}
            </>
          )}
        </div>
      </div>
    </div>
  );
}
function Finder({ h, c }: any) {
  const [q, set] = useState("");
  const data = useQuery({ ...query("cases/" + c?.id), enabled: !!c });
  const results = [
    ...h.cases.map((x) => [
      x.title,
      x.number,
      "/app/cases/" + x.id,
      FolderClosed,
    ]),
    ...h.reports.map((x) => [
      x.title,
      "Report v" + x.version,
      "/app/cases/" + x.case_id + "/reports",
      FileText,
    ]),
    ...(data.data?.wallets || []).map((x) => [
      x.address,
      "Address",
      "/app/cases/" + c.id + "/addresses/" + x.address,
      Wallet,
    ]),
    ...(data.data?.txs || []).map((x) => [
      x.txid,
      "Transaction",
      "/app/cases/" + c.id + "/transactions/" + x.txid,
      ArrowLeftRight,
    ]),
  ];
  const matches = results
    .filter(([a, b]) => (a + " " + b).toLowerCase().includes(q.toLowerCase()))
    .slice(0, 16);
  return (
    <div className="stack">
      <SearchBox
        autoFocus
        placeholder="Search cases, addresses, transactions…"
        value={q}
        onChange={set}
        onKeyDown={(e) => e.key == "Enter" && matches[0] && go(matches[0][2])}
      />
      <small>
        Cases and reports across the workspace · Bitcoin records in {c?.number}
      </small>
      <div className="menuList">
        {matches.map(([a, b, to, I], i) => (
          <Link key={i} to={to}>
            <I size={17} />
            <span>{short(a, 32)}</span>
            <small>{b}</small>
          </Link>
        ))}
        {!matches.length && <Empty text="No matches" />}
      </div>
    </div>
  );
}
function Shell({ h, path }: any) {
  const [collapsed, collapse] = useState(false),
    [mobile, mobileSet] = useState(false),
    [menu, setMenu] = useState(""),
    [modal, setModal] = useState<any>(),
    [toast, msg] = useState(""),
    [active, choose] = useState(localStorage.cfActive);
  const [, , page, id, tab = "overview", detail] = path
    .split("?")[0]
    .split("/");
  const isCase = page == "cases" && id && id != "new";
  const c =
      h.cases.find((c) => c.id == Number(isCase ? id : active)) || h.cases[0],
    base = "/app/cases/" + c?.id;
  const me = h.user,
    admin = me.role == "Administrator",
    lead = admin || me.role == "Lead",
    auditor = me.role == "Auditor";
  const close = () => setModal(undefined),
    open = (title: string, body: any, wide = false) => {
      setMenu("");
      setModal({ title, body, wide });
    };
  const refresh = async () => {
    await client.invalidateQueries();
  };
  const notify = (t: string) => {
    msg(t);
    setTimeout(() => msg((cur) => (cur === t ? "" : cur)), 4500);
  };
  const mutate = async (url: string, body = {}, message = "Saved") => {
    const out = await api(url, body);
    await refresh();
    close();
    if (message) notify(message);
    return out;
  };
  const act = async (...args: Parameters<typeof mutate>) => {
    try {
      return await mutate(...args);
    } catch (e: any) {
      notify(e.message);
    }
  };
  const find = () => open("Search workspace", <Finder h={h} c={c} />, true);
  const alerts = h.findings.filter(
    (f) =>
      f.status == "Requires review" &&
      f.info.score >= 65 &&
      h.cases.find((c) => c.id === f.case_id)?.status == "Active",
  );
  useEffect(() => {
    close();
    setMenu("");
    mobileSet(false);
    if (isCase) {
      localStorage.cfActive = id;
      choose(id);
    }
  }, [path]);
  useEffect(() => {
    const f = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key == "k") {
        e.preventDefault();
        find();
      }
      if (e.key == "Escape") {
        setMenu("");
        mobileSet(false);
      }
    };
    window.addEventListener("keydown", f);
    return () => window.removeEventListener("keydown", f);
  });
  const nav = (items: any, prefix = "/app/", current = page) =>
    items.map(([to, label, I]) => (
      <Link
        key={to}
        title={label}
        to={prefix + to}
        className={current == to ? "selected" : ""}
      >
        <I />
        <span>{label}</span>
        {label == "Alerts" && alerts.length > 0 && <b>{alerts.length}</b>}
      </Link>
    ));
  const navTitle = isCase
    ? c?.number
    : page == "admin"
      ? "Administration"
      : workspace.find((x) => x[0] == page)?.[1] || "Evaluation";
  const logout = async () => {
    await api("session/logout", {});
    client.clear();
    location.href = "/login";
  };
  const adminTarget = admin
    ? "/app/admin/organization"
    : "/app/admin/audit-log";
  return (
    <Ctx.Provider
      value={{
        h,
        c,
        base,
        me,
        admin,
        lead,
        auditor,
        alerts,
        open,
        close,
        toast: notify,
        refresh,
        act,
        mutate,
        choose: (v) => {
          localStorage.cfActive = v;
          choose(v);
        },
      }}
    >
      <div
        className={
          "shell " +
          (collapsed ? "collapsed " : "") +
          (mobile ? "mobileOpen" : "")
        }
      >
        {mobile && <div className="scrim" onClick={() => mobileSet(false)} />}
        <aside>
          <Link to="/app/dashboard">
            <Brand />
          </Link>
          <nav>
            {nav(workspace, "/app/", isCase ? "" : page)}
            {page == "admin" ? (
              <>
                <div className="group">Administration</div>
                {nav(
                  admin ? adminNav : adminNav.slice(6, 7),
                  "/app/admin/",
                  id,
                )}
              </>
            ) : (
              c && (
                <>
                  <div className="group">Investigation</div>
                  {nav(tools, base + "/", isCase ? tab : "")}
                  <div className="group">Intelligence</div>
                  {nav(intel, base + "/", isCase ? tab : "")}
                </>
              )
            )}
          </nav>
          <div className="navBottom">
            {h.evaluation && !auditor && (
              <Link
                title="Evaluation"
                className={page == "evaluation" ? "selected" : ""}
                to="/app/evaluation"
              >
                <FlaskConical />
                <span>Evaluation</span>
              </Link>
            )}
            {(admin || auditor) && (
              <Link
                title="Administration"
                className={page == "admin" ? "selected" : ""}
                to={adminTarget}
              >
                <Settings />
                <span>{admin ? "Administration" : "Audit log"}</span>
              </Link>
            )}
            <button
              onClick={() => open("Investigation guide", <Guide />)}
              title="Help & methodology"
            >
              <CircleHelp />
              <span>Help & methodology</span>
            </button>
            <div className="unit">
              <div className="orgIcon">
                <Building2 size={18} />
              </div>
              <div>
                <strong>{h.org.name}</strong>
                <small>{h.org.jurisdiction}</small>
              </div>
            </div>
          </div>
        </aside>
        <div className="right">
          <header>
            <Icon
              icon={PanelLeft}
              label="Toggle sidebar"
              onClick={() =>
                window.innerWidth < 921
                  ? mobileSet(!mobile)
                  : collapse(!collapsed)
              }
            />
            <div className="crumb">
              <span>Workspace</span>
              <ChevronRight size={14} />
              <b>{navTitle}</b>
            </div>
            <button className="globalSearch" onClick={find}>
              <Search size={17} />
              <span>Search cases, addresses, transactions…</span>
              <kbd>⌘ K</kbd>
            </button>
            <div className="topTools">
              {h.demo && (
                <button
                  className="demo"
                  onClick={() =>
                    open(
                      "Demo workspace",
                      <div className="stack">
                        <p>
                          Seeded cases use fictional Bitcoin transactions and
                          synthetic labels. Never use real case material in this
                          shared demo. Public provider cases are marked
                          separately.
                        </p>
                        <Button onClick={logout}>Switch demo role</Button>
                      </div>,
                    )
                  }
                >
                  <FlaskConical size={15} />
                  Demo data
                </button>
              )}
              <button
                className="icon bell"
                aria-label="Notifications"
                onClick={() => setMenu(menu == "bell" ? "" : "bell")}
              >
                <Bell size={19} />
                {alerts.length > 0 && <i />}
              </button>
              <button
                className="profile"
                onClick={() => setMenu(menu == "user" ? "" : "user")}
              >
                <Avatar name={me.name} />
                <div>
                  <b>{me.name}</b>
                  <small>{me.role}</small>
                </div>
                <ChevronDown size={15} />
              </button>
            </div>
            {menu && (
              <>
                <div className="menubg" onClick={() => setMenu("")} />
                <div className="popover menuList">
                  {menu == "user" ? (
                    <>
                      <div className="pophead">
                        <strong>{me.name}</strong>
                        <small>{me.email}</small>
                      </div>
                      {admin && (
                        <Link to={adminTarget}>
                          <Settings size={16} />
                          Organization settings
                        </Link>
                      )}
                      <Link to="/welcome">
                        <BookOpen size={16} />
                        About CryptoForensics
                      </Link>
                      <button
                        onClick={() =>
                          open(
                            "Account security",
                            <SecuritySettings
                              user={me}
                              required={h.mfa_required}
                              demo={h.demo}
                            />,
                          )
                        }
                      >
                        <ShieldCheck size={16} />
                        Account security
                      </button>
                      <button onClick={logout}>
                        <LogOut size={16} />
                        Sign out
                      </button>
                    </>
                  ) : (
                    <>
                      <div className="pophead">
                        <b>Priority alerts</b>
                      </div>
                      {alerts.slice(0, 5).map((a) => (
                        <Link
                          key={a.id}
                          to={"/app/cases/" + a.case_id + "/findings/" + a.id}
                        >
                          <Bell size={16} />
                          {a.title}
                        </Link>
                      ))}
                      <Link to="/app/findings">View all alerts</Link>
                    </>
                  )}
                </div>
              </>
            )}
          </header>
          <main key={path}>
            {page == "dashboard" ? (
              <Dashboard />
            ) : page == "cases" ? (
              !id ? (
                <Cases />
              ) : id == "new" ? (
                lead ? (
                  <NewCase />
                ) : (
                  <Empty text="Lead investigator access required" />
                )
              ) : h.cases.some((x) => x.id == Number(id)) ? (
                <>
                  <div className="casebar">
                    <div className="tools">
                      <FolderOpen size={18} />
                      <select
                        aria-label="Current case"
                        value={id}
                        onChange={(e) =>
                          go("/app/cases/" + e.target.value + "/" + tab)
                        }
                      >
                        {h.cases.map((o) => (
                          <option key={o.id} value={o.id}>
                            {o.number} · {o.title}
                          </option>
                        ))}
                      </select>
                      <Badge>{c.status}</Badge>
                      <Badge>{c.provider}</Badge>
                      {c.hold_reason ? (
                        <Badge>On hold</Badge>
                      ) : c.overdue ? (
                        <Badge>Review due</Badge>
                      ) : null}
                    </div>
                    <div className="caseTabs">
                      {caseNav.map(([t, n, I]) => (
                        <Link
                          key={t}
                          className={tab == t ? "on" : ""}
                          to={base + "/" + t}
                        >
                          {n.replace("Case ", "")}
                        </Link>
                      ))}
                    </div>
                  </div>
                  <Data
                    path={"cases/" + id}
                    ms={
                      h.jobs.some(
                        (j) =>
                          j.case_id == id &&
                          ["Running", "Queued"].includes(j.status),
                      ) || tab == "traces"
                        ? 2500
                        : false
                    }
                  >
                    {(d) => <CasePage c={d} tab={tab} detail={detail} />}
                  </Data>
                </>
              ) : (
                <Empty text="Case not found or access denied" />
              )
            ) : page == "findings" ? (
              <Findings />
            ) : page == "reports" ? (
              <Reports />
            ) : page == "admin" ? (
              <Administration page={id} />
            ) : page == "evaluation" ? (
              <Evaluation />
            ) : (
              <Empty text="Page not found">
                <Link to="/app/dashboard">Return to dashboard</Link>
              </Empty>
            )}
          </main>
        </div>
        {modal && (
          <Modal
            key={modal.title}
            title={modal.title}
            wide={modal.wide}
            onClose={close}
          >
            {modal.body}
          </Modal>
        )}
        {toast && (
          <div className="toast" role="status">
            {toast}
            <Icon label="Dismiss" icon={X} onClick={() => msg("")} />
          </div>
        )}
      </div>
    </Ctx.Provider>
  );
}
function Guide() {
  return (
    <div className="stack">
      <h3>Start with an authorized case</h3>
      <p>
        Create a case with the synthetic provider, an import, or a public
        Bitcoin source. Adding live identifiers sends them to that provider.
      </p>
      <h3>Explore and review</h3>
      <p>
        Follow the arrows in Transaction graph. Fund tracing follows actual
        previous outputs in the case snapshot. Inspect Alerts to see risk
        components and false-positive conditions. Record decisions with
        supporting reasons.
      </p>
      <h3>Preserve findings</h3>
      <p>
        Verify evidence, prepare a report, then ask a different reviewer to
        approve it. Clusters and labels cannot prove identity. Other chains are
        unsupported. All dates use UTC.
      </p>
      <Link to="/privacy">Privacy and authorized use</Link>
    </div>
  );
}
function App() {
  const path = usePath(),
    session = useQuery(query("session"));
  const app = path.startsWith("/app"),
    u = session.data?.user;
  const home = useQuery({
    ...query("workspace"),
    enabled: app && !!u && !u.enrollment_required,
    refetchInterval: (q) =>
      q.state.data?.jobs?.some((j) => ["Running", "Queued"].includes(j.status))
        ? 1800
        : 60000,
  });
  const [err, error] = useState("");
  useEffect(() => {
    if (!session.data) return;
    if (path == "/" && session.data.start && session.data.demo && !u) {
      api("session/demo", {})
        .then(() => session.refetch())
        .then(() => go("/app/dashboard"))
        .catch((e) => error(e.message));
    } else if ((path == "/" || path == "/app" || path == "/login") && u)
      go("/app/dashboard");
    else if (app && !u) go("/login");
  }, [session.data, path]);
  if (u?.enrollment_required)
    return (
      <div className="auth">
        <section className="panel pad wizard">
          <h1>Account security</h1>
          <SecuritySettings user={u} required demo={session.data.demo} />
        </section>
      </div>
    );
  if (err || session.error || (app && home.error))
    return (
      <ErrorBox
        error={err || session.error || home.error}
        retry={() => location.reload()}
      />
    );
  if (
    session.isPending ||
    (app && !home.data) ||
    (path == "/" && (session.data?.start || u))
  )
    return <Loading />;
  if (!app) return <Auth path={path} session={session.data} />;
  return <Shell h={home.data} path={path} />;
}
createRoot(document.getElementById("root")!).render(
  <QueryClientProvider client={client}>
    <App />
  </QueryClientProvider>,
);
