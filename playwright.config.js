import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
  testDir: './tests/e2e',
  fullyParallel: false,
  workers: 1,
  timeout: 60000,
  expect: { timeout: 15000 },
  reporter: [['list'], ['json', { outputFile: 'qa-results/e2e.json' }], ['html', { open: 'never' }]],
  use: { baseURL: 'http://127.0.0.1:18080', actionTimeout: 15000, trace: 'retain-on-failure', screenshot: 'only-on-failure' },
  projects: [
    { name: 'desktop', use: { ...devices['Desktop Chrome'], viewport: { width: 1280, height: 900 } } },
    { name: 'mobile', use: { ...devices['Pixel 7'] } },
  ],
  webServer: [
    { command: 'node scripts/qa-api-server.mjs', url: 'http://127.0.0.1:18000/up', reuseExistingServer: false, timeout: 120000 },
    { command: 'node scripts/qa-web-server.mjs', url: 'http://127.0.0.1:18080', reuseExistingServer: false },
  ],
});
