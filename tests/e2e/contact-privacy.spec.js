import { test, expect } from '@playwright/test';

async function openApp(page) {
  await page.goto('/');
  const semantics = page.locator('flt-semantics-placeholder');
  await semantics.waitFor({ state: 'attached' });
  if (test.info().project.use.isMobile) await semantics.tap({ force: true });
  else await semantics.evaluate(element => element.click());
  await semantics.waitFor({ state: 'detached' });
}
async function openContacts(page) {
  await page.getByRole('button', { name: /^Menu(?: Menu)?$/ }).click();
  await page.getByRole('button', { name: /^Kontak Darurat & Pengaduan/ }).click();
}
async function reveal(page, locator, menu = false) {
  const size = page.viewportSize();
  let lastBounds;
  const touch = menu && test.info().project.use.isMobile
    ? await page.context().newCDPSession(page) : null;
  await page.mouse.move(menu ? size.width - 130 : size.width / 2, size.height / 2);
  try {
    await expect.poll(async () => {
      const box = await locator.boundingBox();
      const clip = menu ? await locator.evaluate(element => {
        for (let parent = element.parentElement; parent; parent = parent.parentElement) {
          const overflow = getComputedStyle(parent).overflowY;
          if (parent.getAttribute('role') === 'group' && /hidden|scroll|auto/.test(overflow)) {
            const bounds = parent.getBoundingClientRect();
            return { top: bounds.top, bottom: bounds.bottom };
          }
        }
        throw new Error('Menu scroll viewport not found');
      }) : { top: 90, bottom: size.height - 90 };
      const top = Math.max(0, clip.top);
      const bottom = Math.min(size.height, clip.bottom);
      lastBounds = { box, clip, top, bottom };
      if (box && box.width > 0 && box.height > 0 && box.y >= top && box.y + box.height <= bottom) return true;
      if (touch) {
        const upwards = box?.y >= top;
        const start = top + (bottom - top) * (upwards ? 0.75 : 0.25);
        const end = top + (bottom - top) * (upwards ? 0.25 : 0.75);
        const x = size.width - 130;
        await touch.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y: start }] });
        for (let step = 1; step <= 8; step++) {
          await touch.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y: start + (end - start) * step / 8 }] });
        }
        await touch.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
      } else {
        await page.mouse.wheel(0, box?.y < top ? -180 : 180);
      }
      return false;
    }).toBe(true);
  } catch (error) {
    throw new Error(`Scroll target outside viewport: ${JSON.stringify(lastBounds)}`, { cause: error });
  } finally {
    await touch?.detach();
  }
}
async function enter(page, name, value) {
  const field = page.getByRole('textbox', { name });
  await reveal(page, field);
  await field.click();
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  if (value) await page.keyboard.type(value);
  await expect(field).toHaveValue(value);
  await page.keyboard.press('Tab');
}
async function addContact(page) {
  const add = page.getByRole('button', { name: 'Tambah kontak', exact: true });
  await reveal(page, add); await add.click();
  await enter(page, /^Nama kontak/, 'Secret Privacy QA');
  await enter(page, /^Nomor telepon/, '081234567890');
  await enter(page, /^Alias \/ nama panggilan/, 'familyprivacyqa');
  await page.getByRole('button', { name: 'Simpan', exact: true }).click();
}

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => {
    const original = window.open;
    window.open = function(url, ...args) {
      if (String(url).startsWith('tel:')) throw new Error('Unexpected telephone action in privacy test');
      return original.call(window, url, ...args);
    };
    document.addEventListener('click', event => {
      if (event.target.closest?.('a[href^="tel:"]')) event.preventDefault();
    }, true);
  });
});

test('QA-P01 browser profiles isolate contacts; same profile persists without API or console leakage', async ({ page, context, browser }) => {
  const uploaded = [], logs = [];
  const secret = /Secret Privacy QA|familyprivacyqa|081234567890/;
  const monitor = target => {
    target.on('request', request => {
      const body = request.url() + ' ' + (request.postData() ?? '');
      if (secret.test(body)) uploaded.push(request.url());
    });
    target.on('console', message => logs.push(message.text()));
    target.on('pageerror', error => logs.push(String(error)));
  };
  monitor(page);
  await openApp(page); await openContacts(page); await addContact(page);
  await page.close();
  const reopened = await context.newPage(); monitor(reopened);
  await openApp(reopened); await openContacts(reopened);
  await enter(reopened, 'Cari nama, alias, atau nomor', 'familyprivacyqa');
  await expect(reopened.locator('flt-semantics').getByText('Secret Privacy QA', { exact: true })).toBeVisible();
  const other = await browser.newContext({ baseURL: 'http://127.0.0.1:18080', viewport: reopened.viewportSize(), isMobile: !!test.info().project.use.isMobile, hasTouch: !!test.info().project.use.hasTouch });
  try {
    const isolated = await other.newPage(); monitor(isolated);
    await openApp(isolated); await openContacts(isolated);
    await enter(isolated, 'Cari nama, alias, atau nomor', 'familyprivacyqa');
    await expect(isolated.locator('flt-semantics').getByText('Secret Privacy QA', { exact: true })).toHaveCount(0);
    expect(JSON.stringify(await other.storageState())).not.toMatch(secret);
  } finally { await other.close(); }
  expect(uploaded).toEqual([]);
  expect(logs.join('\n')).not.toMatch(secret);
});

test('QA-P02 existing Menu confirms bulk deletion and retains official contacts', async ({ page }) => {
  await openApp(page); await openContacts(page); await addContact(page);
  await enter(page, 'Cari nama, alias, atau nomor', 'familyprivacyqa');
  const shortcut = page.getByRole('button', { name: 'Buka Menu: Suara dan Privasi', exact: true });
  await reveal(page, shortcut); await shortcut.click();
  const erase = page.getByRole('button', { name: /Hapus seluruh kontak tambahan lokal/ });
  await reveal(page, erase, true); await erase.click();
  await page.getByRole('button', { name: 'Batal', exact: true }).click();
  expect(await page.evaluate(() => JSON.stringify(localStorage))).toContain('familyprivacyqa');
  await reveal(page, erase, true); await erase.click();
  await page.getByRole('button', { name: 'Hapus kontak lokal', exact: true }).click();
  const deleted = page.locator('flt-semantics')
    .getByText('Kontak tambahan lokal telah dihapus.', { exact: true })
    .locator('xpath=ancestor-or-self::flt-semantics[1]');
  await reveal(page, deleted, true);
  await expect(deleted).toBeVisible();
  const messageBounds = await deleted.boundingBox();
  const textSizeBounds = await page.getByRole('button', { name: 'Atur ukuran teks', exact: true }).boundingBox();
  expect(messageBounds).not.toBeNull();
  expect(textSizeBounds).not.toBeNull();
  expect(messageBounds.y + messageBounds.height).toBeLessThanOrEqual(textSizeBounds.y);
  expect(await page.evaluate(() => JSON.stringify(localStorage))).not.toMatch(/Secret Privacy QA|familyprivacyqa|081234567890/);
  await page.screenshot({ path: `qa-results/privacy-${test.info().project.name}.png` });
  await page.mouse.click(5, page.viewportSize().height / 2);
  await enter(page, 'Cari nama, alias, atau nomor', '');
  const official = page.locator('flt-semantics').getByText(/BNPB \(Badan Nasional/).first();
  await reveal(page, official);
  await expect(official).toBeVisible();
});
