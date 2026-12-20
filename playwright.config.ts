import { defineConfig } from "@playwright/test";
export default defineConfig({
  testDir: "e2e",
  workers: 1,
  timeout: 600000,
  expect: { timeout: 75000 },
  use: {
    actionTimeout: 75000,
    navigationTimeout: 90000,
    baseURL: process.env.TEST_URL || "http://127.0.0.1:3012",
    launchOptions: {
      executablePath: process.env.CHROMIUM_PATH || "/usr/bin/chromium",
    },
    viewport: { width: 1440, height: 960 },
    acceptDownloads: true,
  },
});
