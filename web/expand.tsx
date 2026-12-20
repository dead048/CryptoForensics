import React from "react";
import { Database } from "lucide-react";
import { Button, Form, Field, Toggle, go, useApp } from "./ui";
export function Expand({ c, edit }: any) {
  const { h, open, mutate } = useApp();
  if (
    !edit ||
    !["Mempool", "Blockstream"].includes(c.provider) ||
    !c.seeds.length
  )
    return null;
  const alternate = c.provider === "Mempool" ? "Blockstream" : "Mempool";
  const blocked = c.runs.some(
    (r) =>
      ["Expansion", "Ingestion"].includes(r.kind) &&
      ["Queued", "Paused", "Running"].includes(r.status),
  );
  return (
    <Button
      icon={Database}
      disabled={blocked}
      title={
        blocked
          ? "Finish or cancel the open collection first"
          : "Collect history and downstream transactions"
      }
      onClick={() =>
        open(
          "Collect Bitcoin history",
          <Form
            submit="Start collection"
            onSubmit={async (d) => {
              await mutate(
                "cases/" + c.id + "/expand",
                {
                  ...d,
                  history: !!d.history,
                  follow: !!d.follow,
                  fallback: !!d.fallback,
                },
                "Collection queued",
              );
              go("/app/cases/" + c.id + "/traces");
            }}
          >
            <Field
              label="Starting address or transaction"
              name="seed"
              options={c.seeds}
            />
            <Toggle
              label="Retrieve older pages for an address"
              name="history"
              defaultChecked
            />
            <Toggle
              label="Collect subsequent spends automatically"
              name="follow"
              defaultChecked
            />
            <div className="two">
              <Field
                name="hops"
                label="Downstream hops"
                type="number"
                defaultValue={2}
                min={1}
                max={25}
              />
              <Field
                name="minimum"
                label="Minimum output (sats)"
                type="number"
                defaultValue={10000}
                min={0}
              />
            </div>
            <Field
              label="Requests per batch"
              type="number"
              name="batch"
              min={1}
              max={250}
              defaultValue={50}
              hint="The job pauses after each batch. Resume from Fund tracing. The case limit is 2,000 transactions."
            />
            {h.providers.includes(alternate) && (
              <Toggle
                label={"Allow " + alternate + " if " + c.provider + " fails"}
                name="fallback"
              />
            )}
            <div className="notice">
              Selected public providers receive the queried identifiers. The
              evidence register records each source. Review the completed
              collection before tracing.
            </div>
          </Form>,
        )
      }
    >
      Collect history
    </Button>
  );
}
