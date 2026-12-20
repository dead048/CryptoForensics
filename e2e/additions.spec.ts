import { test, expect } from "@playwright/test";
test("screening receipt, retention hold and benchmark comparison", async ({
  page,
}) => {
  await page.goto("/login");
  await page.getByRole("button", { name: "Enter demo workspace" }).click();
  await expect(page.locator("main h1")).toHaveText("Investigation overview");
  await page.goto("/app/cases");
  await page.getByText("Blackridge Logistics", { exact: true }).first().click();
  await expect(page.locator(".caseTabs")).toBeVisible();
  await page.locator(".caseTabs").getByText("Attribution").click();
  await page.getByRole("button", { name: "Screen addresses" }).click();
  await page.getByRole("button", { name: "Run screening" }).click();
  await expect(page.getByText(/1 exact matches across/)).toBeVisible();
  await page.getByRole("button", { name: "Done", exact: true }).click();
  await page
    .locator(".caseTabs")
    .getByText(/settings/i)
    .click();
  for (const action of ["Place hold", "Release hold"]) {
    await page.getByRole("button", { name: action }).click();
    await page.getByLabel("Reason", { exact: true }).fill("Test review");
    await page.getByRole("button", { name: "Confirm" }).click();
    await expect(page.locator("dialog")).toHaveCount(0);
    await expect(
      page.getByRole("button", { name: "Archive", exact: true }),
    ).toHaveCount(action === "Place hold" ? 0 : 1);
  }
  await page.goto("/app/evaluation");
  for (const threshold of [40, 70]) {
    await page
      .getByLabel("Confidence threshold (%)", { exact: true })
      .fill(String(threshold));
    await page.getByRole("button", { name: "Evaluate", exact: true }).click();
    await expect(
      page.locator("tbody tr").first().locator("td").nth(2),
    ).toHaveText(String(threshold));
  }
  const checkboxes = page.getByRole("checkbox", { name: /Compare run/ });
  await checkboxes.first().check();
  await checkboxes.nth(1).check();
  await expect(page.getByText("Same reference dataset")).toBeVisible();
  await page.setViewportSize({ width: 390, height: 844 });
  await expect(page.locator("main h1")).toBeVisible();
  expect(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= window.innerWidth,
    ),
  ).toBe(true);
});
