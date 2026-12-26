// Block direct public downloads of raw *.luau files hosted alongside the site on Cloudflare Pages
export function onRequest(context) {
  const { pathname } = new URL(context.request.url);
  if (pathname.toLowerCase().endsWith('.luau')) {
    return new Response('Not found', {
      status: 404,
      headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' },
    });
  }
  return context.next();
}
