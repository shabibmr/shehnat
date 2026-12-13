// CFG-01/02: internal, non-executable proposal preparation. Not an HTTP or database contract.
// Callers must load the approved baseline, actor and stored proposal from trusted records.
// This module does not confer permissions, persist decisions, publish rules or activate money flows.
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_INT = 2147483647;
const keys = ['shareholderShareBps', 'waiverStandInMillionths', 'depositTimeoutDays'] as const;
type Key = typeof keys[number];
type Settings = Readonly<Record<Key, number>>;
type Baseline = Readonly<{id: string; code: string; revision: number; calculationVersion: string; status: 'approved'; settings: Settings}>;
function record(value: unknown): Record<string, unknown> {
 if (value === null || typeof value !== 'object' || Array.isArray(value) || Object.getPrototypeOf(value) !== Object.prototype) throw Error('invalid proposal object');
 return value as Record<string, unknown>;
}
function shape(value: unknown, allowed: readonly string[], required: readonly string[] = allowed) {
 const obj = record(value);
 if (Reflect.ownKeys(obj).some(k => typeof k !== 'string' || !allowed.includes(k)) || required.some(k => !Object.hasOwn(obj, k))) throw Error('invalid proposal fields');
 return obj;
}
function id(value: unknown): string {
 if (typeof value !== 'string' || !UUID.test(value)) throw Error('invalid proposal identity');
 return value.toLowerCase();
}
function boundedText(value: unknown, max: number): string {
 if (typeof value !== 'string' || value.length > max || !value.trim()) throw Error('invalid proposal text');
 return value.trim();
}
function integer(value: unknown, min: number, max: number): number {
 if (typeof value !== 'number' || !Number.isSafeInteger(value) || value < min || value > max) throw Error('invalid proposal value');
 return value === 0 ? 0 : value;
}
function setting(key: Key, value: unknown): number {
 switch (key) {
  case 'shareholderShareBps': return integer(value, 0, 10000);
  case 'waiverStandInMillionths': return integer(value, 1, 1000000);
  case 'depositTimeoutDays': return integer(value, 1, MAX_INT);
 }
}
function settings(value: unknown): Settings {
 const obj = shape(value, keys);
 return Object.freeze({shareholderShareBps: setting('shareholderShareBps', obj.shareholderShareBps), waiverStandInMillionths: setting('waiverStandInMillionths', obj.waiverStandInMillionths), depositTimeoutDays: setting('depositTimeoutDays', obj.depositTimeoutDays)});
}
function baseline(value: unknown): Baseline {
 const obj = shape(value, ['id', 'code', 'revision', 'calculationVersion', 'status', 'settings']);
 if (obj.status !== 'approved') throw Error('approved baseline required');
 return Object.freeze({id: id(obj.id), code: boundedText(obj.code, 50), revision: integer(obj.revision, 1, MAX_INT), calculationVersion: boundedText(obj.calculationVersion, 50), status: 'approved', settings: settings(obj.settings)});
}
function sameBaseline(a: Baseline, b: Baseline): boolean {
 return a.id === b.id && a.code === b.code && a.revision === b.revision && a.calculationVersion === b.calculationVersion && keys.every(k => a.settings[k] === b.settings[k]);
}
/** Values are exact integer units: shareholder basis points, waiver millionths, whole days.
 * Reserve is the complement of the shareholder share, not an independently editable value.
 * Listing-specific manager contributions, service fee and policy/calculator changes are excluded.
 */
export function prepareConfigurationProposal(approved: unknown, proposer: unknown, input: unknown) {
 const base = baseline(approved);
 const obj = shape(input, ['baseId', 'baseRevision', 'changes', 'reason']);
 if (id(obj.baseId) !== base.id || integer(obj.baseRevision, 1, MAX_INT) !== base.revision) throw Error('stale proposal baseline');
 const patch = shape(obj.changes, keys, []);
 const next = {...base.settings};
 for (const key of keys) if (Object.hasOwn(patch, key)) next[key] = setting(key, patch[key]);
 const proposed = settings(next);
 const changes = Object.freeze(keys.filter(k => base.settings[k] !== proposed[k]).map(key => Object.freeze({key, before: base.settings[key], after: proposed[key]})));
 if (changes.length === 0) throw Error('proposal must change at least one setting');
 return Object.freeze({base, proposerId: id(proposer), proposed, changes, reserveShareBpsBefore: 10000 - base.settings.shareholderShareBps, reserveShareBpsAfter: 10000 - proposed.shareholderShareBps, reason: boundedText(obj.reason, 1000), executionAuthority: false as const});
}
/** Preflight only: compare a trusted persisted pending proposal to the exact reviewed revision.
 * Database authorization, transactional locks, idempotency, and immutable decision evidence remain required.
 */
export function prepareConfigurationReview(stored: unknown, currentApproved: unknown, reviewer: unknown, input: unknown) {
 const row = shape(stored, ['id', 'revision', 'status', 'base', 'proposerId']);
 const command = shape(input, ['proposalId', 'proposalRevision', 'decision', 'reason']);
 const proposalId = id(row.id);
 const proposalRevision = integer(row.revision, 1, MAX_INT);
 if (row.status !== 'pending' || id(command.proposalId) !== proposalId || integer(command.proposalRevision, 1, MAX_INT) !== proposalRevision) throw Error('stale proposal review');
 if (!sameBaseline(baseline(row.base), baseline(currentApproved))) throw Error('stale proposal baseline');
 const reviewerId = id(reviewer);
 if (reviewerId === id(row.proposerId)) throw Error('maker cannot review own proposal');
 if (command.decision !== 'approve' && command.decision !== 'reject' && command.decision !== 'return') throw Error('invalid proposal decision');
 return Object.freeze({proposalId, proposalRevision, reviewerId, decision: command.decision, reason: boundedText(command.reason, 1000), executionAuthority: false as const});
}
