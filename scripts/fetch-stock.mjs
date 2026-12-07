import { access, mkdir, readFile, writeFile } from 'node:fs/promises';
import { resolve, dirname, basename } from 'node:path';
import { fileURLToPath } from 'node:url';

const VULCAN_URL = 'https://vulcanvalues.com/fragments/stock';
const BFVALUES_URL = 'https://bloxfruitsvalues.com/stock';
const BROWSER_UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
const HISTORY_RETENTION_DAYS = 10;
const HISTORY_RETENTION_MS = HISTORY_RETENTION_DAYS * 24 * 60 * 60 * 1000;
const MAX_HISTORY_NORMAL = 65;
const MAX_HISTORY_MIRAGE = 130;

const __dirname = dirname(fileURLToPath(import.meta.url));
const ROOT_DIR = resolve(__dirname, '..');
const OUT_PATH = resolve(ROOT_DIR, 'stock.json');
const IMG_DIR = resolve(ROOT_DIR, 'img', 'items');

const RARITY_COLORS = {
  Common: '#8d8d8d',
  Uncommon: '#1fc22d',
  Rare: '#2d6fc2',
  Legendary: '#c22d6f',
  Mythical: '#c27a2d',
};

const ALWAYS_STOCK_STARTERS = new Set(['Rocket', 'Spin']);

function decodeEntities(str) {
  return String(str || '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .trim();
}

function slugifyFruit(name) {
  return String(name || '')
    .toLowerCase()
    .trim()
    .replace(/\s+/g, '-')
    .replace(/[^a-z0-9_-]/g, '');
}

async function fileExists(p) {
  try {
    await access(p);
    return true;
  } catch {
    return false;
  }
}

async function resolveIconForFruit(fruitName, remoteUrl, referer) {
  const slug = slugifyFruit(fruitName);
  if (slug) {
    const slugRel = `./img/items/${slug}.webp`;
    if (await fileExists(resolve(IMG_DIR, `${slug}.webp`))) {
      return slugRel;
    }
  }
  if (!remoteUrl) return '';
  const cleanUrl = remoteUrl.split('?')[0];
  const ext = (basename(cleanUrl).match(/\.[a-z0-9]+$/i) || ['.webp'])[0];
  const fileName = (slug ? `${slug}${ext}` : basename(cleanUrl)).replace(/[^a-zA-Z0-9._-]/g, '');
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
        ...(referer ? { Referer: referer } : {}),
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
    // Ignore icon download errors
  }
  return '';
}

function parsePreviousNames(body) {
  const prevMatch = body.match(/<p[^>]*class="prev"[^>]*>([\s\S]*?)<\/p>/i);
  if (!prevMatch) return [];
  const text = decodeEntities(
    prevMatch[1]
      .replace(/<span[^>]*class="prev-label"[^>]*>[\s\S]*?<\/span>/i, '')
      .replace(/<[^>]+>/g, '')
  );
  if (!text) return [];
  return text
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

function parseVulcanBoard(html, boardId) {
  const sectionRe = new RegExp(
    `<section[^>]*aria-labelledby="${boardId}"[^>]*>([\\s\\S]*?)<\\/section>`,
    'i'
  );
  const sectionMatch = html.match(sectionRe);
  if (!sectionMatch) {
    throw new Error(`Section "${boardId}" not found in Vulcan fragment`);
  }
  const body = sectionMatch[1];

  const countdownMatch = body.match(/data-countdown="([^"]+)"/i);
  const changedMatch = body.match(/data-ago="([^"]+)"/i);
  const previous = parsePreviousNames(body);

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
      const rarity = rarMatch ? decodeEntities(rarMatch[1]) : 'Unknown';
      fruits.push({
        name: decodeEntities(nameMatch[1]),
        rarity,
        color: colorMatch ? colorMatch[1].trim() : RARITY_COLORS[rarity] || '#8d8d8d',
        beli: beliMatch ? decodeEntities(beliMatch[1]) : '',
        robux: robuxMatch ? decodeEntities(robuxMatch[1]) : '',
        image: img,
      });
    }
  }

  return {
    nextReset: countdownMatch ? countdownMatch[1] : null,
    changedAt: changedMatch ? changedMatch[1] : null,
    previous,
    fruits,
  };
}

async function fetchFromVulcan() {
  const res = await fetch(VULCAN_URL, {
    headers: {
      Accept: 'text/html, */*;q=0.8',
      'User-Agent': BROWSER_UA,
      Referer: 'https://vulcanvalues.com/stock',
    },
  });
  if (!res.ok) {
    throw new Error(`Vulcan HTTP ${res.status}`);
  }
  const html = await res.text();
  const normal = parseVulcanBoard(html, 'board-normal');
  const mirage = parseVulcanBoard(html, 'board-mirage');
  return {
    source: 'vulcanvalues.com',
    referer: 'https://vulcanvalues.com/stock',
    normal,
    mirage,
  };
}

function computeChangedAt(nextResetIso, cycleHours) {
  const ts = Date.parse(nextResetIso || '');
  if (!ts) return null;
  return new Date(ts - cycleHours * 3600 * 1000).toISOString();
}

function parseBfvBoard(html, shopId, cycleHours) {
  const sectionRe = new RegExp(
    `<section[^>]*data-shop="${shopId}"[^>]*>([\\s\\S]*?)<\\/section>`,
    'i'
  );
  const sectionMatch = html.match(sectionRe);
  if (!sectionMatch) {
    throw new Error(`Shop "${shopId}" not found in bloxfruitsvalues HTML`);
  }
  const body = sectionMatch[1];

  const dtMatch = body.match(/dateTime="([^"]+)"/i);
  const nextReset = dtMatch ? dtMatch[1] : null;
  const changedAt = computeChangedAt(nextReset, cycleHours);

  const fruits = [];
  const tileRe = /<li\b[^>]*data-testid="dealer-tile"[^>]*>([\s\S]*?)<\/li>/gi;
  let m;
  while ((m = tileRe.exec(body)) !== null) {
    const fullTag = m[0];
    const nameMatch = fullTag.match(/<a[^>]+href="[^"]*\/items\/[^"]+"[^>]*>([^<]+)<\/a>/i);
    if (!nameMatch) continue;
    const name = decodeEntities(nameMatch[1]);
    if (ALWAYS_STOCK_STARTERS.has(name)) continue;

    const rarMatch = fullTag.match(/data-slot="dealer-rarity"[^>]*>(?:<span[^>]*>)?([^<]+)/i);
    const rarity = rarMatch ? decodeEntities(rarMatch[1]) : 'Unknown';
    const priceMatch = fullTag.match(/data-testid="dealer-price"[^>]*>([^<]+)</i);
    const rawPrice = priceMatch ? decodeEntities(priceMatch[1]) : '';
    const beliPart = rawPrice.match(/([\d,]+)\s*Beli/i);
    const robuxPart = rawPrice.match(/([\d,]+)\s*Robux/i);
    const imgMatch = fullTag.match(/<img[^>]+data-testid="stock-image"[^>]+src="([^"]+)"/i);
    let img = imgMatch ? decodeEntities(imgMatch[1]) : '';
    if (img && img.startsWith('/')) {
      img = 'https://bloxfruitsvalues.com' + img;
    }

    fruits.push({
      name,
      rarity,
      color: RARITY_COLORS[rarity] || '#8d8d8d',
      beli: beliPart ? `$${beliPart[1]}` : '',
      robux: robuxPart ? `R$ ${robuxPart[1]}` : '',
      image: img,
    });
  }

  return {
    nextReset,
    changedAt,
    previous: [],
    fruits,
  };
}

async function fetchFromBloxFruitsValues() {
  const res = await fetch(BFVALUES_URL, {
    headers: {
      Accept: 'text/html,application/xhtml+xml,*/*;q=0.8',
      'User-Agent': BROWSER_UA,
    },
  });
  if (!res.ok) {
    throw new Error(`BloxFruitsValues HTTP ${res.status}`);
  }
  const html = await res.text();
  const normal = parseBfvBoard(html, 'blox-fruit-dealer', 4);
  const mirage = parseBfvBoard(html, 'mirage-dealer', 2);
  return {
    source: 'bloxfruitsvalues.com',
    referer: BFVALUES_URL,
    normal,
    mirage,
  };
}

async function localizeImages(board, referer) {
  for (const f of board.fruits) {
    f.image = await resolveIconForFruit(f.name, f.image, referer);
  }
}

function fruitSignature(fruits) {
  if (!Array.isArray(fruits)) return '';
  return fruits
    .map((f) => (typeof f === 'string' ? f : f && f.name) || '')
    .filter(Boolean)
    .sort()
    .join(',');
}

function isWithinRetention(atIso, nowMs) {
  if (!atIso) return true;
  const ts = Date.parse(atIso);
  if (Number.isNaN(ts)) return true;
  return nowMs - ts <= HISTORY_RETENTION_MS;
}

function updateBoardHistory(existingList, prevBoard, nextBoard, cycleHours, maxEntries) {
  const nowMs = Date.now();
  const list = Array.isArray(existingList)
    ? existingList.filter((e) => e && isWithinRetention(e.at, nowMs)).slice(0, maxEntries)
    : [];
  const nextSig = fruitSignature(nextBoard.fruits);
  const prevSig = prevBoard ? fruitSignature(prevBoard.fruits) : '';

  const pushUnique = (entry) => {
    const sig = fruitSignature(entry.fruits);
    if (!sig || sig === nextSig) return;
    if (!isWithinRetention(entry.at, nowMs)) return;
    if (list.length > 0 && fruitSignature(list[0].fruits) === sig) return;
    list.unshift(entry);
  };

  if (prevBoard && prevSig && prevSig !== nextSig) {
    pushUnique({
      at: prevBoard.changedAt || prevBoard.nextReset || new Date(nowMs).toISOString(),
      fruits: prevBoard.fruits.map((f) => ({
        name: f.name,
        rarity: f.rarity || '',
        color: f.color || '#8d8d8d',
        image: f.image || (slugifyFruit(f.name) ? `./img/items/${slugifyFruit(f.name)}.webp` : ''),
      })),
    });
  } else if (list.length === 0 && Array.isArray(nextBoard.previous) && nextBoard.previous.length > 0) {
    const changedTs = Date.parse(nextBoard.changedAt || '');
    const prevAt = changedTs
      ? new Date(changedTs - cycleHours * 3600 * 1000).toISOString()
      : new Date(nowMs).toISOString();
    pushUnique({
      at: prevAt,
      fruits: nextBoard.previous.map((name) => ({
        name,
        rarity: '',
        color: '#8d8d8d',
        image: slugifyFruit(name) ? `./img/items/${slugifyFruit(name)}.webp` : '',
      })),
    });
  }

  return list.filter((e) => isWithinRetention(e.at, nowMs)).slice(0, maxEntries);
}

async function main() {
  const forceSource = process.argv.find((a) => a.startsWith('--source='))?.split('=')[1];
  let result = null;
  const errors = [];

  const providers =
    forceSource === 'bfv'
      ? [fetchFromBloxFruitsValues]
      : forceSource === 'vulcan'
        ? [fetchFromVulcan]
        : [fetchFromVulcan, fetchFromBloxFruitsValues];

  for (const provider of providers) {
    try {
      const candidate = await provider();
      if (candidate.normal.fruits.length > 0 || candidate.mirage.fruits.length > 0) {
        result = candidate;
        break;
      }
      errors.push(`${candidate.source}: 0 fruits parsed`);
    } catch (err) {
      errors.push(err.message);
    }
  }

  if (!result) {
    throw new Error(`All providers failed -> ${errors.join(' | ')}`);
  }

  if (errors.length > 0) {
    console.warn(`[fetch-stock] Primary fallback triggered (${errors.join(' | ')})`);
  }

  await localizeImages(result.normal, result.referer);
  await localizeImages(result.mirage, result.referer);

  let prevObj = null;
  try {
    const prevRaw = await readFile(OUT_PATH, 'utf8');
    prevObj = JSON.parse(prevRaw);
  } catch {
    // First run or missing file
  }

  const nextHistory = {
    normal: updateBoardHistory(prevObj?.history?.normal, prevObj?.normal, result.normal, 4, MAX_HISTORY_NORMAL),
    mirage: updateBoardHistory(prevObj?.history?.mirage, prevObj?.mirage, result.mirage, 2, MAX_HISTORY_MIRAGE),
  };

  const prevComparable = prevObj
    ? JSON.stringify({
        normal: prevObj.normal && prevObj.normal.fruits,
        mirage: prevObj.mirage && prevObj.mirage.fruits,
        nReset: prevObj.normal && prevObj.normal.nextReset,
        mReset: prevObj.mirage && prevObj.mirage.nextReset,
        history: prevObj.history || null,
      })
    : '';

  const nextComparable = JSON.stringify({
    normal: result.normal.fruits,
    mirage: result.mirage.fruits,
    nReset: result.normal.nextReset,
    mReset: result.mirage.nextReset,
    history: nextHistory,
  });

  if (prevComparable === nextComparable) {
    console.log(
      `No stock change [${result.source}] (Normal: ${result.normal.fruits.length}, Mirage: ${result.mirage.fruits.length})`
    );
    return;
  }

  const finalObj = {
    updatedAt: new Date().toISOString(),
    source: result.source,
    normal: result.normal,
    mirage: result.mirage,
    history: nextHistory,
  };

  await writeFile(OUT_PATH, JSON.stringify(finalObj, null, 2) + '\n', 'utf8');
  console.log(
    `Updated stock.json [${result.source}] -> Normal: ${result.normal.fruits.map((f) => f.name).join(', ')} | Mirage: ${result.mirage.fruits.map((f) => f.name).join(', ')} | History: N=${nextHistory.normal.length}, M=${nextHistory.mirage.length}`
  );
}

main().catch((err) => {
  console.error('[fetch-stock] Failed:', err.message);
  process.exit(1);
});
