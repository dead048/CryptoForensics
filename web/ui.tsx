import React, {
  useState,
  useEffect,
  useContext,
  createContext,
  useRef,
} from "react";
import { QueryClient, useQuery } from "@tanstack/react-query";
import {
  X,
  Search,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  Inbox,
  RefreshCw,
  Copy,
  AlertCircle,
  ArrowDownUp,
  Check,
  LoaderCircle,
} from "lucide-react";
export type Row = Record<string, any>;
export const client = new QueryClient({
  defaultOptions: {
    queries: { retry: false, refetchOnWindowFocus: false, staleTime: 5000 },
  },
});
export const Ctx = createContext<any>({});
export const useApp = () => useContext(Ctx);
let csrf = (document.querySelector("[name=csrf-token]") as HTMLMetaElement)
  ?.content;
export async function api(
  path: string,
  body?: any,
  download?: string,
): Promise<any> {
  const headers: any = { Accept: "application/json", "X-CSRF-Token": csrf };
  if (body) {
    headers["Content-Type"] = "application/json";
    headers["Idempotency-Key"] = crypto.randomUUID?.() || String(Date.now());
  }
  const r = await fetch("/api/v1/" + path, {
    headers,
    method: body ? "POST" : "GET",
    body: body ? JSON.stringify(body) : undefined,
  });
  if (r.ok && download) {
    save(await r.blob(), download);
    return r.headers.get("X-File-SHA256");
  }
  let payload: any;
  try {
    payload = await r.json();
  } catch {
    throw Error("Service unavailable. Retry shortly.");
  }
  if (payload.meta?.csrf) csrf = payload.meta.csrf;
  if (!r.ok) throw Error(payload.errors?.[0]?.message || "Request failed");
  if (!body && path.endsWith("?per_page=500") && Array.isArray(payload.data)) {
    const all = payload.data;
    for (let page = 2; all.length < payload.meta.total; page++) {
      const part = await api(path + "&page=" + page);
      if (!part.length) break;
      all.push(...part);
    }
  }
  return payload.data;
}
export const query = (path: string, ms?: number) => ({
  queryKey: [path],
  queryFn: () => api(path),
  refetchInterval: ms,
});
export function go(path: string) {
  history.pushState(null, "", path);
  window.dispatchEvent(new Event("popstate"));
  window.scrollTo(0, 0);
}
export function usePath() {
  const [p, set] = useState(location.pathname + location.search);
  useEffect(() => {
    const f = () => set(location.pathname + location.search);
    window.addEventListener("popstate", f);
    return () => window.removeEventListener("popstate", f);
  }, []);
  return p;
}
export function save(blob: Blob, name: string) {
  let a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}
export function dump(data: any, name: string, fmt = "json") {
  if (fmt == "json")
    return save(
      new Blob([JSON.stringify(data, null, 2)], { type: "application/json" }),
      name + ".json",
    );
  const rows = Array.isArray(data) ? data : [data],
    cols = Object.keys(rows[0] || {});
  const cell = (x: any) => {
    let s = typeof x == "object" ? JSON.stringify(x) : String(x ?? "");
    return (
      '"' + (/^[\s]*[+=@-]/.test(s) ? "'" : "") + s.replaceAll('"', '""') + '"'
    );
  };
  save(
    new Blob(
      [
        [cols, ...rows.map((r) => cols.map((k) => r[k]))]
          .map((r) => r.map(cell).join(","))
          .join("\r\n"),
      ],
      { type: "text/csv" },
    ),
    name + ".csv",
  );
}
export const short = (s: any, n = 6) =>
  !s
    ? "—"
    : String(s).length > n + 6
      ? String(s).slice(0, n) + "…" + String(s).slice(-5)
      : s;
export const dt = (s?: string, time = true) =>
  s
    ? new Date(s).toLocaleString("en-GB", {
        day: "2-digit",
        month: "short",
        year: "numeric",
        ...(time ? { hour: "2-digit", minute: "2-digit" } : {}),
        timeZone: "UTC",
      })
    : "—";
export const today = () => new Date().toISOString().slice(0, 10);
export const btc = (n = 0) =>
  Number(n / 1e8)
    .toFixed(8)
    .replace(/\.?0+$/, "") || "0";
export const title = (s: string) =>
  s.replaceAll(/[-_]/g, " ").replace(/^./, (x) => x.toUpperCase());
export const num = (n: number) => n?.toLocaleString("en-US") ?? "—";
export const initials = (s: string) =>
  s
    ?.split(" ")
    .map((x) => x[0])
    .join("")
    .slice(0, 2);
export function Identifier({ v, full = false }: any) {
  const [ok, set] = useState(false);
  return (
    <span className="id" title={v}>
      <span>{full ? v : short(v, 9)}</span>
      {v && (
        <button
          className="icon tiny"
          type="button"
          aria-label="Copy identifier"
          onClick={async (e) => {
            e.stopPropagation();
            await navigator.clipboard.writeText(v);
            set(true);
            setTimeout(() => set(false), 1200);
          }}
        >
          {ok ? <Check /> : <Copy />}
        </button>
      )}
    </span>
  );
}
export const Avatar = ({ name }: any) => (
  <span className={"avatar av" + (name?.charCodeAt(0) % 4)}>
    {initials(name)}
  </span>
);
export function Badge({ children, dot = false }: any) {
  const t = String(children || "Unknown");
  return (
    <span className={"badge " + t.toLowerCase().split(" ")[0]}>
      {dot && <i />}
      {t}
    </span>
  );
}
export function Button({
  icon: I,
  children,
  primary,
  small,
  className = "",
  ...props
}: any) {
  return (
    <button
      type="button"
      className={
        "btn " + (primary ? "primary " : "") + (small ? "sm " : "") + className
      }
      {...props}
    >
      {I && <I size={16} />}
      {children}
    </button>
  );
}
export function Icon({ icon: I, label, ...props }: any) {
  return (
    <button
      type="button"
      title={label}
      aria-label={label}
      className="icon"
      {...props}
    >
      <I size={18} />
    </button>
  );
}
export function Link({ to, children, className = "", ...props }: any) {
  return (
    <a
      className={className}
      href={to}
      {...props}
      onClick={(e) => {
        if (!e.ctrlKey && !e.metaKey) {
          e.preventDefault();
          e.stopPropagation();
          go(to);
        }
      }}
    >
      {children}
    </a>
  );
}
export function Panel({ title, tools, children, className = "" }: any) {
  return (
    <section className={"panel " + className}>
      {(title || tools) && (
        <div className="panelhead">
          <h2>{title}</h2>
          <div className="tools">{tools}</div>
        </div>
      )}
      {children}
    </section>
  );
}
export function Head({ title, sub, children }: any) {
  return (
    <div className="heading">
      <div>
        <h1>{title}</h1>
        {sub && <p>{sub}</p>}
      </div>
      <div className="tools">{children}</div>
    </div>
  );
}
export function Empty({ text = "No records yet", children }: any) {
  return (
    <div className="empty">
      <Inbox />
      <b>{text}</b>
      {children}
    </div>
  );
}
export const Loading = () => (
  <div className="loading" role="status" aria-label="Loading">
    <i />
    <i />
    <i />
  </div>
);
export const ErrorBox = ({ error, retry }: any) => (
  <div role="alert" className="error">
    <AlertCircle size={17} />
    <span>{String(error.message || error)}</span>
    {retry && (
      <Button icon={RefreshCw} small onClick={retry}>
        Retry
      </Button>
    )}
  </div>
);
export function Data({ path, children, ms }: any) {
  const q = useQuery(query(path, ms));
  return q.isPending ? (
    <Loading />
  ) : q.error ? (
    <ErrorBox error={q.error} retry={() => q.refetch()} />
  ) : (
    children(q.data)
  );
}
export function Modal({ title, children, wide, onClose }: any) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    ref.current?.showModal();
    return () => ref.current?.close();
  }, []);
  return (
    <dialog
      ref={ref}
      className={wide ? "wide" : ""}
      aria-label={title}
      onCancel={onClose}
      onClick={(e) => {
        if (e.target === ref.current) onClose();
      }}
    >
      <div className="modalBody">
        <div className="panelhead">
          <h2>{title}</h2>
          <Icon icon={X} label="Close" onClick={onClose} />
        </div>
        <div className="pad">{children}</div>
      </div>
    </dialog>
  );
}
export function Field({
  label,
  name,
  options,
  area,
  optional,
  hint,
  defaultValue,
  children,
  ...props
}: any) {
  const shared = {
    "aria-label": label,
    name,
    required: !optional,
    defaultValue,
    ...props,
  };
  return (
    <label className="field">
      <span>{label}</span>
      {children ||
        (area ? (
          <textarea {...shared} rows={3} />
        ) : options ? (
          <select {...shared}>
            {options.map((x) => (
              <option key={x.id ?? x} value={x.id ?? x}>
                {x.name ?? x}
              </option>
            ))}
          </select>
        ) : (
          <input {...shared} />
        ))}
      {hint && <small>{hint}</small>}
    </label>
  );
}
export function Toggle({ label, ...props }: any) {
  return (
    <label className="check">
      <input type="checkbox" {...props} />
      {label}
    </label>
  );
}
export function Form({
  children,
  onSubmit,
  submit = "Save",
  cancel = true,
  extra,
  btnDisabled = false,
}: any) {
  const { close } = useApp(),
    [busy, setBusy] = useState(false),
    [error, setError] = useState("");
  return (
    <form
      className="stack"
      onSubmit={async (e) => {
        e.preventDefault();
        if (busy) return;
        setBusy(true);
        setError("");
        try {
          const fd = new FormData(e.currentTarget);
          await onSubmit(Object.fromEntries(fd), fd);
        } catch (err: any) {
          setError(err.message);
        } finally {
          setBusy(false);
        }
      }}
    >
      {children}
      {error && <ErrorBox error={error} />}
      <div className="tools end">
        {extra}
        {cancel && <Button onClick={close}>Cancel</Button>}
        <Button
          type="submit"
          primary
          disabled={busy || btnDisabled}
          icon={busy ? LoaderCircle : null}
        >
          {busy ? "Working…" : submit}
        </Button>
      </div>
    </form>
  );
}
export function Details({ data }: any) {
  return (
    <dl>
      {Object.entries(data).map(([k, v]: any) => (
        <React.Fragment key={k}>
          <dt>{title(k)}</dt>
          <dd>
            {React.isValidElement(v)
              ? v
              : typeof v == "object" && v !== null
                ? JSON.stringify(v)
                : String(v ?? "—")}
          </dd>
        </React.Fragment>
      ))}
    </dl>
  );
}
export function Select({ options, ...props }: any) {
  return (
    <div className="select">
      <select {...props}>
        {options.map((x) => (
          <option key={x.id ?? x} value={x.id ?? x}>
            {x.name ?? x}
          </option>
        ))}
      </select>
      <ChevronDown size={14} />
    </div>
  );
}
export function SearchBox({
  value,
  onChange,
  placeholder = "Search…",
  ...props
}: any) {
  return (
    <div className="searchbox">
      <Search size={16} />
      <input
        type="search"
        aria-label={placeholder}
        placeholder={placeholder}
        value={value}
        onChange={(e) => onChange(e.target.value)}
        {...props}
      />
    </div>
  );
}
export function Table({
  rows = [],
  cols,
  onRow,
  limit = 12,
  empty,
  selected,
}: any) {
  const [page, setPage] = useState(0),
    [sort, order] = useState<any>([]);
  const [key, asc] = sort;
  const sorted = key
    ? [...rows].sort(
        (a, b) =>
          String(a[key] ?? "").localeCompare(String(b[key] ?? ""), undefined, {
            numeric: true,
          }) * (asc ? 1 : -1),
      )
    : rows;
  const max = Math.max(Math.ceil(rows.length / limit) - 1, 0),
    current = Math.min(page, max);
  if (!rows.length) return <Empty text={empty || "No matching records"} />;
  return (
    <>
      <div className="tablewrap">
        <table>
          <thead>
            <tr>
              {cols.map(([k, t], i) => (
                <th key={i}>
                  {k ? (
                    <button
                      className="text"
                      onClick={() => order([k, k === key ? !asc : true])}
                    >
                      {t}
                      <ArrowDownUp size={12} />
                    </button>
                  ) : (
                    t
                  )}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {sorted
              .slice(current * limit, current * limit + limit)
              .map((r, j) => (
                <tr
                  className={
                    (onRow ? "clickable " : "") +
                    (selected?.(r) ? "selected" : "")
                  }
                  key={r.id || j}
                  onClick={() => onRow?.(r)}
                  tabIndex={onRow ? 0 : undefined}
                  onKeyDown={(e) => {
                    if (e.key == "Enter" && e.target == e.currentTarget)
                      onRow?.(r);
                  }}
                >
                  {cols.map(([k, t, render], i) => (
                    <td key={i}>{render ? render(r) : (r[k] ?? "—")}</td>
                  ))}
                </tr>
              ))}
          </tbody>
        </table>
      </div>
      {max > 0 && (
        <div className="pager">
          <span>
            {current * limit + 1}–{Math.min(rows.length, (current + 1) * limit)}{" "}
            of {rows.length}
          </span>
          <Icon
            label="Previous page"
            icon={ChevronLeft}
            disabled={current === 0}
            onClick={() => setPage(current - 1)}
          />
          <Icon
            label="Next page"
            icon={ChevronRight}
            disabled={current === max}
            onClick={() => setPage(current + 1)}
          />
        </div>
      )}
    </>
  );
}
export function FilterTable({
  rows,
  filter,
  tools,
  title,
  children,
  ...props
}: any) {
  const [q, set] = useState(""),
    [f, setF] = useState("All");
  const filtered = rows.filter(
    (r) =>
      (f === "All" || String(r[filter]) == f) &&
      JSON.stringify(r).toLowerCase().includes(q.trim().toLowerCase()),
  );
  return (
    <Panel
      title={title}
      tools={
        <>
          <SearchBox value={q} onChange={set} placeholder="Filter records…" />
          {filter && (
            <Select
              aria-label={"Filter " + filter}
              value={f}
              onChange={(e) => setF(e.target.value)}
              options={["All", ...new Set(rows.map((r) => r[filter]))]}
            />
          )}
          {tools}
        </>
      }
    >
      {children}
      <Table rows={filtered} {...props} />
    </Panel>
  );
}
