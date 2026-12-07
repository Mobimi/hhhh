import { access, mkdir, readFile, writeFile } from 'node:fs/promises';
import { resolve, dirname, basename } from 'node:path';
import { fileURLToPath } from 'node:url';

const SOURCE_URL = 'https://vulcanvalues.com/fragments/stock';
const BROWSER_UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
const __dirname = dirname(fileURLToPath(import.meta.url));
const ROOT_DIR = resolve(__dirname, '..');
const OUT_PATH = resolve(ROOT_DIR, 'stock.json');
const IMG_DIR = resolve(ROOT_DIR, 'img', 'items');

function decodeEntities(str) {
  return String(str || '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .trim();
}

async function fileExists(p) {
  try {
    await access(p);
    return true;
  } catch {
    return false;
  }
}

async function ensureLocalImage(remoteUrl) {
  if (!remoteUrl) return '';
  const cleanUrl = remoteUrl.split('?')[0];
  const fileName = basename(cleanUrl).replace(/[^a-zA-Z0-9._-]/g, '');
  if (!fileName) return '';

  const localAbs = resolve(IMG_DIR, fileName);
  const localRel = `./img/items/${fileName}`;

  if (await fileExists(localAbs)) {
    return localRel;
  }

  try {
    const res = await fetch(remoteUrl, {
      headers: {
        'User-Agent': BROWSER_UA,
        Referer: 'https://vulcanvalues.com/stock',
      },
    });
    if (!res.ok) return '';
    const buf = Buffer.from(await res.arrayBuffer());
    if (buf.length > 0) {
      await mkdir(IMG_DIR, { recursive: true });
      await writeFile(localAbs, buf);
      return localRel;
    }
  } catch {
    // Ignore single icon download failure
  }
  return '';
}

function parseBoard(html, boardId) {
  const sectionRe = new RegExp(
    `<section[^>]*aria-labelledby="${boardId}"[^>]*>([\\s\\S]*?)<\\/section>`,
    'i'
  );
  const sectionMatch = html.match(sectionRe);
  if (!sectionMatch) {
    throw new Error(`Section "${boardId}" not found in fragment`);
  }
  const body = sectionMatch[1];

  const countdownMatch = body.match(/data-countdown="([^"]+)"/i);
  const changedMatch = body.match(/data-ago="([^"]+)"/i);

  const fruits = [];
  const tileRe = /<a\b[^>]*class="[^"]*\btile\b[^"]*"[^>]*>([\s\S]*?)<\/a>/gi;
  let m;
  while ((m = tileRe.exec(body)) !== null) {
    const fullTag = m[0];
    const inner = m[1];
    const colorMatch = fullTag.match(/--rc:\s*([^;"]+)/i);
    const imgMatch = inner.match(/<img[^>]+src="([^"]+)"/i);
    const nameMatch = inner.match(/class="tile-name"[^>]*>([^<]+)</i);
    const rarMatch = inner.match(/class="tile-rar"[^>]*>([^<]+)</i);
    const beliMatch = inner.match(/class="tile-price"[^>]*>([^<]+)</i);
    const robuxMatch = inner.match(/class="tile-price\s+tile-robux"[^>]*>([^<]+)</i);

    if (nameMatch) {
      let img = imgMatch ? decodeEntities(imgMatch[1]) : '';
      if (img && img.startsWith('/')) {
        img = 'https://vulcanvalues.com' + img;
      }
      fruits.push({
        name: decodeEntities(nameMatch[1]),
        rarity: rarMatch ? decodeEntities(rarMatch[1]) : 'Unknown',
        color: colorMatch ? colorMatch[1].trim() : '#8d8d8d',
        beli: beliMatch ? decodeEntities(beliMatch[1]) : '',
        robux: robuxMatch ? decodeEntities(robuxMatch[1]) : '',
        image: img,
      });
    }
  }

  return {
    nextReset: countdownMatch ? countdownMatch[1] : null,
    changedAt: changedMatch ? changedMatch[1] : null,
    fruits,
  };
}

async function localizeImages(board) {
  for (const f of board.fruits) {
    if (f.image && f.image.startsWith('http')) {
      const localRel = await ensureLocalImage(f.image);
      if (localRel) f.image = localRel;
    }
  }
}

async function main() {
  const res = await fetch(SOURCE_URL, {
    headers: {
      Accept: 'text/html, */*;q=0.8',
      'User-Agent': BROWSER_UA,
      Referer: 'https://vulcanvalues.com/stock',
    },
  });
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} fetching ${SOURCE_URL}`);
  }
  const html = await res.text();
  const normal = parseBoard(html, 'board-normal');
  const mirage = parseBoard(html, 'board-mirage');

  if (normal.fruits.length === 0 && mirage.fruits.length === 0) {
    throw new Error('Parsed 0 fruits from both Normal and Mirage boards; aborting write');
  }

  // Self-host fruit icons under ./img/items/ to avoid CORP: same-origin block on GitHub Pages
  await localizeImages(normal);
  await localizeImages(mirage);

  const nextPayload = {
    source: 'vulcanvalues.com',
    normal,
    mirage,
  };

  let prevComparable = '';
  try {
    const prevRaw = await readFile(OUT_PATH, 'utf8');
    const prevObj = JSON.parse(prevRaw);
    prevComparable = JSON.stringify({
      source: prevObj.source,
      normal: prevObj.normal,
      mirage: prevObj.mirage,
    });
  } catch {
    // First run or missing file
  }

  const nextComparable = JSON.stringify(nextPayload);
  if (prevComparable === nextComparable) {
    console.log(
      `No stock change (Normal: ${normal.fruits.length}, Mirage: ${mirage.fruits.length})`
    );
    return;
  }

  const finalObj = {
    updatedAt: new Date().toISOString(),
    ...nextPayload,
  };

  await writeFile(OUT_PATH, JSON.stringify(finalObj, null, 2) + '\n', 'utf8');
  console.log(
    `Updated stock.json -> Normal: ${normal.fruits.map((f) => f.name).join(', ')} | Mirage: ${mirage.fruits.map((f) => f.name).join(', ')}`
  );
}

main().catch((err) => {
  console.error('[fetch-stock] Failed:', err.message);
  process.exit(1);
});
