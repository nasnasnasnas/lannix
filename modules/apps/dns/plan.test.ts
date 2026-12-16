import { expect, spyOn, test } from 'bun:test';
import { chmodSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import Cloudflare from 'cloudflare';
import type { RecordBatchParams, RecordResponse } from 'cloudflare/resources/dns/records';
import { buildDesired, planChanges, type Manifest } from './plan';
import { sync } from './index';

type Extra = Manifest['extra'][string][number];
const apex: Extra = { name: '@', type: 'MX', priority: 10, content: 'mx.example.org', key: 'primary', ttl: 1, target: null };
const txt: Extra = { ...apex, type: 'TXT', key: 'verify', priority: null, content: 'proof="secret"' };
const alias: Extra = { ...txt, name: 'web', type: 'CNAME', content: 'host.example.org', key: null };
const server = {
  target: 'host.example.org', ipv4: null, ipv6: null, externalAddresses: true, alpn: ['h3', 'h2'],
  domains: ['https://example.net', 'https://a.b.example.net', 'HTTPS://A.B.EXAMPLE.NET.:443/', 'https://host.example.org'],
};
const config: Manifest = {
  zones: ['example.net', 'example.org'], servers: { server }, tokenRef: 'op://test/test/password',
  extra: { 'example.net': [apex, txt] },
};

test('canonical DDNS target, deduplicated nested aliases and flattened apex with mail', () => {
  const { zones } = buildDesired(config);
  expect(zones.get('example.org')).toEqual([{
    name: server.target, type: 'HTTPS', comment: 'lannix:dns', ttl: 300,
    data: { priority: 1, target: '.', value: 'alpn="h3,h2"' },
  }]);
  const records = zones.get('example.net')!;
  expect(records.map(r => [r.name, r.type])).toEqual([
    ['a.b.example.net', 'CNAME'], ['example.net', 'CNAME'], ['example.net', 'MX'], ['example.net', 'TXT'],
  ]);
  expect(records[0]).toMatchObject({ proxied: false, ttl: 300, content: server.target });
  expect(buildDesired({ ...config, zones: [...config.zones, 'b.example.net'] }).zones.get('b.example.net')![0].name).toBe('a.b.example.net');
});

test('invalid origins and competing owners never produce a plan', () => {
  for (const domain of ['https://example.com', 'http://example.net', 'https://*.example.net', 'https://example.net:8000',
    'https://user@example.net', 'https://example.net/x', 'https://example.net/?', 'https://example.net/#x', 'https://-a.example.net']) {
    expect(() => buildDesired({ ...config, servers: { server: { ...server, domains: [domain] } } })).toThrow();
  }
  expect(() => buildDesired({ ...config, servers: { server, other: { ...server, target: 'other.example.org' } } })).toThrow();
  for (const change of [{ ipv4: '192.0.2.1' }, { externalAddresses: false }, { externalAddresses: false, ipv6: '192.0.2.1' }]) {
    expect(() => buildDesired({ ...config, servers: { server: { ...server, ...change } } })).toThrow();
  }
});

test('reject malformed extras, key/data collisions, protected owners and alias loops', () => {
  for (const records of [
    [txt, txt], [txt, { ...txt, key: 'other' }], [apex, { ...apex, priority: 20 }],
    [{ ...txt, name: '_acme-challenge.x' }], [{ ...txt, key: 'Invalid' }], [{ ...txt, content: '' }],
    [{ ...apex, priority: 65536 }], [{ ...alias, priority: 1 }], [{ ...alias, target: '.' }], [{ ...alias, ttl: 59 }],
    [alias, { ...txt, name: 'web' }], [{ ...alias, name: '@' }], [{ ...alias, content: 'web.example.net' }],
    [{ ...alias, content: 'x.example.net' }, { ...alias, name: 'x', content: 'web.example.net' }],
  ]) expect(() => buildDesired({ ...config, extra: { 'example.net': records } })).toThrow();
  for (const [type, content] of [['A', '192.0.2.1'], ['AAAA', '2001:db8::1']] as const) {
    expect(() => buildDesired({ ...config, extra: { 'example.org': [{ ...alias, name: 'host', type, content }] } })).toThrow(/DDNS/);
  }
});

const migrate = { apply: true, migrate: true };
const apply = { apply: true, migrate: false };
const ipv4 = { id: 'ddns', name: server.target, type: 'A', content: '192.0.2.2', proxied: false, ttl: 1 };
const ipv6 = { ...ipv4, id: 'ddns6', type: 'AAAA', content: '2001:db8::1' };
type Row = { id: string; name: string; type: string; comment?: string; content?: string };
type Inventory = Record<string, Row[]>;
type Write = Required<Pick<RecordBatchParams, 'patches' | 'deletes' | 'posts'>>;

// Real SDK serialization and pagination, with an isolated in-memory Cloudflare transport.
function provider(inventory: Inventory, fail?: string) {
  const writes: { zone: string; body: Write }[] = [];
  const client = new Cloudflare({
    apiToken: 'test', maxRetries: 0, logLevel: 'off', baseURL: 'https://example.invalid',
    fetch: async (input, init) => {
      const url = new URL(String(input));
      const page = Number(url.searchParams.get('page') ?? 1);
      const zone = url.searchParams.get('name') ?? url.pathname.split('/')[2];
      const rows = inventory[zone];
      if (init?.method === 'POST' && url.pathname === `/zones/${zone}/dns_records/batch`) {
        const body: Write = JSON.parse(String(init.body));
        writes.push({ zone, body });
        if (fail === zone) return Response.json({ errors: [{ message: 'sensitive response' }] }, { status: 503 });
        inventory[zone] = rows.filter(r => !body.deletes.some(d => d.id === r.id))
          .map(r => ({ ...r, ...body.patches.find(p => p.id === r.id) }));
        for (const record of body.posts) inventory[zone].push({ ...record, id: `created-${inventory[zone].length}` });
        return Response.json({ success: true, result: {} });
      }
      if (init?.method !== 'GET') throw new Error('Unexpected request');
      const list = url.pathname === '/zones' ? (rows ? [{ name: zone, id: zone, status: 'active' }] : []) : rows;
      return Response.json({ success: true, result: list.slice(page - 1, page), result_info: { page, total_pages: list.length } });
    },
  });
  return { writes, client };
}

test('preview, migration gate, one batch per zone with target first, and a clean second diff', async () => {
  const old = { ...ipv4, name: 'a.b.example.net', id: 'old4' };
  const legacy6 = { ...ipv6, name: old.name, id: 'old6' };
  const stale = { ...old, id: 'stale', name: 'unused.example.net', comment: 'lannix:dns' };
  const mail = { ...apex, name: 'example.net', id: 'mail', content: 'MX.EXAMPLE.ORG.' };
  const verify = { ...txt, name: 'example.net', id: 'txt', content: txt.content! };
  const inventory = { 'example.net': [old, legacy6, stale, mail, verify], 'example.org': [ipv4, ipv6] };
  const { client, writes } = provider(inventory);
  const state = buildDesired(config);
  const log = spyOn(console, 'log').mockImplementation(() => {});
  try {
    await sync(client, state, { apply: false, migrate: false });
    await sync(client, state, { apply: false, migrate: true });
    await expect(sync(client, state, apply)).rejects.toThrow(/--migrate/);
    expect(writes).toEqual([]);
    expect(log.mock.calls.flat().join('\n')).toContain('AAAA present');
    expect(log.mock.calls.flat().join('\n')).not.toContain('secret');
    await sync(client, state, migrate);
    expect(writes.map(w => w.zone)).toEqual(['example.org', 'example.net']);
    expect(writes[0].body).toEqual({ patches: [], deletes: [], posts: [expect.objectContaining({ type: 'HTTPS' })] });
    const { deletes, posts, patches } = writes[1].body;
    expect(deletes).toEqual([{ id: 'old4' }, { id: 'old6' }]);
    expect(posts).toEqual([old.name, 'example.net'].map(name => expect.objectContaining({ name, type: 'CNAME', content: server.target })));
    expect(patches.map(p => p.id)).toEqual(['mail', 'txt']);
    expect(inventory['example.net']).toContainEqual(stale);
    await sync(client, state, apply);
    expect(writes).toHaveLength(2);
    expect(log.mock.calls.at(-1)).toEqual(['No changes']);
  } finally {
    log.mockRestore();
  }
});

test('empty plan, IPv4-only DDNS and equivalent IPv6, ALPN and DNS names', () => {
  const empty = buildDesired({ ...config, servers: {}, extra: {} });
  expect(planChanges(empty, new Map()).batches.size).toBe(0);
  const state = buildDesired({ ...config, servers: {
    server, secondary: { ...server, target: 'static.example.org', externalAddresses: false, ipv6: '2001:db8::f', domains: [] },
  } });
  const live = new Map<string, RecordResponse[]>();
  for (const [zone, records] of state.zones) {
    live.set(zone, records.map((r, i) => {
      const common = { ...r, id: String(i), meta: {}, proxiable: false, created_on: '', modified_on: '' };
      if (r.type === 'AAAA') return { ...common, content: '2001:0db8:0:0::F' };
      if (r.type === 'CNAME') return { ...common, content: 'HOST.EXAMPLE.ORG.' };
      if (r.type === 'HTTPS') return { ...common, data: { ...r.data, value: 'alpn=h3,h2' } };
      return common;
    }));
  }
  live.get('example.org')!.push({ ...ipv4, type: 'A', meta: {}, proxiable: true, created_on: '', modified_on: '' });
  const plan = planChanges(state, live);
  expect(plan.external[0]).toContain('IPv4 only');
  expect(plan.blockers).toEqual([]);
  expect(plan.changes).toEqual([]);
});

test('mail and TXT match by stable key, preserve other members and compare DNS character-string bytes', async () => {
  const long = 'x'.repeat(254) + 'é\\"\\\n';
  const mail = { ...apex, key: 'backup', priority: 20, content: 'backup.example.org' };
  const proof = { ...txt, key: 'long', content: long };
  const makeState = (mx: Extra, token: Extra) => buildDesired({ ...config, servers: {}, extra: { 'example.net': [mx, mail, token, proof] } });
  const stale = { ...ipv4, name: 'example.net', type: 'TXT', id: 'stale', comment: 'lannix:dns:unused', content: 'not ours' };
  const inventory: Inventory = { 'example.net': [stale] };
  const { client, writes } = provider(inventory);
  await sync(client, makeState(apex, txt), apply);
  const rows = inventory['example.net'];
  const encoded = rows.find(r => r.comment === 'lannix:dns:long')!;
  expect(encoded.content).toBe(`"${'x'.repeat(254)}\\195" "\\169\\\\\\"\\\\\\010"`);
  encoded.content = `"${'x'.repeat(100)}" "${'x'.repeat(154)}é\\092\\034\\092\\010"`;
  const changed = makeState({ ...apex, priority: 40 }, { ...txt, content: 'updated' });
  await sync(client, changed, apply);
  expect(writes[1].body.patches.map(p => p.id)).toEqual(['created-2', 'created-4']);
  expect(inventory['example.net']).toContainEqual(stale);
  await sync(client, changed, apply);
  expect(writes).toHaveLength(2);
});

test('global preflight rejects unavailable, unsafe, ambiguous and over-limit changes', async () => {
  const state = buildDesired(config);
  const legacy = { ...ipv4, name: 'a.b.example.net' };
  const missing: Inventory = { 'example.net': [] };
  const log = spyOn(console, 'log').mockImplementation(() => {});
  const errors = spyOn(console, 'error').mockImplementation(() => {});
  try {
    for (const inventory of [
      missing, ...[[], [ipv6], [{ ...ipv4, proxied: true }], [ipv4, { ...ipv6, proxied: true }], [ipv4, { ...ipv4, type: 'CNAME' }]]
        .map(rows => ({ 'example.net': [], 'example.org': rows })),
      ...[[legacy, { ...legacy, id: 'other' }], [{ ...legacy, meta: { is_glue: true } }], [{ ...legacy, meta: { shadowed_by: ['shadow'] } }],
        [{ ...legacy, comment: 'operator' }], [{ ...legacy, type: 'TXT' }], [{ ...legacy, type: 'HTTPS' }],
        [{ ...legacy, type: 'CNAME', proxied: true }], [{ ...legacy, type: 'CNAME', comment: 'operator' }],
        ['a', 'b'].map(id => ({ ...legacy, name: 'example.net', type: 'TXT', id, comment: 'lannix:dns:verify' }))]
        .map(rows => ({ 'example.net': rows, 'example.org': [ipv4] })),
    ]) {
      const { client, writes } = provider(inventory);
      await expect(sync(client, state, migrate)).rejects.toThrow(/active zone|blockers/);
      expect(writes).toEqual([]);
    }
    const large = buildDesired({ ...config, servers: { server: { ...server,
      domains: Array.from({ length: 201 }, (_, i) => `https://host-${i}.example.net`),
    } } });
    const { client, writes } = provider({ 'example.net': [], 'example.org': [ipv4] });
    await expect(sync(client, large, migrate)).rejects.toThrow(/blockers/);
    expect(errors.mock.calls.flat().join('\n')).toContain('200-operation');
    expect(writes).toEqual([]);
  } finally {
    log.mockRestore();
    errors.mockRestore();
  }
});

test('batch failure stops before aliases; no SDK payload in error', async () => {
  const { client, writes } = provider({ 'example.net': [], 'example.org': [ipv4] }, 'example.org');
  await expect(sync(client, buildDesired(config), migrate)).rejects.toThrow(/^example.org batch failed or uncertain: \w+ 503\. Completed: none\. Preview again before retrying\.$/);
  expect(writes.map(w => w.zone)).toEqual(['example.org']);
});

test('missing, denied and blank op responses stop before API access and do not expose captured streams', async () => {
  const dir = mkdtempSync(`${tmpdir()}/dns-test-`);
  try {
    await Bun.write(`${dir}/manifest`, JSON.stringify(config));
    await Bun.write(`${dir}/guard.ts`, `globalThis.fetch = () => { console.error('NETWORK'); process.exit(42); };`);
    for (const script of ['', 'echo private; echo private >&2; exit 1', 'echo " "; echo private >&2']) {
      if (script) {
        await Bun.write(`${dir}/op`, `#!/bin/sh\n${script}\n`);
        chmodSync(`${dir}/op`, 0o700);
      }
      const result = Bun.spawnSync([process.execPath, '--preload', `${dir}/guard.ts`, `${import.meta.dir}/index.ts`, `${dir}/manifest`, '--apply'], {
        cwd: dir, env: { PATH: dir, CLOUDFLARE_API_TOKEN: 'private' },
      });
      expect(result.exitCode).toBe(1);
      expect(result.stderr.toString()).toContain('1Password');
      expect(`${result.stdout}${result.stderr}`).not.toMatch(/NETWORK|private|op:\/\//);
    }
  } finally {
    rmSync(dir, { recursive: true });
  }
});
