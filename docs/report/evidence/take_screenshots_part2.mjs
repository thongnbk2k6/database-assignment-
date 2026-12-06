import puppeteer from 'puppeteer-core';
const OUT = process.argv[2];
const BASE = 'http://127.0.0.1:5273';
const browser = await puppeteer.launch({
  executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe',
  headless: true, args: ['--lang=vi-VN']
});
const page = await browser.newPage();
await page.setViewport({ width: 1440, height: 1000, deviceScaleFactor: 1.5 });
const apiLog = [];
page.on('response', (r) => { if (r.url().includes('/api/')) apiLog.push(`${r.status()} ${r.request().method()} ${r.url().replace(BASE, '')}`); });
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
async function clickText(sel, text) {
  const ok = await page.evaluate((sel, text) => {
    const els = [...document.querySelectorAll(sel)].filter((e) => e.offsetParent !== null && e.textContent.trim() === text);
    if (!els.length) return false; els[0].scrollIntoView({ block: 'center' }); els[0].click(); return true;
  }, sel, text);
  if (!ok) throw new Error(`Không thấy "${text}" (${sel})`);
}
async function openSelect(placeholder) {
  const ok = await page.evaluate((ph) => {
    const s = [...document.querySelectorAll('.ant-select')].find((e) => e.offsetParent !== null && e.textContent.includes(ph));
    if (!s) return false; s.querySelector('.ant-select-selector').dispatchEvent(new MouseEvent('mousedown', { bubbles: true })); return true;
  }, placeholder);
  if (!ok) throw new Error(`Không thấy select "${placeholder}"`);
  await wait(400);
}
async function pickOption(text) {
  await page.waitForFunction((t) => [...document.querySelectorAll('.ant-select-dropdown:not(.ant-select-dropdown-hidden) .ant-select-item-option')].some((e) => e.textContent.trim() === t), { timeout: 10000 }, text);
  await page.evaluate((t) => {
    const e = [...document.querySelectorAll('.ant-select-dropdown:not(.ant-select-dropdown-hidden) .ant-select-item-option')].find((x) => x.textContent.trim() === t);
    e.dispatchEvent(new MouseEvent('mousedown', { bubbles: true })); e.click();
  }, text);
  await wait(400);
}
async function shot(name) { await wait(900); await page.screenshot({ path: `${OUT}/${name}.png` }); console.log('shot', name); }

// 3. Tra cứu suất chiếu: rạp Vincom Đồng Khởi, 07/11, suất 19:00
await page.goto(`${BASE}/showtimes`, { waitUntil: 'networkidle0' });
await wait(600);
await clickText('button', 'Tìm kiếm'); await page.waitForNetworkIdle(); await wait(500);
await clickText('button, .ant-tag, div, span', '19:00');
await page.waitForNetworkIdle(); await shot('showtime_detail');

// 4. Thống kê tháng 11/2026 (mặc định), rồi ngưỡng 10%
await page.goto(`${BASE}/statistics`, { waitUntil: 'networkidle0' });
await shot('statistics');
await page.type('input[placeholder="Ví dụ: 10"]', '10');
await clickText('button', 'Xem thống kê'); await page.waitForNetworkIdle(); await shot('statistics_having');

console.log(apiLog.join('\n'));
await browser.close();
