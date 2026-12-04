import { test, expect } from '@playwright/test';

async function openApp(page) {
  await page.goto('/');
  const semantics = page.locator('flt-semantics-placeholder');
  await semantics.waitFor({ state: 'attached' });
  if (test.info().project.use.isMobile) await semantics.tap({ force: true });
  else await semantics.evaluate(element => element.click());
  await semantics.waitFor({ state: 'detached' });
  await expect(page.getByRole('button', { name: /^Menu(?: Menu)?$/ })).toBeVisible();
}

async function scrollTo(page, locator) {
  const size = page.viewportSize();
  await page.mouse.move(size.width / 2, size.height / 2);
  await expect.poll(async () => {
    const box = await locator.boundingBox();
    if (box && box.y >= 100 && box.y + box.height <= size.height - 100) return true;
    await page.mouse.wheel(0, box?.y < 100 ? -200 : 200);
    return false;
  }).toBe(true);
}

async function enter(page, name, text) {
  const field = page.getByRole('textbox', { name });
  await scrollTo(page, field);
  await field.click();
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.type(text);
  await expect(field).toHaveValue(text);
  await page.keyboard.press('Tab');
}

async function contacts(page) {
  await page.getByRole('button', { name: /^Menu(?: Menu)?$/ }).click();
  await page.getByRole('button', { name: /^Kontak Darurat & Pengaduan/ }).click();
  const add = page.getByRole('button', { name: 'Tambah kontak', exact: true });
  await scrollTo(page, add);
  await add.click();
  await enter(page, /^Nama kontak/, 'Ibu QA');
  await enter(page, /^Nomor telepon/, '+62 812-3456-7890');
  await enter(page, /^Alias \/ nama panggilan/, 'mamaqa, bundaqa');
  await page.getByRole('button', { name: 'Simpan', exact: true }).click();
}

test.beforeEach(async ({ page }) => {
  await page.addInitScript(() => {
    window.__qaDialed = [];
    const originalOpen = window.open;
    window.open = function (url, ...args) {
      if (String(url).startsWith('tel:')) { window.__qaDialed.push(String(url)); return null; }
      return originalOpen.call(window, url, ...args);
    };
    document.addEventListener('click', event => {
      const target = event.target.closest?.('a[href^="tel:"]');
      if (target) { event.preventDefault(); window.__qaDialed.push(target.href); }
    }, true);
    if (window.speechSynthesis) window.speechSynthesis.getVoices = () => [];
    class MockRecognition {
      constructor() { window.__qaRecognition = this; }
      start() { this.active = true; this.onstart?.(new Event('start')); }
      stop() { this.active = false; this.onend?.(new Event('end')); }
      abort() { this.active = false; }
    }
    window.webkitSpeechRecognition = MockRecognition;
    window.SpeechRecognition = MockRecognition;
    window.__qaSay = (text, final = true) => {
      const recognition = window.__qaRecognition;
      if (!recognition?.active) throw new Error('Recognition is not listening');
      const result = { length: 1, isFinal: final, item: () => ({ transcript: text, confidence: 1 }) };
      recognition.onresult({ results: { length: 1, item: () => result }, resultIndex: 0 });
      if (final) { recognition.active = false; recognition.onend?.(new Event('end')); }
    };
  });
});

test('QA-V01 kontak pribadi tersimpan lokal dan ditemukan melalui alias setelah reload', async ({ page, context }) => {
  const uploaded = [];
  page.on('request', request => {
    if (/Ibu QA|mamaqa|6281234567890/.test(request.postData() ?? '')) uploaded.push(request.url());
  });
  await openApp(page);
  await context.setOffline(true);
  await contacts(page);
  await context.setOffline(false);
  await openApp(page);
  await page.getByRole('button', { name: /^Menu(?: Menu)?$/ }).click();
  await page.getByRole('button', { name: /^Kontak Darurat & Pengaduan/ }).click();
  await enter(page, 'Cari nama, alias, atau nomor', 'mamaqa');
  await expect(page.locator('flt-semantics').getByText('Ibu QA', { exact: true })).toBeVisible();
  await expect(page.locator('flt-semantics').getByText('+6281234567890', { exact: true })).toBeVisible();
  expect(await page.evaluate(() => window.__qaDialed)).toEqual([]);
  expect(uploaded).toEqual([]);
  await page.screenshot({ path: `qa-results/contacts-${test.info().project.name}.png` });
});

test('QA-V02 suara memakai kontak tersimpan, menunggu final dan konfirmasi sebelum meminta dialer', async ({ page }) => {
  await openApp(page);
  await contacts(page);
  await page.getByRole('button', { name: /Suara$/ }).click();
  const start = page.getByRole('button', { name: 'Mulai bicara', exact: true });
  await scrollTo(page, start);
  await start.click();
  await expect.poll(() => page.evaluate(() => window.__qaRecognition?.active)).toBe(true);
  await page.evaluate(() => window.__qaSay('telepon mamaqa', false));
  expect(await page.evaluate(() => window.__qaDialed)).toEqual([]);
  await page.evaluate(() => window.__qaSay('telepon mamaqa'));
  const target = page.locator('flt-semantics').getByText(/Konfirmasi tujuan: Ibu QA/).last();
  await expect(target).toBeVisible();
  expect(await page.evaluate(() => window.__qaDialed)).toEqual([]);
  await expect.poll(() => page.evaluate(() => window.__qaRecognition?.active)).toBe(true);
  await page.evaluate(() => window.__qaSay('ya telepon'));
  await expect.poll(() => page.evaluate(() => window.__qaDialed)).toEqual(['tel:+6281234567890']);
  await expect(page.locator('flt-semantics').getByText(/Permintaan membuka dialer dikirim/).last()).toBeVisible();
  await page.screenshot({ path: `qa-results/voice-${test.info().project.name}.png` });
});
