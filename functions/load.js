// Cloudflare Pages Function: GET /load
// Configure in Cloudflare Pages -> Settings -> Variables and Secrets (Secret):
//   SCRIPT_RAW_URL = https://raw.githubusercontent.com/<user>/<repo>/main/blox.luau
//   GH_TOKEN       = (optional) Fine-grained GitHub PAT (Contents: Read-only) if script repo is Private

const BROWSER_UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

function isBrowserNavigation(request) {
  const mode = (request.headers.get('Sec-Fetch-Mode') || '').toLowerCase();
  const dest = (request.headers.get('Sec-Fetch-Dest') || '').toLowerCase();
  if (mode === 'navigate' || dest === 'document') return true;
  const accept = (request.headers.get('Accept') || '').toLowerCase();
  const ua = request.headers.get('User-Agent') || '';
  return accept.includes('text/html') && !/roblox/i.test(ua);
}

export function onRequestOptions() {
  return new Response(null, {
    status: 204,
    headers: {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
    },
  });
}

export async function onRequestGet(context) {
  const { request, env } = context;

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
    console.error(JSON.stringify({ message: 'pages_load_unconfigured' }));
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
      cf: hasToken ? { cacheTtl: 0 } : { cacheTtl: 60, cacheEverything: true },
    });
    if (!res.ok) {
      console.error(JSON.stringify({ message: 'pages_load_upstream_error', status: res.status }));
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
    console.error(JSON.stringify({ message: 'pages_load_fetch_failed', error: err.message }));
    return new Response('-- Script service unavailable', {
      status: 502,
      headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' },
    });
  }
}

export function onRequest() {
  return new Response('Method not allowed', {
    status: 405,
    headers: { 'Content-Type': 'text/plain; charset=utf-8' },
  });
}
