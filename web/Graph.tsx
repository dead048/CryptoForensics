import React, { useMemo, useState, useRef } from "react";
import {
  Wallet,
  Landmark,
  GitFork,
  Layers,
  ArrowLeftRight,
  Plus,
  Minus,
  Maximize,
  Scan,
  ShieldAlert,
  Bitcoin,
  Download,
  Search,
  ChevronRight,
  List,
  Network,
  Focus,
  SlidersHorizontal,
  X,
  Expand,
} from "lucide-react";
import {
  api,
  useApp,
  Button,
  Panel,
  Table,
  Head,
  Select,
  Icon,
  Link,
  Details,
  Identifier,
  Empty,
  Field,
  Toggle,
  save,
  dump,
  dt,
  btc,
  short,
  SearchBox,
} from "./ui";

const kinds = {
  seed: ["Seed", "#F59E0B", Bitcoin],
  wallet: ["Wallet", "#3578ed", Wallet],
  cluster: ["Cluster", "#8954e9", Layers],
  risk: ["High risk", "#e64a56", ShieldAlert],
  service: ["Exchange", "#0da78a", Landmark],
  tx: ["Transaction", "#5b718f", ArrowLeftRight],
} as const;
const clip = (id: string) =>
  id?.length > 15 ? id.slice(0, 5) + "…" + id.slice(-4) : id;
function relations(c: any, txMode: boolean, filters: any, root: string) {
  const risk = new Set(
    c.findings.filter((f) => f.info.score >= 65).map((f) => f.subject),
  );
  const valid = c.txs.filter(
    (t) =>
      (!filters.date || t.time >= filters.date) &&
      (!filters.risk || risk.has(t.txid)),
  );
  const validIds = new Set(valid.map((t) => t.txid));
  const edges: any[] = (c.script_links || [])
    .filter(
      (e) => validIds.has(e.a) && validIds.has(e.b) && e.value >= filters.min,
    )
    .map((e) => ({ ...e, script: true }));
  for (const t of valid) {
    const ins = [
      ...new Set<string>(t.inputs.map((i) => i.address).filter(Boolean)),
    ];
    if (txMode) {
      for (const i of t.inputs)
        if (i.address && i.value >= filters.min)
          edges.push({
            a: i.address,
            b: t.txid,
            value: i.value,
            tx: t.txid,
            time: t.time,
          });
    }
    for (const o of t.outputs) {
      if (!o.address || o.value < filters.min) continue;
      for (const a of txMode ? [t.txid] : ins)
        edges.push({
          a,
          b: o.address,
          value: o.value,
          tx: t.txid,
          time: t.time,
          many: !txMode && ins.length > 1,
        });
    }
  }
  const seed = root || c.seeds[0] || edges[0]?.a;
  const ids = new Set(edges.flatMap((e) => [e.a, e.b]));
  const start = ids.has(seed)
    ? seed
    : edges.find((e) => e.tx == seed)?.a || edges[0]?.a;
  const columns: string[][] = [];
  const seen = new Set<string>();
  let queue = [start].filter(Boolean);
  for (let d = 0; d <= filters.hops && queue.length; d++) {
    const candidates = queue.filter((a) => !seen.has(a));
    if (filters.small && d == filters.hops)
      candidates.sort(
        (a, b) =>
          Number(
            c.labels.some((l) => l.address == b && l.category == "Exchange"),
          ) -
          Number(
            c.labels.some((l) => l.address == a && l.category == "Exchange"),
          ),
      );
    const set = candidates.slice(
      0,
      filters.small ? (d === filters.hops ? 2 : 3) : 18,
    );
    if (!set.length) break;
    columns.push(set);
    set.forEach((a) => seen.add(a));
    const outgoing = edges.filter((e) => set.includes(e.a)).map((e) => e.b);
    const incoming = edges.filter((e) => set.includes(e.b)).map((e) => e.a);
    queue = [
      ...new Set<string>([...outgoing, ...(filters.small ? [] : incoming)]),
    ].filter((a) => !seen.has(a));
  }
  const w = filters.small ? 800 : Math.max(800, columns.length * 175);
  const h = filters.small
    ? 332
    : Math.max(420, ...columns.map((s) => s.length * 108 + 40));
  const nodes = new Map<string, any>();
  const clusters = c.clusters
    .filter((f) => f.status != "Rejected")
    .flatMap((f) => f.info.members);
  columns.forEach((col, i) =>
    col.forEach((id, j) => {
      const x =
        columns.length == 1
          ? w / 2
          : 74 + (i * (w - 148)) / (columns.length - 1);
      const y =
        h / 2 +
        (j - (col.length - 1) / 2) *
          (filters.small ? (col.length == 2 ? 145 : 103) : 120) -
        10;
      const label = c.labels.find((l) => l.address == id && l.verified);
      const danger =
        label?.category == "Mixer" ||
        c.findings.some(
          (f) =>
            f.info.rule == "mixer" &&
            c.txs
              .find((t) => t.txid == f.subject)
              ?.inputs.some((v) => v.address == id),
        );
      const kind = c.seeds.includes(id)
        ? "seed"
        : id.length == 64
          ? "tx"
          : label?.category == "Exchange"
            ? "service"
            : danger
              ? "risk"
              : clusters.includes(id)
                ? "cluster"
                : "wallet";
      nodes.set(id, {
        id,
        x,
        y,
        kind,
        label: label?.label,
        r: kind == "seed" ? 27 : kind == "service" || kind == "risk" ? 24 : 22,
      });
    }),
  );
  const links = edges.filter(
    (e) => nodes.has(e.a) && nodes.has(e.b) && e.a != e.b,
  );
  if (!filters.small && filters.clusters) {
    for (const edge of c.clusters) {
      const [a, b] = edge.info.members;
      if (nodes.has(a) && nodes.has(b))
        links.push({
          a,
          b,
          tx: edge.subject,
          decision: edge.status,
          confidence: edge.info.confidence,
        });
    }
  }
  return { nodes, links, w, h, edges };
}
export function Flow({ c, small = false }: any) {
  const { open, toast } = useApp();
  const [filters, update] = useState({
    min: 0,
    hops: small ? 4 : 3,
    date: "",
    risk: false,
    small,
    clusters: true,
  });
  const [labels, toggle] = useState(true),
    [table, setTable] = useState(false),
    [tx, setTx] = useState(false),
    [root, setRoot] = useState(
      small ? "" : new URLSearchParams(location.search).get("node") || "",
    ),
    [more, setMore] = useState(false);
  const [picked, pick] = useState<any>(null),
    [term, search] = useState(""),
    [scale, zoom] = useState(1),
    [pan, move] = useState([0, 0]);
  const svg = useRef<SVGSVGElement>(null),
    drag = useRef<any>(null);
  const { nodes, links, w, h, edges } = useMemo(
    () => relations(c, tx, filters, root),
    [c, tx, filters, root],
  );
  const base = "/app/cases/" + c.id;
  function reset() {
    zoom(1);
    move([0, 0]);
  }
  const fit = Math.min(1, 970 / w, 560 / h);
  const width = (small ? 800 : 970) / fit / scale,
    height = (small ? 332 : 560) / fit / scale;
  const vx = (w - width) / 2 - pan[0],
    vy = (h - height) / 2 - pan[1];
  const focus = (id: string) => {
    setRoot(id);
    pick(null);
    reset();
  };
  function inspect(e: any) {
    if (!small) return pick(e);
    open(
      e.tx
        ? "Transfer details"
        : c.txs.some((t) => t.txid === e.id)
          ? "Transaction details"
          : "Address details",
      <Inspector {...{ e, c, base }} />,
    );
  }
  function exportGraph(fmt: string) {
    if (fmt == "json")
      return dump({ nodes: [...nodes.values()], links }, c.number + "-flow");
    const str = new XMLSerializer().serializeToString(svg.current!);
    const blob = new Blob([str], { type: "image/svg+xml;charset=utf-8" });
    if (fmt == "svg") return save(blob, c.number + "-flow.svg");
    const img = new Image(),
      url = URL.createObjectURL(blob);
    img.onload = () => {
      const cv = document.createElement("canvas");
      cv.width = 1940;
      cv.height = 1120;
      const ctx = cv.getContext("2d")!;
      ctx.fillStyle = "white";
      ctx.fillRect(0, 0, 1940, 1120);
      ctx.drawImage(img, 0, 0, 1940, 1120);
      cv.toBlob((b) => b && save(b, c.number + "-flow.png"));
      URL.revokeObjectURL(url);
    };
    img.onerror = () => toast("Could not render graph image");
    img.src = url;
  }
  const iconProps = (data: any) => ({
    role: "button",
    tabIndex: 0,
    style: { cursor: "pointer" },
    onClick: () => inspect(data),
    onKeyDown: (e: any) => {
      if (e.key === "Enter") inspect(data);
    },
  });
  if (!c.txs.length)
    return (
      <Empty text="No transactions collected">
        <Link to={base + "/intake"}>Open intake</Link>
      </Empty>
    );
  return (
    <>
      {!small && (
        <>
          <div className="graphTools tools">
            <form
              className="tools"
              onSubmit={(e) => {
                e.preventDefault();
                const id = edges
                  .flatMap((x) => [x.a, x.b])
                  .find((a) => a.toLowerCase().includes(term.toLowerCase()));
                if (id) focus(id);
                else toast("No matching node in this view");
              }}
            >
              <SearchBox
                value={term}
                onChange={search}
                placeholder="Find node…"
              />
              <Icon icon={Focus} label="Focus node" type="submit" />
            </form>
            <Select
              aria-label="Graph view"
              options={["Addresses", "Transactions"]}
              onChange={(e) => {
                setTx(e.target.value == "Transactions");
                focus("");
              }}
            />
            <Button icon={SlidersHorizontal} onClick={() => setMore(!more)}>
              Filters
            </Button>
            <Button
              icon={table ? Network : List}
              onClick={() => setTable(!table)}
            >
              {table ? "Graph" : "Table"}
            </Button>
            {!table && (
              <Select
                value=""
                aria-label="Export graph"
                options={[{ id: "", name: "Export" }, "SVG", "PNG", "JSON"]}
                onChange={(e) =>
                  e.target.value && exportGraph(e.target.value.toLowerCase())
                }
              />
            )}
          </div>
          {more && (
            <div className="graphTools tools">
              <Field
                label="Minimum sats"
                type="number"
                min="0"
                value={filters.min}
                onChange={(e) => update({ ...filters, min: +e.target.value })}
              />
              <Field
                label="Since"
                type="date"
                value={filters.date}
                onChange={(e) => update({ ...filters, date: e.target.value })}
              />
              <Toggle
                label="High risk"
                checked={filters.risk}
                onChange={() => update({ ...filters, risk: !filters.risk })}
              />
              <Toggle
                label="Labels"
                checked={labels}
                onChange={() => toggle(!labels)}
              />
              <Toggle
                label="Cluster edges"
                checked={filters.clusters}
                onChange={() =>
                  update({ ...filters, clusters: !filters.clusters })
                }
              />
            </div>
          )}
        </>
      )}
      {table ? (
        <Table
          rows={links}
          cols={[
            [null, "From", (e) => short(e.a)],
            [null, "To", (e) => short(e.b)],
            [null, "Output BTC", (e) => e.decision || btc(e.value)],
            [null, "Transaction", (e) => short(e.tx)],
          ]}
          onRow={inspect}
        />
      ) : (
        <div className={"canvas " + (small ? "compact" : "")}>
          {nodes.size ? (
            <svg
              width={small ? 800 : 970}
              height={small ? 332 : 560}
              ref={svg}
              viewBox={[vx, vy, width, height].join(" ")}
              aria-label="Bitcoin transaction flow"
              style={{
                fontFamily: "Inter Variable,Arial,sans-serif",
                touchAction: "none",
              }}
              onPointerDown={(e) => {
                if (e.target === e.currentTarget) {
                  drag.current = [e.clientX, e.clientY, ...pan];
                  e.currentTarget.setPointerCapture(e.pointerId);
                }
              }}
              onPointerUp={() => (drag.current = null)}
              onPointerCancel={() => (drag.current = null)}
              onPointerMove={(e) => {
                if (!drag.current) return;
                const [x, y, px, py] = drag.current;
                const k = Math.max(
                  width / e.currentTarget.clientWidth,
                  height / e.currentTarget.clientHeight,
                );
                move([px + (e.clientX - x) * k, py + (e.clientY - y) * k]);
              }}
            >
              {links.map((e, i) => {
                const s = nodes.get(e.a),
                  t = nodes.get(e.b),
                  dir = s.x < t.x ? 1 : -1;
                const x = s.x + dir * (s.r + 3),
                  y = s.y,
                  xx = t.x - dir * (t.r + 6),
                  yy = t.y;
                const mid = (x + xx) / 2,
                  cy = (y + yy) / 2;
                const path =
                  "M" +
                  x +
                  "," +
                  y +
                  " C" +
                  mid +
                  " " +
                  y +
                  " " +
                  mid +
                  " " +
                  yy +
                  " " +
                  xx +
                  " " +
                  yy;
                const color = e.decision
                  ? e.decision == "Accepted"
                    ? "#0aaa89"
                    : e.decision == "Rejected"
                      ? "#ca475e"
                      : "#8954e9"
                  : picked?.tx === e.tx
                    ? "#2563eb"
                    : "#91a7c5";
                const text = Number((e.value / 1e8).toFixed(2)) + " BTC";
                return (
                  <g
                    key={i}
                    {...iconProps(e)}
                    aria-label={"Transfer " + clip(e.a) + " to " + clip(e.b)}
                  >
                    <path
                      d={path}
                      stroke="transparent"
                      strokeWidth="16"
                      fill="none"
                    />
                    <path
                      d={path}
                      fill="none"
                      stroke={color}
                      strokeWidth={e.value > 500000000 ? 2.6 : 1.8}
                      strokeDasharray={
                        e.decision && e.decision != "Accepted" ? "6 4" : ""
                      }
                    />
                    <path
                      fill={color}
                      d={"M" + xx + " " + yy + " l" + -dir * 9 + " -5 v10z"}
                    />
                    {labels &&
                      (!small || s.x < 300) &&
                      Math.abs(x - xx) > 80 && (
                        <g>
                          <rect
                            x={mid - 34}
                            y={cy - 12}
                            width="68"
                            height="21"
                            fill="#fff"
                            stroke="#dfe6ef"
                            rx="5"
                          />
                          <text
                            x={mid}
                            y={cy + 3}
                            textAnchor="middle"
                            fontSize="11.5"
                            fontWeight="550"
                            fill="#435673"
                          >
                            {e.decision || text}
                          </text>
                        </g>
                      )}
                  </g>
                );
              })}
              {[...nodes.values()].map((n) => {
                const [name, color, I] = kinds[n.kind as keyof typeof kinds];
                return (
                  <g
                    key={n.id}
                    transform={"translate(" + n.x + " " + n.y + ")"}
                    {...iconProps(n)}
                    aria-label={name + " " + n.id}
                  >
                    <title>
                      {n.label || name} · {n.id}
                    </title>
                    <circle
                      r={n.r + 5}
                      fill={color}
                      fillOpacity=".14"
                      stroke={color}
                      strokeWidth={picked?.id == n.id ? 2 : 0.7}
                      strokeOpacity=".48"
                    />
                    <circle
                      r={n.r + 1}
                      fill={color}
                      stroke="white"
                      strokeWidth="2.5"
                    />
                    <I
                      size={n.r * 1.08}
                      x={-n.r * 0.54}
                      y={-n.r * 0.54}
                      color="white"
                      strokeWidth={2.2}
                    />
                    {labels && (
                      <text
                        y={n.r + 22}
                        fontSize="13"
                        fontWeight="550"
                        textAnchor="middle"
                        fill="#374860"
                        stroke="#fbfcff"
                        strokeWidth="4"
                        paintOrder="stroke"
                      >
                        {n.kind == "service" ? n.label : clip(n.id)}
                      </text>
                    )}
                  </g>
                );
              })}
            </svg>
          ) : (
            <Empty text="No transfers match these filters" />
          )}
          <div className="zoom">
            <Icon
              icon={Plus}
              label="Zoom in"
              onClick={() => zoom(Math.min(6, scale * 1.25))}
            />
            <Icon
              icon={Minus}
              label="Zoom out"
              onClick={() => zoom(Math.max(0.4, scale / 1.25))}
            />
            <Icon icon={Scan} label="Fit graph" onClick={reset} />
          </div>
          {!small && (
            <div className="graphDepth tools">
              <Button
                small
                disabled={filters.hops >= 15}
                icon={Plus}
                onClick={() => {
                  update({ ...filters, hops: filters.hops + 1 });
                  reset();
                }}
              >
                Expand one hop
              </Button>
              <Button
                small
                onClick={() => {
                  focus("");
                  update({ ...filters, hops: 3 });
                }}
              >
                Reset
              </Button>
            </div>
          )}
        </div>
      )}
      {!table && (
        <div className="legend">
          {Object.entries(kinds)
            .slice(0, tx || c.script_links?.length ? 6 : 5)
            .map(([id, [name, color]]) => (
              <span key={id}>
                <i style={{ background: color }} />
                {name}
              </span>
            ))}
        </div>
      )}
      {!small && picked && (
        <div className="inspector pad">
          <Icon label="Close details" icon={X} onClick={() => pick(null)} />
          <Inspector c={c} e={picked} base={base} />
          {picked.id && (
            <Button small icon={Focus} onClick={() => focus(picked.id)}>
              Focus here
            </Button>
          )}
        </div>
      )}
    </>
  );
}
function Inspector({ c, e, base }: any) {
  const addr = c.wallets.find((w) => w.address == e.id),
    tx = e.tx || (!addr && e.id),
    t = c.txs.find((t) => t.txid == tx);
  return (
    <div className="stack">
      <h3>{e.label || (tx ? "Transaction" : "Bitcoin address")}</h3>
      <Identifier v={e.id || e.tx} full />
      {tx ? (
        <>
          <Details
            data={{
              date: dt(t.time),
              state: t.state,
              output: e.value != null ? btc(e.value) + " BTC" : "—",
              relationship: e.script
                ? "Matching script and previous output"
                : e.decision || "Observed transfer",
              ...(e.script ? { previous_output: e.a + ":" + e.index } : {}),
              confidence: e.confidence ? e.confidence + "%" : "On-chain record",
              evidence: "#" + t.evidence_item_id,
            }}
          />
          {e.many && (
            <p>
              Multiple inputs. An output value cannot be attributed to a single
              payer.
            </p>
          )}
        </>
      ) : (
        <Details
          data={{
            received: btc(addr.received) + " BTC",
            sent: btc(addr.sent) + " BTC",
            transactions: addr.count,
          }}
        />
      )}
      <Link to={base + (tx ? "/transactions/" + tx : "/addresses/" + e.id)}>
        Open {tx ? "transaction" : "address"} <ChevronRight size={14} />
      </Link>
    </div>
  );
}
export function GraphPage({ c }: any) {
  return (
    <>
      <Head
        title="Transaction graph"
        sub="Select a node or transfer for details. Drag the canvas to pan."
      >
        <Link className="btn" to={"/app/cases/" + c.id + "/traces"}>
          Trace funds
        </Link>
      </Head>
      {c.script_links?.length > 0 && (
        <div className="notice">
          Some outputs have no decoded address. Direct transaction links show
          matching scripts, values and output references. Select a link to
          inspect its output index.
        </div>
      )}
      <Panel className="graphPanel">
        <Flow c={c} />
      </Panel>
      <p className="muted">
        Output amounts can repeat across input connections. Cluster
        relationships are hypotheses. Dashed edges are unresolved or rejected.
        Up to 18 nodes per level. Use search to pivot.
      </p>
    </>
  );
}
