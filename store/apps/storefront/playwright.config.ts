import { defineConfig, devices } from "@playwright/test"

/**
 * Assumes the storefront is already running. Start the backend and
 * `pnpm storefront:dev` before `pnpm test:e2e`.
 */
export default defineConfig({
  testDir: "./e2e",
  timeout: 120_000,
  expect: { timeout: 30_000 },
  fullyParallel: false,
  workers: 1,
  retries: 0,
  reporter: "list",
  use: {
    baseURL: "http://localhost:8000",
    navigationTimeout: 60_000,
    actionTimeout: 15_000,
    trace: "off",
    video: "off",
    screenshot: "off",
  },
  projects: [
    {
      name: "chromium",
      use: { ...devices["Desktop Chrome"] },
    },
  ],
})
