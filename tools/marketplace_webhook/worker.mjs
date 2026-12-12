const actions = new Set(['purchased', 'cancelled', 'changed', 'pending_change', 'pending_change_cancelled']);
const encoder = new TextEncoder();

export default {
  async fetch(request, env) {
    if (new URL(request.url).pathname !== '/marketplace') return new Response(null, {status: 404});
    if (request.method !== 'POST') return new Response(null, {status: 405, headers: {Allow: 'POST'}});
    if (!env.WEBHOOK_SECRET) return new Response(null, {status: 503});
    const signature = request.headers.get('x-hub-signature-256') ?? '';
    if (!/^sha256=[0-9a-f]{64}$/.test(signature)) return new Response(null, {status: 401});
    const bytes = await request.arrayBuffer();
    const key = await crypto.subtle.importKey('raw', encoder.encode(env.WEBHOOK_SECRET), {name: 'HMAC', hash: 'SHA-256'}, false, ['verify']);
    const digest = Uint8Array.from(signature.slice(7).match(/../g), hex => parseInt(hex, 16));
    if (!await crypto.subtle.verify('HMAC', key, digest, bytes)) return new Response(null, {status: 401});
    const event = request.headers.get('x-github-event');
    if (event === 'ping') return new Response(null, {status: 204});
    if (event !== 'marketplace_purchase') return new Response(null, {status: 400});
    const delivery = request.headers.get('x-github-delivery') ?? '';
    if (!/^[\da-f]{8}(-[\da-f]{4}){3}-[\da-f]{12}$/i.test(delivery)) return new Response(null, {status: 400});
    let payload;
    try { payload = JSON.parse(new TextDecoder().decode(bytes)); } catch { return new Response(null, {status: 400}); }
    const account = payload?.marketplace_purchase?.account?.id;
    const plan = payload?.marketplace_purchase?.plan?.id;
    if (!actions.has(payload?.action) || !Number.isSafeInteger(account) || !Number.isSafeInteger(plan)) return new Response(null, {status: 400});
    await env.DELIVERIES.put(delivery, JSON.stringify({account, plan, action: payload.action, effectiveDate: payload.effective_date ?? null}), {expirationTtl: 30 * 24 * 60 * 60});
    return new Response(null, {status: 204});
  },
};