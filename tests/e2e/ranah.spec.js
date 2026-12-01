import { test, expect } from '@playwright/test';

test('QA-E10 peta tetap dapat digunakan ketika tile dan layanan analisis gagal', async ({ page, context }) => {
  await context.grantPermissions(['geolocation'], { origin: 'http://127.0.0.1:18080' });
  await context.setGeolocation({ latitude: -0.91, longitude: 100.46, accuracy: 15 });
  let failedTiles = 0;
  await page.route('https://tile.openstreetmap.org/**', route => {
    failedTiles++;
    return route.abort('failed');
  });
  await page.route('**/api/peta/**', route => route.fulfill({ status: 503, json: { success: false } }));
  await openApp(page);
  await page.getByRole('button', { name: 'Peta', exact: true }).click();
  await expect.poll(() => failedTiles).toBeGreaterThan(0);
  await page.getByRole('button', { name: 'Temukan Lokasi Saya', exact: true }).click();
  await expect(visibleText(page, 'Paparan erupsi belum dapat ditentukan')).toBeVisible();
  await expect(visibleText(page, 'Koordinat: -0.910000, 100.460000')).toBeVisible();
  await page.getByRole('button', { name: 'Perbarui Lokasi', exact: true }).click();
  await expect(visibleText(page, 'Koordinat: -0.910000, 100.460000')).toBeVisible();
  await page.getByRole('button', { name: 'Home', exact: true }).click();
  await expect(page.getByRole('button', { name: /BNPB, 117/ })).toBeVisible();
});

async function openApp(page, path = '/') {
  await page.goto(path);
  const semantics = page.locator('flt-semantics-placeholder');
  await semantics.waitFor({ state: 'attached' });
  if (test.info().project.use.isMobile) await semantics.tap({ force: true });
  else await semantics.evaluate(element => element.click());
  await semantics.waitFor({ state: 'detached' });
  if (path !== '/admin') await expect(page.getByRole('button', { name: /^Menu(?: Menu)?$/ })).toBeVisible();
}

async function complaintForm(page) {
  await openApp(page);
  await page.getByRole('button', { name: /^Menu(?: Menu)?$/ }).click();
  await page.getByRole('button', { name: /^Kontak Darurat & Pengaduan/ }).click();
  await page.getByText('Pengaduan', { exact: true }).click();
  await expect(page.getByRole('button', { name: 'KIRIM LAPORAN' })).toBeVisible();
}

async function fillComplaint(page) {
  await enterText(page, /^Nama pelapor/, 'Pelapor QA Browser');
  await enterText(page, /^Nomor telepon/, '081234567890');
  await enterText(page, /^Lokasi kejadian/, 'Lokasi uji browser');
  await enterText(page, /^Deskripsi kejadian/, 'Laporan pengujian otomatis, bukan kejadian nyata.');
  await page.getByRole('button', { name: 'Pilih kategori pengaduan', exact: true }).click();
  await page.getByRole('menuitem', { name: 'Banjir', exact: true }).click();
}

async function enterText(page, name, text) {
  const field = page.getByRole('textbox', { name });
  const viewport = page.viewportSize();
  await page.mouse.move(viewport.width / 2, viewport.height / 2);
  // Scroll Flutter's canvas before clicking a semantics field outside the viewport.
  await expect.poll(async () => {
    const box = await field.boundingBox();
    if (box && box.y >= 110 && box.y + box.height <= viewport.height - 120) return true;
    await page.mouse.wheel(0, box && box.y < 110 ? -250 : 250);
    return false;
  }).toBe(true);
  await field.click();
  await expect(field).toBeFocused();
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.type(text);
  await expect(field).toHaveValue(text);
  await page.keyboard.press('Tab');
}

// Flutter also mirrors announcements into hidden aria-live nodes.
function visibleText(page, value) {
  return page.locator('flt-semantics').getByText(value, { exact: typeof value === 'string' }).last();
}

test('QA-E01 navigasi berita dan tooltip ukuran teks', async ({ page }) => {
  await openApp(page);
  await page.getByRole('button', { name: /^Berita(?: Berita)?$/ }).click();
  await expect(page.getByText('Belum ada berita', { exact: false }).first()).toBeVisible();
  const textSize = page.getByRole('button', { name: /Atur ukuran teks/ });
  await textSize.focus();
  await expect(visibleText(page, 'Pilih ukuran teks agar lebih mudah dibaca')).toBeVisible();
  await page.keyboard.press('Escape');
  await textSize.click();
  await expect(page.getByRole('button', { name: '115%', exact: true })).toBeVisible();
});

test('QA-E02 validasi kosong dan format telepon mencegah request', async ({ page }) => {
  let requests = 0;
  page.on('request', request => { if (request.url().endsWith('/api/pengaduan')) requests++; });
  await complaintForm(page);
  await page.getByRole('button', { name: 'KIRIM LAPORAN' }).click();
  await expect(visibleText(page, 'Nama pelapor wajib diisi.')).toBeVisible();
  await fillComplaint(page);
  await enterText(page, /^Nomor telepon/, 'abc08123456789');
  await page.getByRole('button', { name: 'KIRIM LAPORAN' }).click();
  await expect(visibleText(page, 'Masukkan nomor telepon yang valid.')).toBeVisible();
  expect(requests).toBe(0);
});

test('QA-E03 persetujuan dan pengiriman ke Laravel menghasilkan referensi', async ({ page }) => {
  await complaintForm(page);
  await fillComplaint(page);
  await page.getByRole('button', { name: 'KIRIM LAPORAN' }).click();
  await expect(visibleText(page, 'Persetujuan diperlukan sebelum mengirim.')).toBeVisible();
  await page.getByRole('checkbox').click();
  const response = page.waitForResponse(response => response.url().endsWith('/api/pengaduan') && response.request().method() === 'POST');
  await page.getByRole('button', { name: 'KIRIM LAPORAN' }).click();
  const result = await response;
  expect(result.status()).toBe(201);
  const receipt = await result.json();
  await expect(visibleText(page, new RegExp(`Server menerima pengaduan #${receipt.data.id}`))).toBeVisible();
  await expect(page.getByRole('textbox', { name: 'Nama pelapor', exact: true })).toHaveValue('');
});

test('QA-E04 server menolak isian, nilai tetap tersimpan dan error dekat kolom', async ({ page }) => {
  await page.route('**/api/pengaduan', route => route.fulfill({ status: 422, json: { errors: { lokasi_kejadian: ['Lokasi perlu diperjelas.'] } } }));
  await complaintForm(page);
  await fillComplaint(page);
  await page.getByRole('checkbox').click();
  await page.getByRole('button', { name: 'KIRIM LAPORAN' }).click();
  await expect(visibleText(page, 'Lokasi perlu diperjelas.')).toBeVisible();
  await page.getByRole('textbox', { name: 'Nama pelapor', exact: true }).click();
  await expect(page.getByRole('textbox', { name: 'Nama pelapor', exact: true })).toHaveValue('Pelapor QA Browser');
  await expect(page.getByText(/Server menerima pengaduan #/)).toHaveCount(0);
});

test('QA-E05 double submission hanya mengirim satu request', async ({ page }) => {
  let requests = 0;
  let release;
  const gate = new Promise(resolve => { release = resolve; });
  await page.route('**/api/pengaduan', async route => {
    requests++;
    await gate;
    await route.fulfill({ status: 503, json: { success: false } });
  });
  await complaintForm(page);
  await fillComplaint(page);
  await page.getByRole('checkbox').click();
  await page.getByRole('button', { name: 'KIRIM LAPORAN' }).dblclick();
  try {
    await expect.poll(() => requests).toBe(1);
    await test.info().attach('status-pengiriman', { body: await page.locator('body').ariaSnapshot(), contentType: 'text/plain' });
    await expect(page.getByRole('button', { name: /Mengirim laporan/ })).toBeDisabled();
    await expect(page.getByRole('button', { name: 'Banjir', exact: true })).toBeDisabled();
    await expect.poll(() => requests).toBe(1);
  } finally {
    release();
  }
  await expect(page.getByRole('button', { name: 'KIRIM LAPORAN' })).toBeEnabled();
});

test('QA-E06 admin tetap pratinjau tanpa memberikan akses', async ({ page }) => {
  await openApp(page, '/admin');
  await page.getByRole('button', { name: 'Masuk', exact: true }).click();
  await expect(page.getByText('Kata sandi wajib diisi.', { exact: true })).toBeVisible();
  await enterText(page, /Nama pengguna atau email/, 'qa');
  await enterText(page, /Kata sandi/, 'qa-password');
  await page.getByRole('button', { name: 'Masuk', exact: true }).click();
  await expect(page.getByText('Layanan autentikasi belum terhubung. Tidak ada akses admin yang diberikan.', { exact: true })).toBeVisible();
});

test('QA-E07 berita dapat dicari dan detail berasal dari respons API', async ({ page }) => {
  await page.route('**/api/berita', route => route.fulfill({ json: {
    success: true, data: [{
      id: 101, judul: 'Berita QA banjir', kategori: 'Banjir', jenis_konten: 'kejadian',
      isi: 'Isi berita QA untuk detail.', gambar: null, sumber: 'Fixture QA', wilayah: 'Kota Padang',
      waktu_publikasi: '2026-11-29T10:00:00Z', waktu_kejadian: '2026-11-29T09:00:00Z',
      status_publikasi: 'published', tingkat_kepentingan: 'normal',
    }],
  } }));
  await openApp(page);
  await page.getByRole('button', { name: /^Berita$/ }).click();
  await enterText(page, /Cari berita/, 'tidakditemukan');
  await expect(page.getByText('Tidak ada berita yang sesuai dengan filter.', { exact: true })).toBeVisible();
  await enterText(page, /Cari berita/, 'banjir');
  await page.getByRole('button', { name: /Berita QA banjir/ }).click();
  await expect(page.getByText('Isi berita QA untuk detail.', { exact: true })).toBeVisible();
});

test('QA-E08 peta menangani izin lokasi ditolak dan navigasi aktivitas gunung', async ({ page }) => {
  const session = await page.context().newCDPSession(page);
  await session.send('Browser.setPermission', { permission: { name: 'geolocation' }, setting: 'denied', origin: 'http://127.0.0.1:18080' });
  await openApp(page);
  await page.getByRole('button', { name: 'Peta', exact: true }).click();
  await page.getByRole('button', { name: 'Temukan Lokasi Saya', exact: true }).click();
  await expect(visibleText(page, 'Izin lokasi ditolak. Izinkan lokasi pada pengaturan browser lalu coba lagi.')).toBeVisible();
  await page.getByRole('button', { name: 'Laporan Aktivitas Gunung', exact: true }).click();
  await expect(page.getByText('Belum ada data gunung dari server.', { exact: true })).toBeVisible();
});

test('QA-E09 panduan mitigasi dan konfirmasi kontak tetap dapat dibuka', async ({ page }) => {
  await openApp(page);
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  await page.getByRole('button', { name: /^Panduan Mitigasi/ }).click();
  await expect(page.getByText(/Sebelum/).first()).toBeVisible();
  await page.getByRole('button', { name: 'Home', exact: true }).click();
  await page.getByRole('button', { name: /BNPB, 117/ }).click();
  await expect(page.getByRole('alertdialog')).toBeVisible();
  await page.getByRole('button', { name: 'Batal', exact: true }).click();
  await expect(page.getByRole('alertdialog')).toHaveCount(0);
});
