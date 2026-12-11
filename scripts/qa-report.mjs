import { readFileSync, existsSync, writeFileSync, mkdirSync } from 'node:fs';
import { execFileSync } from 'node:child_process';

const cases = [];
const escape = value => String(value).replaceAll('|', '\\|').replace(/[\r\n]+/g, ' ');
const decode = value => value.replaceAll('&quot;', '"').replaceAll('&apos;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');
const attributes = text => Object.fromEntries([...text.matchAll(/([\w-]+)="([^"]*)"/g)].map(match => [match[1], decode(match[2])]));
const readText = path => {
  const bytes = readFileSync(path);
  return bytes.toString(bytes[0] === 0xff && bytes[1] === 0xfe ? 'utf16le' : 'utf8').replace(/^\uFEFF/, '');
};

if (existsSync('qa-results/api.xml')) {
  const xml = readFileSync('qa-results/api.xml', 'utf8');
  for (const match of xml.matchAll(/<testcase\b([^>]*?)(?:\/>|>([\s\S]*?)<\/testcase>)/g)) {
    const attr = attributes(match[1]);
    const body = match[2] ?? '';
    cases.push({ category: 'API', name: `${attr.classname ?? attr.class ?? ''} ${attr.name}`, status: /<(failure|error)\b/.test(body) ? 'FAIL' : /<skipped\b/.test(body) ? 'SKIP' : 'PASS' });
  }
}
for (const [category, names] of [
  ['Shared', ['shared', 'ranah_accessibility']], ['Web', ['web', 'ranah_web']], ['Mobile', ['mobile', 'ranah_mobile']],
]) {
  const name = names.find(name => existsSync(`qa-results/${name}.jsonl`));
  if (!name) continue;
  const tests = new Map();
  let completed = false;
  let succeeded = false;
  for (const line of readText(`qa-results/${name}.jsonl`).split(/\r?\n/)) {
    let event;
    try { event = JSON.parse(line); } catch { continue; }
    if (event.type === 'testStart') tests.set(event.test.id, { category, name: event.test.name, status: 'INCOMPLETE' });
    if (event.type === 'testDone' && tests.has(event.testID)) {
      const row = tests.get(event.testID);
      if (event.result === 'success' && (row.name.startsWith('loading ') || event.hidden)) tests.delete(event.testID);
      else row.status = event.skipped ? 'SKIP' : event.result === 'success' ? 'PASS' : 'FAIL';
    }
    if (event.type === 'done') { completed = true; succeeded = event.success; }
  }
  cases.push(...tests.values());
  if (!completed) cases.push({ category, name: 'Runner belum selesai', status: 'INCOMPLETE' });
  else if (!succeeded && ![...tests.values()].some(row => row.status === 'FAIL')) cases.push({ category, name: 'Runner melaporkan kegagalan', status: 'FAIL' });
}
if (existsSync('qa-results/e2e.json')) {
  const report = JSON.parse(readFileSync('qa-results/e2e.json', 'utf8'));
  function walk(suites) {
    for (const suite of suites) {
      walk(suite.suites ?? []);
      for (const spec of suite.specs ?? []) for (const test of spec.tests) {
        cases.push({ category: 'E2E', name: `${test.projectName}: ${spec.title}`, status: test.status === 'expected' ? 'PASS' : test.status === 'skipped' ? 'SKIP' : 'FAIL' });
      }
    }
  }
  walk(report.suites ?? []);
  for (const error of report.errors ?? []) cases.push({ category: 'E2E', name: error.message ?? 'Runner gagal', status: 'FAIL' });
}
const date = new Intl.DateTimeFormat('id-ID', { timeZone: 'Asia/Jakarta', dateStyle: 'full', timeStyle: 'short' }).format(new Date());
let output = `# Hasil eksekusi QA RANAH\n\nDibuat dari hasil runner pada ${date} WIB. Setiap PASS berarti assertion pada test tersebut terpenuhi, bukan klaim bahwa semua kondisi perangkat nyata terverifikasi. Laporan memakai artifact terbaru yang tersedia per kategori. Jalankan npm test untuk memperbarui seluruh kategori dalam satu putaran.\n\n`;
output += '| Kategori | Total | PASS | FAIL | SKIP / belum selesai |\n| --- | ---: | ---: | ---: | ---: |\n';
for (const category of ['API', 'Shared', 'Web', 'Mobile', 'E2E']) {
  const rows = cases.filter(row => row.category === category);
  output += `| ${category} | ${rows.length} | ${rows.filter(row => row.status === 'PASS').length} | ${rows.filter(row => row.status === 'FAIL').length} | ${rows.filter(row => !['PASS', 'FAIL'].includes(row.status)).length} |\n`;
}
output += `\nTotal: ${cases.length}; PASS: ${cases.filter(row => row.status === 'PASS').length}; FAIL: ${cases.filter(row => row.status === 'FAIL').length}.\n\n`;
output += '## Hasil per skenario\n\nID berikut merujuk urutan hasil runner. Input dan expected result khusus tercantum dalam TEST_CASES.md dan assertion di source test.\n\n| ID | Fitur / skenario test | Actual result | Status |\n| --- | --- | --- | --- |\n';
const counters = {};
for (const row of cases) {
  const id = `${row.category.toUpperCase()}-${String(counters[row.category] = (counters[row.category] ?? 0) + 1).padStart(3, '0')}`;
  output += `| ${id} | ${escape(row.name)} | ${row.status === 'PASS' ? 'Assertion terpenuhi' : row.status === 'FAIL' ? 'Runner melaporkan kegagalan; lihat artifact' : 'Tidak terverifikasi'} | ${row.status} |\n`;
}
output += '\n## Pemeriksaan tambahan\n\nKontras tooltip: putih (#FFFFFF) pada #172742 = 14,94:1. Label/ikon bantuan field: #CFD7E2 pada #304358 = 6,99:1. Keduanya dihitung dengan contrast-check.py pada sesi implementasi.\n';
const buildLog = existsSync('qa-results/build-web.log') ? 'qa-results/build-web.log' : 'qa-results/full-run.txt';
const fullRun = existsSync(buildLog) ? readText(buildLog) : '';
const buildSucceeded = /Built build[\\/]web/.test(fullRun);
output += `\nBuild JavaScript pada log ${buildLog}: ${buildSucceeded ? 'berhasil' : 'belum terkonfirmasi dari log; lihat output build'}.`;
output += '\n\nSuara dan kontak: [hasil, skor dan batas verifikasi](VOICE_TEST_RESULTS.md); [perintah dan arsitektur](../voice/README.md).\n\n';
output += `Peringatan dry run Wasm/TTS: ${fullRun.includes('invalid_runtime_check_with_js_interop_types') ? 'masih ditemukan' : 'lihat log build untuk verifikasi'}. `;
output += `Peringatan font Cupertino hilang: ${buildSucceeded && !/Expected to find fonts|Expected fonts/.test(fullRun) ? 'ya pada build ini' : 'belum terkonfirmasi'}. Evaluasi dan batas ada di [BUILD_WARNINGS.md](BUILD_WARNINGS.md).\n`;
if (existsSync('qa-results/workflow-lint.txt')) output += `\nValidasi statis workflow: ${escape(readText('qa-results/workflow-lint.txt').trim())}. Ini bukan hasil eksekusi GitHub Actions.\n`;
for (const path of ['qa-results/ui-smoke.txt', 'qa-results/html-smoke.txt', 'qa-results/headed-smoke.txt']) {
  if (existsSync(path)) output += `\nDemonstrasi: ${escape(readText(path).trim())}. Bukti: \`${path}\`.\n`;
}
output += '\nAudit 25 SKIP awal: 15 kasus diaktifkan kembali; 10 kasus legacy tetap SKIP, tidak dihapus atau dihitung PASS. Alasan per kasus dan penyesuaian assertion terhadap UI aktual dijelaskan di [MAP_SKIP_AUDIT.md](MAP_SKIP_AUDIT.md). Panduan eksekusi/demonstrasi: [RUNNING_TESTS.md](RUNNING_TESTS.md). Status per skenario HP fisik: [ANDROID_MANUAL_CHECKLIST.md](ANDROID_MANUAL_CHECKLIST.md). Pemeriksaan ADB, build/install dan hasil ucapan STT dicatat terpisah pada [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md); pemeriksaan setup tidak membuktikan seluruh checklist berhasil.\n';
for (const [feature, path] of [['Formulir web', 'qa-results/affected-web.txt'], ['Formulir mobile', 'qa-results/affected-mobile.txt']]) {
  if (existsSync(path)) output += `\n- Pengujian ulang ${feature}: ${readText(path).includes('All tests passed!') ? 'PASS' : 'Belum lulus'}. Bukti: \`${path}\`. Skenario yang sama tidak dihitung dua kali pada total di atas.\n`;
}
output += '\n## Batas verifikasi\n\n- E2E menggunakan build ranah_web pada Chromium desktop dan emulasi Pixel 7. Ini bukan pengujian APK/iOS pada HP fisik.\n- Respons eksternal BMKG, MAGMA, BIG, InaRISK, OSM dan routing diuji dengan fixture/fake pada tes integrasi; ketersediaan layanan langsung tidak disimpulkan dari PASS.\n- Login/logout admin, pengelolaan status pengaduan, dan CRUD admin belum tersedia pada backend. Batas akses yang tersedia diuji; fitur baru tidak dibuat.\n- Database PHPUnit adalah SQLite :memory:. Database dan storage E2E berada di qa-results/api-* dan tidak memakai database aplikasi.\n- Workflow GitHub Actions baru disiapkan; eksekusi di GitHub belum dilakukan dalam sesi lokal ini.\n- Pemeriksaan visual dan aksesibilitas berlaku pada skenario dan ukuran layar yang diuji; belum merupakan audit WCAG seluruh aplikasi.\n';
let changed = [];
try {
  const gitOptions = { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] };
  changed = [...execFileSync('git', ['diff', '--name-only'], gitOptions).split(/\r?\n/), ...execFileSync('git', ['ls-files', '--others', '--exclude-standard'], gitOptions).split(/\r?\n/)].filter(Boolean);
} catch { /* Reporting can also run from a downloaded source archive. */ }
output += '\n## File dalam working tree\n\nDaftar berikut diambil dari git diff dan file belum terlacak saat laporan dibuat.\n\n' + changed.map(file => `- \`${file}\``).join('\n') + '\n';
mkdirSync('docs/qa', { recursive: true });
writeFileSync('docs/qa/TEST_RESULTS.md', output);
console.log(JSON.stringify({ total: cases.length, passed: cases.filter(row => row.status === 'PASS').length, failed: cases.filter(row => row.status === 'FAIL').length }));
