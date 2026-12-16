import Cloudflare from 'cloudflare';
import type { RecordResponse } from 'cloudflare/resources/dns/records';
import { buildDesired, planChanges, type DesiredState, type Manifest } from './plan';

const flattening = 'Cloudflare flattens apex and same-zone CNAMEs. HTTPS discovery at flattened names is not guaranteed.';
const help = `Usage: nix run .#dns -- [--help | --show | [--apply] [--migrate]]

  --show      Show desired records offline (TXT values redacted).
  --migrate   Permit adoption and A/AAAA → CNAME replacement. Still preview only unless --apply is set.
  --apply     Apply a fresh diff. Never prunes undeclared records.

Default: preview Cloudflare changes using the signed-in 1Password CLI (op).
Move DDNS to the external target first. Publish only an inbound, listening IPv6 address.
${flattening}`;

type Flags = { apply: boolean; migrate: boolean };

async function readToken(ref: string): Promise<string> {
  let token: string;
  try {
    const child = Bun.spawn(['op', 'read', ref], { stdout: 'pipe', stderr: 'pipe' });
    const [status, output] = await Promise.all([
      child.exited, new Response(child.stdout).text(), child.stderr.pipeTo(new WritableStream()),
    ]);
    token = status === 0 ? output.trim() : '';
  } catch {
    throw new Error('Cannot run 1Password CLI. Install op on PATH and sign in.');
  }
  if (!token) throw new Error('1Password returned no token. Sign in to op and check vault access.');
  return token;
}

function apiFailure(error: unknown): string {
  if (error instanceof Cloudflare.APIError) return `${error.constructor.name} ${error.status ?? 'connection failure'}`;
  return 'Cloudflare request failed';
}

export async function sync(client: Cloudflare, desired: DesiredState, flags: Flags): Promise<void> {
  const ids = new Map<string, string>();
  const current = new Map<string, RecordResponse[]>();
  for (const name of desired.zones.keys()) {
    const matches: string[] = [];
    try {
      for await (const zone of client.zones.list({ name })) {
        if (zone.name.toLowerCase() === name && zone.status === 'active') matches.push(zone.id);
      }
    } catch (error) {
      throw new Error(`${name} zone lookup: ${apiFailure(error)}`);
    }
    if (matches.length !== 1) throw new Error(`${name}: expected one active zone, found ${matches.length}`);
    const zone_id = matches[0];
    ids.set(name, zone_id);
    const records: RecordResponse[] = [];
    try {
      for await (const r of client.dns.records.list({ zone_id, per_page: 100 })) records.push(r);
    } catch (error) {
      throw new Error(`${name} list records: ${apiFailure(error)}`);
    }
    current.set(name, records);
  }

  const plan = planChanges(desired, current);
  console.log(`${flags.apply ? 'APPLY' : 'PREVIEW'}${flags.migrate ? ' --migrate' : ''}`);
  console.log(flattening);
  for (const info of plan.external) console.log(info);
  for (const line of plan.changes) console.log(line);
  for (const blocker of plan.blockers) console.error(`BLOCKED ${blocker}`);
  console.log(`${plan.changes.length} operations, ${plan.migrations} require --migrate, ${plan.blockers.length} blockers`);
  if (plan.blockers.length) throw new Error('Resolve blockers manually and preview again. No writes made.');
  if (!plan.changes.length) return console.log('No changes');
  if (!flags.apply) return;
  if (plan.migrations && !flags.migrate) throw new Error('Preview with --migrate before applying migrations. No writes made.');

  const targetZones = new Set([...desired.targets.values()].map(t => t.zone));
  const order = [...plan.batches.keys()].sort((a, b) => Number(targetZones.has(b)) - Number(targetZones.has(a)));
  const completed: string[] = [];
  for (const zone of order) {
    try {
      await client.dns.records.batch({ zone_id: ids.get(zone)!, ...plan.batches.get(zone)! }, { maxRetries: 0 });
    } catch (error) {
      throw new Error(`${zone} batch failed or uncertain: ${apiFailure(error)}. Completed: ${completed.join(', ') || 'none'}. Preview again before retrying.`);
    }
    completed.push(zone);
    console.log(`Applied ${zone}`);
  }
}

async function main() {
  const [file, ...args] = Bun.argv.slice(2);
  const flags = new Set(args);
  if (flags.size !== args.length || args.some(arg => !['--show', '--help', '--apply', '--migrate'].includes(arg)) ||
      (args.length > 1 && (flags.has('--help') || flags.has('--show')))) {
    throw new Error('Invalid arguments. Run nix run .#dns -- --help for usage.');
  }
  if (flags.has('--help')) return console.log(help);
  const config: Manifest = await Bun.file(file).json();
  const desired = buildDesired(config);
  if (flags.has('--show')) {
    const external = [...desired.targets].filter(([, t]) => t.external).map(([name]) => name).sort();
    const zones = Object.fromEntries([...desired.zones].map(([zone, records]) => [zone,
      records.map(record => record.type === 'TXT' ? { ...record, content: '[redacted]' } : record),
    ]));
    return console.log(JSON.stringify({ external, zones }, null, 2));
  }
  const apiToken = await readToken(config.tokenRef);
  delete process.env.CLOUDFLARE_CUSTOM_HEADERS;
  const client = new Cloudflare({
    apiToken, apiKey: null, apiEmail: null, userServiceKey: null,
    baseURL: 'https://api.cloudflare.com/client/v4', logLevel: 'off',
  });
  await sync(client, desired, { apply: flags.has('--apply'), migrate: flags.has('--migrate') });
}

if (import.meta.main) {
  try {
    await main();
  } catch (error) {
    console.error(error instanceof Error ? error.message : 'DNS command failed');
    process.exitCode = 1;
  }
}
