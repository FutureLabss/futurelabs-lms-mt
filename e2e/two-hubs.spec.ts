// One person, two hubs, two tabs: each tab reads only the hub of its own host,
// at the same time, and neither tab's hub leaks into the other after reloads.
import { test, expect, type Page } from '@playwright/test';
import { E2E, HUB_A, HUB_B } from './global-setup';

async function signIn(page: Page, origin: string) {
  await page.goto(`${origin}/login`);
  await page.fill('input[name="email"]', E2E.both.email);
  await page.fill('input[name="password"]', E2E.both.password);
  await page.click('button[type="submit"]');
  await page.waitForURL(/\/admin/);
}

async function expectOnlyProgramme(page: Page, mine: string, theirs: string) {
  await page.goto(new URL('/admin/programs', page.url()).toString());
  await expect(page.getByText(mine)).toBeVisible({ timeout: 15000 });
  await expect(page.getByText(theirs)).toHaveCount(0);
}

test('one person in two hubs sees each hub only in its own tab', async ({ browser }) => {
  const context = await browser.newContext();
  const tabA = await context.newPage();
  const tabB = await context.newPage();

  await signIn(tabA, HUB_A);
  await signIn(tabB, HUB_B);

  await expectOnlyProgramme(tabA, E2E.hubA.programme, E2E.hubB.programme);
  await expectOnlyProgramme(tabB, E2E.hubB.programme, E2E.hubA.programme);

  // Tab B was used last; tab A must still be hub A after a reload (no shared "current hub").
  await tabA.reload();
  await expect(tabA.getByText(E2E.hubA.programme)).toBeVisible({ timeout: 15000 });
  await expect(tabA.getByText(E2E.hubB.programme)).toHaveCount(0);

  // Both tabs at once, in parallel.
  await Promise.all([
    expectOnlyProgramme(tabA, E2E.hubA.programme, E2E.hubB.programme),
    expectOnlyProgramme(tabB, E2E.hubB.programme, E2E.hubA.programme),
  ]);

  await context.close();
});

test('a hub host the person does not belong to sends them to the hub picker', async ({ browser }) => {
  const context = await browser.newContext();
  const page = await context.newPage();
  await page.goto(`${HUB_A}/login`);
  await page.fill('input[name="email"]', E2E.admin.email);
  await page.fill('input[name="password"]', E2E.admin.password);
  await page.click('button[type="submit"]');
  await page.waitForURL(/\/admin/);

  // The admin of A has no membership in B; B's own session is separate (host-only cookie),
  // so they sign in there and are turned away to the root picker.
  await page.goto(`${HUB_B}/login`);
  await page.fill('input[name="email"]', E2E.admin.email);
  await page.fill('input[name="password"]', E2E.admin.password);
  await page.click('button[type="submit"]');
  await page.waitForURL(/\/\/localhost:\d+\/hubs/, { timeout: 15000 });
  await context.close();
});
