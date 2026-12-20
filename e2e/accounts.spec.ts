import { test, expect } from "@playwright/test";
test("inspect a custodian credit and review it independently without disclosing it in the case", async ({
  page: p,
}, info) => {
  const btn = (name: string) => p.getByRole("button", { name, exact: true });
  const login = async (role: string) => {
    await p.goto("/login");
    await p.getByLabel("Demo role", { exact: true }).selectOption(role);
    await btn("Enter demo workspace").click();
    await expect(p.locator("main h1")).toHaveText("Investigation overview");
  };
  const errors: string[] = [];
  p.on("pageerror", (error) => errors.push(error.message));
  await login("Administrator");
  await btn("New case").click();
  await p.getByLabel("Case title", { exact: true }).fill("Custodian review");
  await p
    .getByLabel("Case number", { exact: true })
    .fill("CREDIT-" + Date.now());
  await btn("Continue").click();
  await btn("Use sample address").click();
  await btn("Create case").click();
  await expect(p.locator(".badge.completed").first()).toBeVisible();
  await p.locator(".caseTabs").getByText("Attribution").click();
  const url = p.url();
  await btn("Add training record").click();
  await p
    .getByLabel("Confirmed output", { exact: true })
    .selectOption({ index: 1 });
  await btn("Add fictional record").click();
  await expect(p.getByText("Awaiting review", { exact: true })).toBeVisible();
  await btn("Inspect record").click();
  await expect(p.getByText(/different reviewer must assess/)).toBeVisible();
  await expect(btn("Record link decision")).toHaveCount(0);
  await p.keyboard.press("Escape");
  await p.locator("aside").getByText("Fund tracing", { exact: true }).click();
  await btn("Trace funds").click();
  await btn("Start trace").click();
  await expect(p.locator(".badge.completed")).toHaveCount(2);
  await btn("View paths").click();
  await expect(
    p.locator("dialog tbody a").filter({ hasText: "Awaiting review" }),
  ).toHaveCount(1);
  await p.keyboard.press("Escape");
  await p.locator(".profile").click();
  await btn("Sign out").click();
  await expect(p.locator(".authForm h1")).toHaveText("Sign in");
  await login("Reviewer");
  await p.goto(url);
  await btn("Inspect record").click();
  await expect(p.getByText(/Avery Example/)).toHaveCount(0);
  await btn("View account details").click();
  await expect(p.getByText(/Avery Example/)).toBeVisible();
  await btn("Hide details").click();
  await expect(p.getByText(/Avery Example/)).toHaveCount(0);
  await p.getByLabel("Account link", { exact: true }).selectOption("Supported");
  await btn("Record link decision").click();
  await expect(p.locator(".accountPanel .badge")).toHaveText("Supported");
  await expect(p.getByText(/Avery Example/)).toHaveCount(0);
  await p.screenshot({ path: info.outputPath("attribution.png") });
  await p.setViewportSize({ width: 390, height: 844 });
  expect(
    await p.evaluate(
      () => document.documentElement.scrollWidth <= window.innerWidth,
    ),
  ).toBe(true);
  await btn("Inspect record").click();
  await expect(p.getByText("Review history", { exact: true })).toBeVisible();
  expect(errors).toEqual([]);
});
