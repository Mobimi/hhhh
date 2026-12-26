// Blox Fruits Live Stock & Masked Script Proxy — Cloudflare Worker (Zero-dependency, Free Tier)
// Deploy: Cloudflare Dashboard -> Workers & Pages -> Create/Edit Worker -> Paste this file -> Deploy
// Secrets (Settings -> Variables and Secrets):
//   SCRIPT_RAW_URL = https://raw.githubusercontent.com/<user>/<repo>/main/blox.luau
//   GH_TOKEN       = (optional) Fine-grained GitHub PAT with Contents: Read-only when repo is Private

const VULCAN_URL = 'https://vulcanvalues.com/fragments/stock';
const BFVALUES_URL = 'https://bloxfruitsvalues.com/stock';
const BROWSER_UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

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

function localIcon(name) {
  const slug = slugifyFruit(name);
  return slug ? `./img/items/${slug}.webp` : '';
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
    throw new Error(`Section "${boardId}" not found`);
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
    const nameMatch = inner.match(/class="tile-name"[^>]*>([^<]+)</i);
    const rarMatch = inner.match(/class="tile-rar"[^>]*>([^<]+)</i);
    const beliMatch = inner.match(/class="tile-price"[^>]*>([^<]+)</i);
    const robuxMatch = inner.match(/class="tile-price\s+tile-robux"[^>]*>([^<]+)</i);

    if (nameMatch) {
      const name = decodeEntities(nameMatch[1]);
      const rarity = rarMatch ? decodeEntities(rarMatch[1]) : 'Unknown';
      fruits.push({
        name,
        rarity,
        color: colorMatch ? colorMatch[1].trim() : RARITY_COLORS[rarity] || '#8d8d8d',
        beli: beliMatch ? decodeEntities(beliMatch[1]) : '',
        robux: robuxMatch ? decodeEntities(robuxMatch[1]) : '',
        image: localIcon(name),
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

function parseBfvBoard(html, shopId, cycleHours) {
  const sectionRe = new RegExp(
    `<section[^>]*data-shop="${shopId}"[^>]*>([\\s\\S]*?)<\\/section>`,
    'i'
  );
  const sectionMatch = html.match(sectionRe);
  if (!sectionMatch) {
    throw new Error(`Shop "${shopId}" not found`);
  }
  const body = sectionMatch[1];
  const dtMatch = body.match(/dateTime="([^"]+)"/i);
  const nextReset = dtMatch ? dtMatch[1] : null;
  const ts = Date.parse(nextReset || '');
  const changedAt = ts ? new Date(ts - cycleHours * 3600 * 1000).toISOString() : null;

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

    fruits.push({
      name,
      rarity,
      color: RARITY_COLORS[rarity] || '#8d8d8d',
      beli: beliPart ? `$${beliPart[1]}` : '',
      robux: robuxPart ? `R$ ${robuxPart[1]}` : '',
      image: localIcon(name),
    });
  }

  return { nextReset, changedAt, previous: [], fruits };
}

async function fetchLiveStock() {
  const errors = [];

  try {
    const res = await fetch(VULCAN_URL, {
      headers: {
        Accept: 'text/html, */*;q=0.8',
        'User-Agent': BROWSER_UA,
        Referer: 'https://vulcanvalues.com/stock',
      },
      cf: { cacheTtl: 15, cacheEverything: true },
    });
    if (!res.ok) throw new Error(`Vulcan HTTP ${res.status}`);
    const html = await res.text();
    const normal = parseVulcanBoard(html, 'board-normal');
    const mirage = parseVulcanBoard(html, 'board-mirage');
    if (normal.fruits.length > 0 || mirage.fruits.length > 0) {
      return {
        updatedAt: new Date().toISOString(),
        source: 'vulcanvalues.com (worker)',
        normal,
        mirage,
      };
    }
    errors.push('vulcan: 0 fruits');
  } catch (err) {
    errors.push(err.message);
  }

  try {
    const res = await fetch(BFVALUES_URL, {
      headers: {
        Accept: 'text/html,application/xhtml+xml,*/*;q=0.8',
        'User-Agent': BROWSER_UA,
      },
      cf: { cacheTtl: 15, cacheEverything: true },
    });
    if (!res.ok) throw new Error(`BFV HTTP ${res.status}`);
    const html = await res.text();
    const normal = parseBfvBoard(html, 'blox-fruit-dealer', 4);
    const mirage = parseBfvBoard(html, 'mirage-dealer', 2);
    if (normal.fruits.length > 0 || mirage.fruits.length > 0) {
      return {
        updatedAt: new Date().toISOString(),
        source: 'bloxfruitsvalues.com (worker)',
        normal,
        mirage,
      };
    }
    errors.push('bfv: 0 fruits');
  } catch (err) {
    errors.push(err.message);
  }

  throw new Error(errors.join(' | '));
}

function corsHeaders(extra = {}) {
  return {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
    ...extra,
  };
}

function isBrowserNavigation(request) {
  const mode = (request.headers.get('Sec-Fetch-Mode') || '').toLowerCase();
  const dest = (request.headers.get('Sec-Fetch-Dest') || '').toLowerCase();
  if (mode === 'navigate' || dest === 'document') return true;
  const accept = (request.headers.get('Accept') || '').toLowerCase();
  const ua = request.headers.get('User-Agent') || '';
  return accept.includes('text/html') && !/roblox/i.test(ua);
}

async function handleScriptProxy(request, env) {
  if (isBrowserNavigation(request)) {
    return new Response('Access denied.', {
      status: 403,
      headers: {
        'Content-Type': 'text/plain; charset=utf-8',
        'Cache-Control': 'no-store',
        'X-Robots-Tag': 'noindex, nofollow',
      },
    });
  }

  const rawUrl = env && typeof env.SCRIPT_RAW_URL === 'string' ? env.SCRIPT_RAW_URL.trim() : '';
  if (!rawUrl) {
    console.error(JSON.stringify({ message: 'script_proxy_unconfigured' }));
    return new Response('-- Script endpoint not configured', {
      status: 503,
      headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' },
    });
  }

  const upstreamHeaders = { 'User-Agent': BROWSER_UA };
  const hasToken = Boolean(env && typeof env.GH_TOKEN === 'string' && env.GH_TOKEN.trim());
  if (hasToken) {
    upstreamHeaders.Authorization = `Bearer ${env.GH_TOKEN.trim()}`;
  }
  if (/api\.github\.com/i.test(rawUrl)) {
    upstreamHeaders.Accept = 'application/vnd.github.raw+json';
  }

  try {
    const res = await fetch(rawUrl, {
      headers: upstreamHeaders,
      redirect: 'follow',
      // Never edge-cache authenticated private-repo responses
      cf: hasToken ? { cacheTtl: 0 } : { cacheTtl: 60, cacheEverything: true },
    });
    if (!res.ok) {
      console.error(JSON.stringify({ message: 'script_upstream_error', status: res.status }));
      return new Response('-- Failed to load script', {
        status: 502,
        headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' },
      });
    }
    return new Response(res.body, {
      status: 200,
      headers: {
        'Content-Type': 'text/plain; charset=utf-8',
        'Cache-Control': 'no-store',
        'X-Content-Type-Options': 'nosniff',
        'X-Robots-Tag': 'noindex, nofollow',
      },
    });
  } catch (err) {
    console.error(JSON.stringify({ message: 'script_fetch_failed', error: err.message }));
    return new Response('-- Script service unavailable', {
      status: 502,
      headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' },
    });
  }
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }
    if (request.method !== 'GET') {
      return new Response(JSON.stringify({ error: 'Method not allowed' }), {
        status: 405,
        headers: corsHeaders({ 'Content-Type': 'application/json; charset=utf-8' }),
      });
    }

    const { pathname } = new URL(request.url);
    if (pathname === '/load' || pathname === '/load/') {
      return handleScriptProxy(request, env);
    }

    try {
      const payload = await fetchLiveStock();
      return new Response(JSON.stringify(payload), {
        status: 200,
        headers: corsHeaders({
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': 'public, max-age=15, s-maxage=15',
        }),
      });
    } catch (err) {
      console.error(JSON.stringify({ message: 'stock_fetch_failed', error: err.message }));
      return new Response(JSON.stringify({ error: err.message }), {
        status: 502,
        headers: corsHeaders({
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': 'no-store',
        }),
      });
    }
  },
};
