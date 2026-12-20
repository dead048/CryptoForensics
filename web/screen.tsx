import React, { useState } from "react";
import { ScanSearch } from "lucide-react";
import { useApp, Form, Field, Button, api, Details, Link } from "./ui";
export function ScreenButton({ c, edit }: any) {
  const { open } = useApp();
  return edit ? (
    <Button
      icon={ScanSearch}
      disabled={!c.wallets.length}
      onClick={() => open("Screen case addresses", <Screen c={c} />)}
    >
      Screen addresses
    </Button>
  ) : null;
}
function Screen({ c }: any) {
  const { refresh, close } = useApp();
  const [source, set] = useState(c.provider === "Demo" ? "Fixture" : "OFAC");
  const [result, show] = useState<any>();
  const [file, choose] = useState<File>();
  if (result)
    return (
      <div className="stack">
        <div className="notice">
          {result.matches} exact matches across {result.checked} case addresses.{" "}
          {result.added} new observations require review. A missing match gives
          no assurance of safety.
        </div>
        <Details
          data={{
            source: result.source,
            source_digest: result.hash,
            ...(result.source_hashes
              ? {
                  main_list_sha256: Object.values(result.source_hashes)[0],
                  supplement_sha256: Object.values(result.source_hashes)[1],
                }
              : {}),
            indicator_count: result.indicators,
            invalid_entries_excluded: result.skipped,
            retrieved: result.retrieved,
            evidence: result.evidence,
          }}
        />
        <div className="tools">
          <Link to={"/app/cases/" + c.id + "/osint"} onClick={close}>
            Source register
          </Link>
          <Button primary onClick={close}>
            Done
          </Button>
        </div>
      </div>
    );
  return (
    <Form
      submit="Run screening"
      onSubmit={async () => {
        if (file && source === "CSV" && file.size > 2097152)
          throw Error("File exceeds 2 MiB");
        const result = await api("cases/" + c.id + "/correlate", {
          source,
          ...(source === "CSV"
            ? { name: file?.name, content: await file?.text() }
            : {}),
        });
        show(result);
        await refresh();
      }}
    >
      <Field
        label="Reference source"
        name="source"
        value={source}
        onChange={(e) => set(e.target.value)}
        options={[
          ...(c.provider === "Demo"
            ? [{ id: "Fixture", name: "Fictional bulletin · training only" }]
            : []),
          { id: "OFAC", name: "US Treasury · OFAC SDN list (XBT)" },
          { id: "CSV", name: "Authorized list · CSV" },
        ]}
      />
      {source === "CSV" ? (
        <Field
          label="Address list"
          type="file"
          accept=".csv"
          onChange={(e) => choose(e.target.files?.[0])}
          hint="Use columns address, entity, reference and url. Each row needs an HTTPS source. Up to 5,000 rows."
        />
      ) : source === "Fixture" ? (
        <p>
          This exercise includes a fictional reference to the case seed to
          demonstrate the review process.
        </p>
      ) : (
        <p>
          The server checks explicit Bitcoin references in the main SDN list and
          supplemental comments from the same publication. Files are cached for
          one hour. No case identifiers go to Treasury. Other lists are outside
          this check.
        </p>
      )}
      <div className="notice">
        This records a screening receipt and adds exact matches to OSINT for
        review. Run analysis again to include new observations in scoring.
      </div>
    </Form>
  );
}
