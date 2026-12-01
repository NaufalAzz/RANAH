import { spawn, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { randomBytes } from 'node:crypto';

mkdirSync('qa-results', { recursive: true });
const directory = mkdtempSync(resolve('qa-results/api-'));
const database = resolve(directory, 'testing.sqlite');
writeFileSync(database, '');
const storage = resolve(directory, 'storage');
for (const path of ['app/private', 'app/public', 'framework/cache/data', 'framework/views', 'framework/sessions', 'logs']) {
  mkdirSync(resolve(storage, path), { recursive: true });
}
const env = {
  ...process.env,
  APP_ENV: 'testing', APP_DEBUG: 'false',
  APP_KEY: `base64:${randomBytes(32).toString('base64')}`,
  APP_CONFIG_CACHE: resolve(directory, 'config.php'),
  DB_CONNECTION: 'sqlite', DB_DATABASE: database, DB_URL: '',
  LARAVEL_STORAGE_PATH: storage,
  CACHE_STORE: 'array', SESSION_DRIVER: 'array', QUEUE_CONNECTION: 'sync',
};
const migrate = spawnSync('php', ['artisan', 'migrate', '--force', '--no-interaction'], {
  cwd: 'ranah-api', env, stdio: 'inherit',
});
if (migrate.status !== 0) process.exit(migrate.status ?? 1);
const server = spawn('php', ['artisan', 'serve', '--host=127.0.0.1', '--port=18000', '--no-reload'], {
  cwd: 'ranah-api', env, stdio: 'inherit',
});
for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => server.kill(signal));
server.on('exit', code => process.exit(code ?? 0));
