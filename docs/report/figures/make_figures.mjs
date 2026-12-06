// Sinh sơ đồ lược đồ quan hệ (từ sql/01_schema.sql) và sơ đồ kiến trúc, xuất DOT + PNG.
// Chạy: npm i @viz-js/viz @resvg/resvg-js && node docs/report/figures/make_figures.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { instance } from '@viz-js/viz';
import { Resvg } from '@resvg/resvg-js';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('../../../', import.meta.url)).split('\\').join('/').replace(/\/$/, '');
const OUT = `${ROOT}/docs/report/figures`;
const sql = readFileSync(`${ROOT}/sql/01_schema.sql`, 'utf8');

const tables = new Map();
const tableRe = /CREATE TABLE (\w+) \(([\s\S]*?)\n\);/g;
let m;
while ((m = tableRe.exec(sql))) {
  const [, name, body] = m;
  const t = { name, cols: [], pk: new Set(), fks: [] };
  for (const raw of body.replace(/\n\s+REFERENCES/g, ' REFERENCES').split('\n')) {
    const line = raw.trim().replace(/,$/, '');
    if (!line) continue;
    let mm;
    if ((mm = line.match(/^PRIMARY KEY \(([^)]+)\)/))) {
      mm[1].split(',').forEach((c) => t.pk.add(c.trim()));
    } else if ((mm = line.match(/FOREIGN KEY \(([^)]+)\)\s+REFERENCES (\w+)\(([^)]+)\)/))) {
      t.fks.push({ cols: mm[1].split(',').map((s) => s.trim()), ref: mm[2] });
    } else if (/^(CONSTRAINT|UNIQUE|KEY|REFERENCES|\(|OR\b)/.test(line)) {
      // ràng buộc khác, bỏ qua
    } else if ((mm = line.match(/^(\w+)\s+([A-Z]+(?:\(\d+(?:,\d+)?\))?)/))) {
      t.cols.push({ name: mm[1], type: mm[2] });
      if (/PRIMARY KEY/.test(line)) t.pk.add(mm[1]);
    }
  }
  tables.set(name, t);
}
const alterRe = /ALTER TABLE (\w+)\s+ADD CONSTRAINT \w+ FOREIGN KEY \(([^)]+)\) REFERENCES (\w+)\(([^)]+)\)/g;
while ((m = alterRe.exec(sql))) {
  tables.get(m[1]).fks.push({ cols: m[2].split(',').map((s) => s.trim()), ref: m[3] });
}

const fkCount = [...tables.values()].reduce((n, t) => n + t.fks.length, 0);
console.log(`tables=${tables.size} fks=${fkCount}`);

const groups = {
  'Tài khoản, rạp, nhân sự': ['USER_ACCOUNT', 'CUSTOMER', 'ADMIN', 'STAFF', 'MEMBERSHIP_TIER', 'CINEMA'],
  'Phim': ['MOVIE', 'GENRE', 'MOVIE_GENRE', 'MOVIE_ACTOR', 'REVIEW'],
  'Phòng, ghế, suất chiếu, giá': ['SCREENING_ROOM', 'SEAT', 'SEAT_TYPE', 'SHOWTIME', 'SHOWTIME_SEAT', 'TICKET_TYPE', 'PRICE_RULE'],
  'Đơn hàng, thanh toán, ưu đãi': ['BOOKING', 'TICKET', 'PAYMENT', 'PRODUCT', 'BOOKING_PRODUCT', 'VOUCHER', 'TIER_VOUCHER', 'BOOKING_VOUCHER', 'POINT_HISTORY']
};
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

function nodeLabel(t) {
  const fkCols = new Set(t.fks.flatMap((f) => f.cols));
  const rows = t.cols
    .filter((c) => t.pk.has(c.name) || fkCols.has(c.name))
    .map((c) => {
      const isPk = t.pk.has(c.name);
      const isFk = fkCols.has(c.name);
      const text = isPk ? `<U>${esc(c.name)}</U>` : esc(c.name);
      const tag = [isPk ? 'PK' : '', isFk ? 'FK' : ''].filter(Boolean).join(',');
      return `<TR><TD ALIGN="LEFT">${text}</TD><TD ALIGN="RIGHT"><FONT POINT-SIZE="9" COLOR="#555555">${tag}</FONT></TD></TR>`;
    });
  const others = t.cols.length - rows.length;
  if (others > 0) rows.push(`<TR><TD ALIGN="LEFT" COLSPAN="2"><I><FONT POINT-SIZE="9" COLOR="#555555">+ ${others} thuộc tính khác</FONT></I></TD></TR>`);
  return `<<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="3" COLOR="#404040">` +
    `<TR><TD COLSPAN="2" BGCOLOR="#E7E6E6"><B>${t.name}</B></TD></TR>${rows.join('')}</TABLE>>`;
}

let dot = 'digraph schema {\n  graph [rankdir=LR, fontname="Times New Roman", fontsize=12, nodesep=0.25, ranksep=0.9, splines=true, compound=true];\n' +
  '  node [shape=plain, fontname="Times New Roman", fontsize=11];\n  edge [color="#666666", arrowsize=0.6, arrowhead=normal];\n';
let gi = 0;
for (const [label, names] of Object.entries(groups)) {
  dot += `  subgraph cluster_${gi++} {\n    label="${label}"; style="dashed"; color="#999999"; fontsize=12;\n`;
  for (const n of names) dot += `    ${n} [label=${nodeLabel(tables.get(n))}];\n`;
  dot += '  }\n';
}
const grouped = new Set(Object.values(groups).flat());
for (const n of tables.keys()) if (!grouped.has(n)) throw new Error(`Bảng chưa xếp nhóm: ${n}`);
for (const t of tables.values()) for (const f of t.fks) dot += `  ${t.name} -> ${f.ref};\n`;
dot += '}\n';

const arch = `digraph arch {
  graph [rankdir=TB, fontname="Times New Roman", fontsize=12, nodesep=0.4, ranksep=0.45];
  node [shape=box, style="rounded", fontname="Times New Roman", fontsize=11, color="#404040", margin="0.15,0.08"];
  edge [fontname="Times New Roman", fontsize=10, color="#555555", arrowsize=0.7];
  browser [label="Trình duyệt\\nReact 18 + Ant Design\\n(Vite, cổng 5173)"];
  proxy [label="Vite dev proxy\\n/api → localhost:4000"];
  api [label=<<B>Backend Express</B> (cổng 4000)<BR/>Routes: kiểm tra tham số HTTP<BR/>Repositories: CALL / SELECT<BR/>SqlErrorMapper: 1644 → HTTP 400>];
  db [label=<<B>MySQL 8.0 – cgv_db</B><BR/>27 bảng, 43 CHECK, 40 FK<BR/>sp_ThemPhim, sp_SuaPhim, sp_XoaPhim<BR/>sp_SearchMovies, sp_ThongKeLapDayGhe<BR/>fn_GiaVeApDung, fn_AvailablePoints<BR/>6 trigger>];
  browser -> proxy [label="HTTP JSON"];
  proxy -> api;
  api -> db [label="mysql2 pool\\n(charset utf8mb4)"];
  db -> api [label="result set /\\nSIGNAL 45000", style=dashed];
}
`;

const viz = await instance();
for (const [name, src, width] of [['schema_diagram', dot, 3400], ['architecture', arch, 1400]]) {
  writeFileSync(`${OUT}/${name}.dot`, src);
  const svg = viz.renderString(src, { format: 'svg', engine: 'dot' });
  const png = new Resvg(svg, {
    fitTo: { mode: 'width', value: width },
    background: 'white',
    font: { loadSystemFonts: true, defaultFontFamily: 'Times New Roman' }
  }).render().asPng();
  writeFileSync(`${OUT}/${name}.png`, png);
  console.log(name, png.length);
}
