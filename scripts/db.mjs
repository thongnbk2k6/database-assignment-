#!/usr/bin/env node
// Nạp các file sql/*.sql vào MySQL bằng mysql2 của backend: chạy được với
// MySQL cài trên máy lẫn container Docker, không cần Docker hay mysql CLI.
// Kết nối lấy từ backend/.env (DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, DB_NAME).
//
//   node scripts/db.mjs reset    xóa và tạo lại cgv_db từ toàn bộ sql/*.sql
//   node scripts/db.mjs reload   chỉ nạp lại procedure/trigger/function (03 trở đi), giữ dữ liệu
//   node scripts/db.mjs check    kiểm tra MySQL đang chạy và đã có cgv_db

import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const ROOT = resolve(fileURLToPath(import.meta.url), '../..');
const SQL_DIR = join(ROOT, 'sql');
const BACKEND = join(ROOT, 'backend');

function backendRequire(name) {
  try {
    return createRequire(join(BACKEND, 'package.json'))(name);
  } catch {
    throw new Error(`Chưa cài thư viện của backend (thiếu "${name}"). Chạy "npm run setup" hoặc "npm install" ở thư mục gốc.`);
  }
}

export function dbConfig() {
  const envFile = join(BACKEND, '.env');
  const env = existsSync(envFile) ? backendRequire('dotenv').parse(readFileSync(envFile)) : {};
  return {
    host: env.DB_HOST || 'localhost',
    port: Number(env.DB_PORT) || 3306,
    user: env.DB_USER || 'root',
    password: env.DB_PASSWORD ?? 'root',
    database: env.DB_NAME || 'cgv_db'
  };
}

/** Tách file SQL thành từng câu lệnh, hiểu chỉ thị DELIMITER của mysql CLI (cùng quy tắc với tests/run_price_rule.py). */
export function splitStatements(source) {
  let delimiter = ';';
  let buffer = [];
  const statements = [];
  for (let line of source.split(/\r?\n/)) {
    // Bỏ comment "--" nằm ngoài chuỗi ký tự
    let quote = null;
    let escaped = false;
    for (let i = 0; i < line.length; i++) {
      const c = line[i];
      if (escaped) escaped = false;
      else if (quote && c === '\\') escaped = true;
      else if (c === "'" || c === '"' || c === '`') {
        if (quote === c) quote = null;
        else if (!quote) quote = c;
      } else if (!quote && line.startsWith('--', i)) {
        line = line.slice(0, i);
        break;
      }
    }
    if (!line.trim()) continue;
    if (/^DELIMITER\s+/i.test(line.trim())) {
      if (buffer.length) throw new Error('Câu lệnh chưa kết thúc trước DELIMITER');
      delimiter = line.trim().split(/\s+/)[1];
      continue;
    }
    buffer.push(line);
    if (line.trimEnd().endsWith(delimiter)) {
      statements.push(buffer.join('\n').trimEnd().slice(0, -delimiter.length));
      buffer = [];
    }
  }
  if (buffer.length) throw new Error('Câu lệnh cuối file chưa kết thúc');
  return statements;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const NOT_UP = new Set(['ECONNREFUSED', 'ECONNRESET', 'ETIMEDOUT', 'PROTOCOL_CONNECTION_LOST']);

/** Mở kết nối (không chọn database). Nếu MySQL chưa nhận kết nối thì thử lại trong waitSeconds giây. */
export async function connect({ waitSeconds = 0 } = {}) {
  const mysql = backendRequire('mysql2/promise');
  const { database, ...cfg } = dbConfig();
  const deadline = Date.now() + waitSeconds * 1000;
  for (;;) {
    try {
      return await mysql.createConnection({ ...cfg, charset: 'utf8mb4', connectTimeout: 5000 });
    } catch (err) {
      if (!NOT_UP.has(err.code) || Date.now() >= deadline) {
        err.notUp = NOT_UP.has(err.code);
        throw err;
      }
      await sleep(2000);
    }
  }
}

export function explain(err) {
  const { host, port, user } = dbConfig();
  if (err.notUp) {
    return `Không kết nối được MySQL tại ${host}:${port}.\n` +
      '  - Dùng Docker: chạy "npm run db:up" (hoặc "docker compose up -d").\n' +
      '  - Dùng MySQL cài trên máy: bật service (Windows: MySQL80) rồi chạy lại.';
  }
  if (err.code === 'ER_ACCESS_DENIED_ERROR') {
    return `MySQL từ chối user "${user}". Sửa DB_USER / DB_PASSWORD trong backend/.env.`;
  }
  return err.message;
}

export function sqlFiles(mode) {
  const files = readdirSync(SQL_DIR).filter((f) => /^\d+_.*\.sql$/.test(f)).sort();
  // reload bỏ qua 01_schema và 02_seed để không xóa dữ liệu
  return mode === 'reload' ? files.filter((f) => parseInt(f, 10) >= 3) : files;
}

export async function load(mode, { waitSeconds = 0 } = {}) {
  const { database } = dbConfig();
  const conn = await connect({ waitSeconds });
  try {
    if (mode === 'reload') {
      const [rows] = await conn.query('SHOW DATABASES LIKE ?', [database]);
      if (!rows.length) throw new Error(`Chưa có database ${database}. Chạy "npm run db:reset" trước.`);
      await conn.query(`USE \`${database}\``);
    }
    for (const file of sqlFiles(mode)) {
      process.stdout.write(`  ${file} ... `);
      const statements = splitStatements(readFileSync(join(SQL_DIR, file), 'utf8'));
      for (const sql of statements) {
        try {
          await conn.query(sql);
        } catch (err) {
          console.log('LỖI');
          throw new Error(`${file}: ${err.message}\n--- câu lệnh ---\n${sql.slice(0, 400)}`);
        }
      }
      console.log(`OK (${statements.length} lệnh)`);
    }
  } finally {
    await conn.end();
  }
}

export async function check() {
  const { database } = dbConfig();
  const conn = await connect();
  try {
    const [rows] = await conn.query('SHOW DATABASES LIKE ?', [database]);
    if (!rows.length) throw new Error(`MySQL đang chạy nhưng chưa có database ${database}. Chạy "npm run db:reset".`);
  } finally {
    await conn.end();
  }
}

async function main(mode) {
  const { host, port, database } = dbConfig();
  try {
    if (mode === 'check') {
      await check();
      console.log(`MySQL ${host}:${port} sẵn sàng, có database ${database}.`);
    } else if (mode === 'reset' || mode === 'reload') {
      console.log(mode === 'reset'
        ? `Tạo lại ${database} trên ${host}:${port} (dữ liệu cũ sẽ bị xóa):`
        : `Nạp lại procedure/trigger/function vào ${database} trên ${host}:${port}:`);
      await load(mode, { waitSeconds: 60 });
      console.log('Xong.');
    } else {
      console.error('Cách dùng: node scripts/db.mjs <reset|reload|check>');
      process.exitCode = 2;
    }
  } catch (err) {
    console.error(`\n${explain(err)}`);
    process.exitCode = 1;
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  await main(process.argv[2]);
}
