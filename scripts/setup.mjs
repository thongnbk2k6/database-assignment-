#!/usr/bin/env node
// Cài toàn bộ project bằng một lệnh: "npm run setup"
//   1. npm install ở gốc (postinstall tự cài backend/ và frontend/)
//   2. Tạo backend/.env từ backend/.env.example nếu chưa có
//   3. Nếu MySQL chưa chạy mà máy có Docker thì bật container (docker compose up -d)
//   4. Tạo lại cgv_db từ sql/*.sql

import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync } from 'node:fs';
import { join } from 'node:path';

const { ROOT } = await import('./db.mjs');

function run(command) {
  console.log(`\n> ${command}`);
  return spawnSync(command, { cwd: ROOT, stdio: 'inherit', shell: true }).status === 0;
}

function step(title) {
  console.log(`\n=== ${title} ===`);
}

step('1/3 Cài thư viện (gốc, backend, frontend)');
if (!run('npm install')) {
  console.error('\nnpm install thất bại, xem lỗi ở trên.');
  process.exit(1);
}

step('2/3 Cấu hình backend/.env');
const envFile = join(ROOT, 'backend', '.env');
if (existsSync(envFile)) {
  console.log('Đã có backend/.env, giữ nguyên.');
} else {
  copyFileSync(join(ROOT, 'backend', '.env.example'), envFile);
  console.log('Đã tạo backend/.env từ .env.example (user root / pass root). Sửa file này nếu MySQL của bạn dùng mật khẩu khác.');
}

step('3/3 Nạp database');
// Import sau bước 1 vì db.mjs dùng mysql2 của backend
const db = await import('./db.mjs');
let waitSeconds = 0;
try {
  await (await db.connect()).end();
} catch (err) {
  const hasDocker = spawnSync('docker compose version', { shell: true, stdio: 'ignore' }).status === 0;
  if (err.notUp && hasDocker) {
    console.log('MySQL chưa chạy, bật container bằng Docker.');
    if (run('docker compose up -d')) waitSeconds = 90; // lần đầu container cần ~30s để khởi tạo
  } else {
    console.error(`\n${db.explain(err)}\nSau khi sửa, chạy "npm run db:reset" để nạp database.`);
    process.exit(1);
  }
}
try {
  await db.load('reset', { waitSeconds });
} catch (err) {
  console.error(`\n${db.explain(err)}\nSau khi sửa, chạy "npm run db:reset" để nạp database.`);
  process.exit(1);
}

console.log('\nCài đặt xong. Chạy "npm run dev" để mở backend (http://localhost:4000) và frontend (http://localhost:5173).');
