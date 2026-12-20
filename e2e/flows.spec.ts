import { test, expect } from "@playwright/test";
import fs from "node:fs";
test("investigation, independent approval and locked evidence", async ({
  page: p,
}) => {
  const errors: string[] = [];
  p.on("pageerror", (e) => {
    console.log(e.message);
    errors.push(e.message);
  });
  p.on("response", (r) => {
    if (r.status() >= 400) console.log(r.status(), r.url());
  });
  const btn = (name: string) => p.getByRole("button", { name, exact: true });
  const nav = async (name: string) => {
    await p.locator("aside").getByText(name, { exact: true }).click();
  };
  const field = (name: string) => p.getByLabel(name, { exact: true }).first();
  const submit = async (name: string) => {
    await btn(name).click();
    await expect(p.locator("dialog")).toHaveCount(0);
  };
  const number = "QA-" + Date.now();
  const login = async (role: string) => {
    await p.goto("/login");
    await field("Demo role").selectOption(role);
    await btn("Enter demo workspace").click();
    await expect(p.locator("main h1")).toHaveText("Investigation overview");
  };
  const logout = async () => {
    await p.locator(".profile").click();
    await btn("Sign out").click();
    await expect(p.locator(".authForm h1")).toHaveText("Sign in");
  };
  await login("Administrator");
  await btn("New case").click();
  await field("Case title").fill("Browser investigation");
  await field("Case number").fill(number);
  await btn("Continue").click();
  await btn("Use sample address").click();
  await btn("Create case").click();
  await expect(p.locator(".badge.completed").first()).toBeVisible();
  const url = p.url().split("/traces")[0];
  await btn("Run analysis").click();
  await submit("Start analysis");
  await expect(p.locator(".badge.completed")).toHaveCount(2);
  await p.getByText("Inspect graph").click();
  await expect(
    p.locator('svg[aria-label="Bitcoin transaction flow"]'),
  ).toBeVisible();
  await btn("Table").click();
  await expect(p.locator("tbody tr").first()).toBeVisible();
  await nav("Addresses");
  await p.locator("tbody a").first().click();
  await btn("Trace funds").click();
  await submit("Start trace");
  await expect(p.locator(".badge.completed")).toHaveCount(3);
  await btn("View paths").click();
  await expect(p.getByText("Trace paths")).toBeVisible();
  await btn("Save as finding").click();
  await field("Title").fill("Observed payment path");
  await field("Observation and limitations").fill("Review source history.");
  await submit("Save");
  await nav("Clusters");
  await btn("Review").first().click();
  await field("Analyst decision").selectOption("Accepted");
  await field("Reason and supporting evidence").fill(
    "Reviewed contributor history",
  );
  await submit("Record decision");
  await expect(p.locator(".badge.accepted").first()).toBeVisible();
  await nav("OSINT");
  await btn("Add observation").click();
  await field("Title").fill("Public report");
  await field("Source URL").fill("https://example.org/fixture");
  await field("Related address, transaction, edge or finding").fill(
    "Finding #1",
  );
  await field("Quoted observation").fill("Synthetic transaction described");
  await submit("Save observation");
  await nav("Evidence");
  await btn("Add file").click();
  await p.locator("input[type=file]").setInputFiles({
    name: "evidence.txt",
    mimeType: "text/plain",
    buffer: Buffer.from("Evidence"),
  });
  await field("Source and collection context").fill("Case reference");
  await submit("Collect evidence");
  await expect(p.getByText(/evidence.txt/).first()).toBeVisible();
  await p
    .locator(".caseTabs")
    .getByText(/reports/i)
    .click();
  await btn("Create report").click();
  await field("Report title").fill(number + " Review");
  await submit("Create draft");
  await expect(p.getByText(number + " Review")).toBeVisible();
  await logout();
  await login("Reviewer");
  await p.goto(url + "/reports");
  await btn("View").first().click();
  await field("Review decision").selectOption("Approved");
  await field("Review note").fill("Reviewed against collected files");
  await submit("Submit review");
  await p.locator(".badge.approved").click();
  for (const fmt of ["PDF", "JSON", "CSV", "HTML"]) {
    const dl = p.waitForEvent("download", { timeout: 40000 });
    await btn(fmt).click();
    const file = await dl;
    const bytes = fs.readFileSync(await file.path());
    if (fmt == "PDF") expect(bytes.subarray(0, 4).toString()).toBe("%PDF");
    else expect(bytes.toString()).toContain("Public report");
    if (fmt == "JSON")
      expect(JSON.parse(bytes.toString()).seal.length).toBe(64);
  }
  await btn("Close").click();
  await logout();
  await login("Lead");
  await p.goto(url + "/settings");
  await btn("Lock case").click();
  await field("Reason").fill("Review complete");
  await submit("Confirm");
  await logout();
  await login("Auditor");
  await p.goto(url + "/clusters");
  await btn("Review").first().click();
  await expect(btn("Record decision")).toHaveCount(0);
  const endpoint = url.replace("/app/", "/api/v1/") + "/notes";
  const response = await p.evaluate(async (endpoint) => {
    const t = await (await fetch("/api/v1/session")).json();
    return (
      await fetch(endpoint, {
        method: "POST",
        headers: {
          "X-CSRF-Token": t.meta.csrf,
          "Content-Type": "application/json",
        },
        body: '{"body":"denied"}',
      })
    ).status;
  }, endpoint);
  expect(response).toBe(403);
  expect(errors).toEqual([]);
});
test("case and administration routes render", async ({ page: p }) => {
  const failures: string[] = [];
  p.on("pageerror", (e) => failures.push(e.message));
  await p.goto("/");
  await expect(p.locator(".flowpanel svg[aria-label]")).toBeVisible();
  const link = await p
    .getByRole("link", { name: "Transaction graph", exact: true })
    .getAttribute("href");
  const base = link!.replace("/graph", "");
  for (const path of [
    "overview",
    "intake",
    "attribution",
    "transactions",
    "addresses",
    "clusters",
    "traces",
    "findings",
    "osint",
    "notes",
    "timeline",
    "evidence",
    "reports",
    "settings",
    "/app/admin/users",
    "/app/admin/organization",
    "/app/admin/audit-log",
    "/app/admin/labels",
    "/app/admin/providers",
    "/app/admin/risk-models",
    "/app/admin/analysis-rules",
    "/app/admin/system-health",
    "/app/evaluation",
  ]) {
    await p.goto(path.startsWith("/") ? path : base + "/" + path);
    await expect(p.locator("main h1").first()).toBeVisible();
    await expect(p.locator(".loading")).toHaveCount(0);
    await expect(p.locator("[role=alert]")).toHaveCount(0);
  }
  await btnEvaluate();
  async function btnEvaluate() {
    await p.getByRole("button", { name: "Evaluate", exact: true }).click();
    await expect(p.getByText("synthetic-1").first()).toBeVisible();
  }
  expect(failures).toEqual([]);
});
