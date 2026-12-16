import { isIP } from 'node:net';
import { domainToASCII } from 'node:url';
import type { RecordBatchParams, RecordResponse } from 'cloudflare/resources/dns/records';

type Server = {
  target: string;
  ipv4: string | null;
  ipv6: string | null;
  externalAddresses: boolean;
  domains: string[];
  alpn: string[];
};

type Extra = {
  name: string;
  type: DesiredRecord['type'];
  ttl: number;
  content: string | null;
  priority: number | null;
  target: string | null;
  key: string | null;
};

export type Manifest = {
  servers: Record<string, Server>;
  extra: Record<string, Extra[]>;
  zones: string[];
  tokenRef: string;
};

type DesiredRecord = { name: string; ttl: number; comment: string } & (
  | { type: 'A' | 'AAAA' | 'CNAME'; content: string; proxied: false }
  | { type: 'HTTPS'; data: { priority: number; target: string; value: string } }
  | { type: 'MX'; priority: number; content: string }
  | { type: 'TXT'; content: string }
);

export type DesiredState = {
  zones: Map<string, DesiredRecord[]>;
  targets: Map<string, { zone: string; external: boolean }>;
};

const marker = 'lannix:dns';
const byName = (a: string, b: string) => a < b ? -1 : a > b ? 1 : 0;
const canonical = (name: string) => name.toLowerCase().replace(/\.$/, '');
const address = (type: string) => type === 'A' || type === 'AAAA';
const multi = (type: string) => type === 'MX' || type === 'TXT';

function hostname(raw: string, txt = false): string {
  if (!raw || /[\s%/\\?#:@]/.test(raw)) throw new Error('Invalid DNS name');
  const name = canonical(domainToASCII(raw));
  const pattern = txt ? /^[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?$/ : /^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$/;
  if (name.length > 253 || !name.includes('.') || isIP(name) ||
      name.split('.').some(label => label.length > 63 || !pattern.test(label))) {
    throw new Error(`Invalid DNS name: ${raw}`);
  }
  return name;
}

function origin(raw: string): string {
  const match = /^(https?):\/\/([^/:?#@\\\s]+)(?::(\d+))?\/?$/i.exec(raw);
  if (!match || (match[3] && match[3] !== (match[1].toLowerCase() === 'https' ? '443' : '80'))) {
    throw new Error('Expected a root HTTP(S) origin without credentials or a non-default port');
  }
  const name = hostname(match[2]);
  if (match[1].toLowerCase() === 'http') throw new Error(`${name}: HTTP-only origin cannot advertise HTTPS`);
  return name;
}

function normalizeIP(type: 'A' | 'AAAA', value: string): string {
  if (value.includes('%') || isIP(value) !== (type === 'A' ? 4 : 6)) throw new Error(`Invalid ${type} address`);
  return type === 'A' ? value : new URL(`http://[${value}]/`).hostname.slice(1, -1);
}

// TXT character-string limits count bytes, not Unicode characters or presentation escapes.
function encodeTXT(text: string): string {
  const bytes = Buffer.from(text);
  const chunks: string[] = [];
  for (let i = 0; i < bytes.length; i += 255) {
    let chunk = '';
    for (const byte of bytes.subarray(i, i + 255)) {
      if (byte < 32 || byte > 126) chunk += '\\' + String(byte).padStart(3, '0');
      else chunk += (byte === 34 || byte === 92 ? '\\' : '') + String.fromCharCode(byte);
    }
    chunks.push(`"${chunk}"`);
  }
  return chunks.join(' ');
}

function extraRecord(name: string, extra: Extra): DesiredRecord {
  const { type, ttl, content, priority, target, key } = extra;
  const fail = (field: string): never => { throw new Error(`${name} ${type}: invalid ${field}`); };
  if (!Number.isInteger(ttl) || (ttl !== 1 && (ttl < 60 || ttl > 86400))) fail('ttl');
  if (!content) return fail('content');
  if (multi(type) ? !key || !/^[a-z0-9_-]{1,48}$/.test(key) : key != null) fail('key');
  if (type === 'MX' || type === 'HTTPS') {
    if (priority == null || !Number.isInteger(priority) || priority < (type === 'MX' ? 0 : 1) || priority > 65535) return fail('priority');
  } else if (priority != null) fail('priority');
  if (type === 'HTTPS' ? !target : target != null) fail('target');
  const base = { name, ttl, comment: key ? `${marker}:${key}` : marker };
  switch (type) {
    case 'A': case 'AAAA': return { ...base, type, content: normalizeIP(type, content), proxied: false };
    case 'CNAME': return { ...base, type, content: hostname(content), proxied: false };
    case 'MX': return { ...base, type, priority: priority!, content: hostname(content) };
    case 'TXT': return { ...base, type, content: encodeTXT(content) };
    case 'HTTPS': return { ...base, type, data: { priority: priority!, target: target === '.' ? '.' : hostname(target!), value: content } };
    default: return fail('type');
  }
}

export function buildDesired(config: Manifest): DesiredState {
  const suffixes = config.zones.map(zone => hostname(zone)).sort((a, b) => b.length - a.length);
  function zoneOf(name: string) {
    const zone = suffixes.find(z => name === z || name.endsWith(`.${z}`));
    if (!zone) throw new Error(`${name}: no configured zone`);
    return zone;
  }
  const targets: DesiredState['targets'] = new Map();
  const zones: DesiredState['zones'] = new Map();
  const owners = new Map<string, DesiredRecord[]>();
  const aliases = new Map<string, string>();
  function add(record: DesiredRecord) {
    const { name, type } = record;
    const zone = zoneOf(name);
    if (name.split('.').includes('_acme-challenge')) throw new Error(`${name}: reserved for ACME`);
    if (targets.get(name)?.external && address(type)) throw new Error(`${name}: addresses reserved for DDNS`);
    const siblings = owners.get(name) ?? [];
    for (const other of siblings) {
      if (other.type === type) {
        if (!multi(type) || record.comment === other.comment ||
            ('content' in record && 'content' in other && record.content === other.content &&
              (record.type !== 'MX' || other.type !== 'MX' || record.priority === other.priority))) {
          throw new Error(`${name}: duplicate ${type} record, data or key`);
        }
      } else if ((type === 'CNAME' || other.type === 'CNAME') && !(name === zone && (multi(type) || multi(other.type)))) {
        throw new Error(`${name}: CNAME conflicts with ${type === 'CNAME' ? other.type : type}`);
      }
    }
    if (record.type === 'CNAME') aliases.set(name, record.content);
    siblings.push(record);
    owners.set(name, siblings);
    if (!zones.has(zone)) zones.set(zone, []);
    zones.get(zone)!.push(record);
  }

  for (const [host, server] of Object.entries(config.servers)) {
    const { externalAddresses, ipv4, ipv6, alpn } = server;
    const name = hostname(server.target);
    if (targets.has(name)) throw new Error(`${host}: duplicate target ${name}`);
    if (externalAddresses === (ipv4 != null || ipv6 != null)) throw new Error(`${host}: choose either external addresses or static IPs`);
    if (!alpn.length || alpn.some(id => !/^[a-z0-9._/-]{1,255}$/i.test(id)) || new Set(alpn).size !== alpn.length) {
      throw new Error(`${host}: invalid ALPN`);
    }
    targets.set(name, { zone: zoneOf(name), external: externalAddresses });
    const base = { name, ttl: 300, comment: marker };
    if (ipv4 != null) add({ ...base, type: 'A', content: normalizeIP('A', ipv4), proxied: false });
    if (ipv6 != null) add({ ...base, type: 'AAAA', content: normalizeIP('AAAA', ipv6), proxied: false });
    add({ ...base, type: 'HTTPS', data: { priority: 1, target: '.', value: `alpn="${alpn.join(',')}"` } });
    for (const alias of new Set(server.domains.map(origin))) {
      if (alias !== name) add({ ...base, name: alias, type: 'CNAME', content: name, proxied: false });
    }
  }
  for (const [rawZone, extras] of Object.entries(config.extra)) {
    const zone = hostname(rawZone);
    for (const extra of extras) {
      const name = extra.name === '@' ? zone : hostname(`${extra.name}.${zone}`, extra.type === 'TXT');
      if (zoneOf(name) !== zone) throw new Error(`${name}: declare under ${zoneOf(name)}`);
      add(extraRecord(name, extra));
    }
  }
  const checked = new Set<string>();
  for (const start of aliases.keys()) {
    const path = new Set<string>();
    let name = start;
    while (aliases.has(name) && !checked.has(name)) {
      if (path.has(name)) throw new Error(`${name}: CNAME cycle`);
      path.add(name);
      name = aliases.get(name)!;
    }
    for (const owner of path) checked.add(owner);
  }
  for (const records of zones.values()) {
    records.sort((a, b) => byName(a.name, b.name) || byName(a.type, b.type) || byName(a.comment, b.comment));
  }
  return { zones: new Map([...zones].sort(([a], [b]) => byName(a, b))), targets };
}

// Decode DNS presentation form, including escapes that split a UTF-8 sequence across strings.
function txtBytes(content: string): Buffer {
  if (!content.startsWith('"')) return Buffer.from(content);
  const input = Buffer.from(content);
  const bytes = Buffer.allocUnsafe(input.length);
  let length = 0;
  let i = 0;
  while (i < input.length) {
    if (input[i++] !== 34) throw new Error('Invalid TXT quoting');
    while (i < input.length && input[i] !== 34) {
      let byte = input[i++];
      if (byte === 92) {
        if (i === input.length) throw new Error('Incomplete TXT escape');
        const digits = input.toString('latin1', i, i + 3);
        if (/^\d{3}$/.test(digits)) {
          byte = Number(digits);
          if (byte > 255) throw new Error('Invalid TXT escape');
          i += 3;
        } else byte = input[i++];
      }
      bytes[length++] = byte;
    }
    if (input[i++] !== 34) throw new Error('Unclosed TXT string');
    while (input[i] === 32 || input[i] === 9) i++;
  }
  return bytes.subarray(0, length);
}

function params(value: string) {
  return value.trim().replace(/(^|\s)alpn="([^"]*)"(?=\s|$)/g, '$1alpn=$2');
}

function matches(record: RecordResponse, want: DesiredRecord): boolean {
  switch (want.type) {
    case 'A': case 'AAAA':
      return record.type === want.type && normalizeIP(want.type, record.content ?? '') === want.content;
    case 'CNAME':
      return record.type === 'CNAME' && canonical(record.content ?? '') === want.content;
    case 'TXT':
      return record.type === 'TXT' && txtBytes(record.content ?? '').equals(txtBytes(want.content));
    case 'MX':
      return record.type === 'MX' && record.priority === want.priority && canonical(record.content ?? '') === want.content;
    case 'HTTPS':
      return record.type === 'HTTPS' && record.data?.priority === want.data.priority &&
        !!record.data.target && canonical(record.data.target) === canonical(want.data.target) &&
        params(record.data.value ?? '') === params(want.data.value);
  }
}

function protectedRecord(record: RecordResponse): boolean {
  // Cloudflare also sends legacy lock/management flags not in the generated SDK schema.
  const meta: Record<string, unknown> = { ...record.meta };
  return !!(record.proxied || ('locked' in record && record.locked) || meta.auto_added ||
    meta.managed_by_apps || meta.managed_by_argo_tunnel || meta.managed_by || meta.locked ||
    meta.is_glue || meta.shadowed_by || meta.source);
}

function describe(record: RecordResponse | DesiredRecord): string {
  let text: string;
  switch (record.type) {
    case 'TXT': text = '[redacted]'; break;
    case 'HTTPS': text = `${record.data?.priority} ${record.data?.target} ${record.data?.value}`; break;
    case 'MX': text = `${record.priority} ${record.content}`; break;
    default: text = record.content ?? '';
  }
  return `${text} ttl=${record.ttl}`;
}

type Batch = Required<Pick<RecordBatchParams, 'deletes' | 'patches' | 'posts'>>;
type Plan = {
  batches: Map<string, Batch>;
  changes: string[];
  blockers: string[];
  external: string[];
  migrations: number;
};

export function planChanges(desired: DesiredState, current: Map<string, RecordResponse[]>): Plan {
  const plan: Plan = { batches: new Map(), changes: [], blockers: [], external: [], migrations: 0 };
  for (const [zone, records] of desired.zones) {
    const live = current.get(zone);
    if (!live) {
      plan.blockers.push(`${zone}: missing record inventory`);
      continue;
    }
    const owners = new Map<string, RecordResponse[]>();
    for (const record of live) {
      const name = canonical(record.name);
      if (!owners.has(name)) owners.set(name, []);
      owners.get(name)!.push(record);
    }
    for (const [name, target] of desired.targets) {
      if (target.zone !== zone) continue;
      const siblings = owners.get(name) ?? [];
      const addresses = siblings.filter(r => address(r.type));
      if (addresses.some(r => r.proxied)) plan.blockers.push(`${zone} ${name}: canonical addresses must be DNS-only`);
      if (target.external) {
        if (!addresses.some(r => r.type === 'A' && !r.proxied)) {
          plan.blockers.push(`${zone} ${name} A: configure DNS-only DDNS first`);
        }
        plan.external.push(`${zone} ${name}: external DDNS, ${addresses.some(r => r.type === 'AAAA') ? 'AAAA present' : 'no AAAA (IPv4 only)'}`);
      }
    }

    const batch: Batch = { deletes: [], patches: [], posts: [] };
    for (const want of records) {
      const { name, type, comment, ttl } = want;
      const label = `${zone} ${name} ${type}${multi(type) ? ` key=${comment.slice(marker.length + 1)}` : ''}`;
      const siblings = owners.get(name) ?? [];
      const candidates = siblings.filter(r => r.type === type);
      const block = (reason: string) => plan.blockers.push(`${label}: ${reason}`);

      if (type === 'CNAME') {
        const incompatible = siblings.find(r => r.type !== 'CNAME' && !address(r.type) &&
          !(name === zone && ['MX', 'TXT', 'CAA', 'NS', 'DNSKEY', 'DS'].includes(r.type)));
        if (incompatible) {
          block(`existing ${incompatible.type} conflicts with alias`);
          continue;
        }
        const old = siblings.filter(r => address(r.type)).sort((a, b) => byName(a.type, b.type));
        if (old.length) {
          if (candidates.length || new Set(old.map(r => r.type)).size !== old.length) {
            block('ambiguous existing addresses or CNAME');
            continue;
          }
          const unsafe = old.find(r => protectedRecord(r) || (r.comment && r.comment !== marker) || !r.content);
          if (unsafe) {
            block(`cannot replace protected, proxied or commented ${unsafe.type}`);
            continue;
          }
          for (const record of old) {
            batch.deletes.push({ id: record.id });
            plan.changes.push(`REPLACE ${zone} ${name} ${record.type} ${describe(record)} → delete [--migrate]`);
            plan.migrations++;
          }
        }
      } else if (siblings.some(r => r.type === 'CNAME') && !(name === zone && multi(type))) {
        block('existing CNAME conflicts with requested type');
        continue;
      }

      let existing: RecordResponse | undefined;
      if (multi(type)) {
        const marked = candidates.filter(r => r.comment === comment);
        const exact = candidates.filter(r => matches(r, want));
        if (marked.length > 1 || exact.length > 1 || (marked.length && exact.length && marked[0].id !== exact[0].id)) {
          block('ambiguous key or data match');
          continue;
        }
        existing = marked[0] ?? exact[0];
        if (existing?.comment?.startsWith(`${marker}:`) && existing.comment !== comment) {
          block('data already owned by another key');
          continue;
        }
      } else {
        if (candidates.length > 1) {
          block('multiple existing singleton candidates');
          continue;
        }
        existing = candidates[0];
      }

      if (!existing) {
        batch.posts.push(want);
        plan.changes.push(`CREATE ${label} → ${describe(want)}`);
        continue;
      }
      if (protectedRecord(existing)) {
        block('proxied, locked or provider-managed record');
        continue;
      }
      const sameData = matches(existing, want);
      const unchanged = sameData && existing.ttl === ttl;
      if (existing.comment && existing.comment !== comment) {
        if (!unchanged) block('foreign comment; refusing to overwrite');
        continue;
      }
      const adopt = !existing.comment;
      if (!adopt && unchanged) continue;
      if (adopt) plan.migrations++;
      // The batch SDK requires name, type and TTL even for a marker-only patch.
      const base = { id: existing.id, name, type, ttl, ...(adopt && { comment }) };
      batch.patches.push(sameData ? base : { ...base, ...want });
      plan.changes.push(`${adopt ? 'ADOPT' : 'UPDATE'} ${label} ${describe(existing)} → ${describe(want)}${adopt ? ' [--migrate]' : ''}`);
    }
    const count = batch.deletes.length + batch.patches.length + batch.posts.length;
    if (count > 200) plan.blockers.push(`${zone}: ${count} operations exceed the 200-operation batch limit`);
    if (count) plan.batches.set(zone, batch);
  }
  return plan;
}
