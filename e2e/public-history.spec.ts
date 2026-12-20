import { test, expect } from "@playwright/test";
// Opt in explicitly. This test sends a well-known public 2009 transaction ID
// and the resulting spend identifiers to Blockstream from an isolated case.
test("public historical transaction through collection, graph and exact script spends", async ({
  page: p,
}) => {
  test.skip(
    process.env.TEST_PUBLIC_BITCOIN !== "true",
    "Requires a public provider connection",
  );
  const btn = (name: string) => p.getByRole("button", { name, exact: true });
  const id = "f4184fc596403b9d638783cf57adfe4c75c605f6356fbc91338530e9831e9e16";
  await p.goto("/login");
  await btn("Enter demo workspace").click();
  await expect(p.locator("main h1")).toHaveText("Investigation overview");
  await btn("New case").click();
  await p
    .getByLabel("Case title", { exact: true })
    .fill("Public historical Bitcoin example");
  await p.getByLabel("Case number", { exact: true }).fill("HIST-" + Date.now());
  await btn("Continue").click();
  await p
    .getByLabel("Bitcoin provider", { exact: true })
    .selectOption("Blockstream");
  await p
    .getByLabel("Bitcoin addresses or transaction IDs", { exact: true })
    .fill(id);
  await btn("Create case").click();
  await expect(p.locator(".badge.completed")).toHaveCount(1);
  await btn("Collect history").click();
  await p.getByLabel("Downstream hops").fill("1");
  await btn("Start collection").click();
  await expect(p.locator(".badge.completed")).toHaveCount(2);
  await btn("Trace funds").click();
  await btn("Start trace").click();
  await expect(p.locator(".badge.completed")).toHaveCount(3);
  await btn("View paths").click();
  await expect(p.getByText("Trace paths", { exact: true })).toBeVisible();
  await expect(
    p.locator("dialog tbody tr").filter({ hasText: "Continues" }),
  ).toHaveCount(2);
  await expect(
    p
      .locator("dialog tbody tr")
      .filter({ has: p.locator("td:first-child", { hasText: "2" }) })
      .first(),
  ).toBeVisible();
  await btn("Close").click();
  await p.getByText("Inspect graph").click();
  await expect(
    p.getByText(/Some outputs have no decoded address/),
  ).toBeVisible();
  await expect(
    p.locator('svg[aria-label="Bitcoin transaction flow"]'),
  ).toBeVisible();
  await btn("Table").click();
  await expect(p.locator("tbody tr")).toHaveCount(2);
  await p.locator("tbody tr").first().click();
  await expect(
    p.getByText("Matching script and previous output"),
  ).toBeVisible();
});
