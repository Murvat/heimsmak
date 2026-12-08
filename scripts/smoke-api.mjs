import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';

const origin = process.env.API_BASE || 'http://127.0.0.1:8080';

async function request(path, { body, token, status = 200 } = {}) {
  const headers = {};
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (token) headers.Authorization = `Bearer ${token}`;

  const response = await fetch(new URL(path, origin), {
    method: body === undefined ? 'GET' : 'POST',
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(15000)
  });
  const text = await response.text();
  assert.equal(response.status, status, `${path}: ${text.slice(0, 400)}`);
  if (!text || !response.headers.get('content-type')?.includes('json')) return text;
  return JSON.parse(text);
}

assert.equal(await request('/health'), 'Healthy');
const openapi = await request('/openapi/v1.json');
for (const [path, methods] of [
  ['/api/market', ['get']],
  ['/api/me', ['get', 'post']],
  ['/api/listings', ['post']],
  ['/api/feed', ['get', 'post']],
  ['/api/inbox', ['get']],
  ['/api/messages/{partnerId}', ['get', 'post']],
  ['/api/orders', ['get']],
  ['/api/checkout', ['post']],
  ['/api/stripe/webhook', ['post']]
]) {
  for (const method of methods) assert.ok(openapi.paths[path]?.[method], `${method} ${path}`);
}

const market = await request('/api/market');
assert.equal(market.districts.length, 18);
assert.equal(market.demoEnabled, true, 'Run against the development API with demo mode enabled.');
const sampleDish = market.listings.find(dish => dish.sample);
assert.ok(sampleDish, 'The development database must contain a sample dish.');
await request('/api/orders', { status: 401 });

const demo = role => request('/api/demo', { body: { role, district: 'Wola' } });
const buyer = await demo('buyer');
const cook = await demo('cook');
const thirdParty = await demo('buyer');
assert.equal((await request('/api/me', { token: cook.token })).user.id, cook.user.id);

const dish = {
  name: 'Test soup', category: 'Main dishes', description: 'Made with lentils.',
  allergens: 'Celery', price: 2600
};
await request('/api/listings', { body: dish, token: buyer.token, status: 403 });
const listing = await request('/api/listings', { body: dish, token: cook.token, status: 201 });
assert.ok((await request('/api/market', { token: cook.token })).listings.some(item => item.id === listing.id));
assert.ok(!(await request('/api/market', { token: buyer.token })).listings.some(item => item.id === listing.id));

const post = { kind: 'Equipment', title: 'Soup pot to borrow', body: 'Free tomorrow.' };
await request('/api/feed', { body: post, token: buyer.token, status: 403 });
const createdPost = await request('/api/feed', { body: post, token: cook.token, status: 201 });
assert.ok((await request('/api/feed', { token: cook.token })).some(item => item.id === createdPost.id));
assert.ok(!(await request('/api/feed')).some(item => item.id === createdPost.id));

const cookThread = `/api/messages/${encodeURIComponent(cook.user.id)}`;
const buyerThread = `/api/messages/${encodeURIComponent(buyer.user.id)}`;
const first = await request(cookThread, { token: buyer.token, body: { body: 'Is the pot available?' } });
await request(buyerThread, { token: cook.token, body: { body: 'Yes, it is.' } });
const thread = await request(`${cookThread}?after=${first.id}`, { token: buyer.token });
assert.deepEqual(thread.messages.map(message => message.body), ['Yes, it is.']);
assert.equal((await request('/api/inbox', { token: buyer.token }))[0].partner.id, cook.user.id);
assert.deepEqual((await request(cookThread, { token: thirdParty.token })).messages, []);

const order = { listing: sampleDish.id, quantity: 2, order: randomUUID() };
for (let retry = 0; retry < 2; retry++) {
  const checkout = await request('/api/checkout', { token: buyer.token, body: order });
  assert.equal(checkout.status, 'demo_paid');
}
const orders = await request('/api/orders', { token: buyer.token });
assert.equal(orders.length, 1);
assert.equal(orders[0].quantity, 2);
assert.equal((await request('/api/orders', { token: thirdParty.token })).length, 0);
await request('/api/checkout', { token: buyer.token, body: { ...order, quantity: 3 }, status: 409 });

console.log('Passed health, OpenAPI, demo accounts, marketplace, equipment feed, chat privacy and cursor, and idempotent demo checkout.');
