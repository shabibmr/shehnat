import { createHash } from 'node:crypto';
import { constants } from 'node:fs';
import { lstat, open, opendir } from 'node:fs/promises';
import { isAbsolute, join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

const keyPattern = /^[a-f0-9]{64}$/;
const maxItems = 100000;
const maxReviewFingerprints = 1000;
const maxReportBytes = 12 * 1024 * 1024;
const reviewOnlyDisposition = 'review-only; not proof of orphanhood or authorization to delete';
const day = 24 * 60 * 60 * 1000;
const digest = key => createHash('sha256').update(key).digest('hex');
const referenceSql = `SELECT DISTINCT storage_key FROM public.document_versions
  WHERE storage_key ~ '^[a-f0-9]{64}$' ORDER BY storage_key LIMIT $1`;

function validFingerprints(values, limit) {
  return Array.isArray(values) && values.length <= limit &&
    values.every(value => typeof value === 'string' && keyPattern.test(value)) &&
    new Set(values).size === values.length;
}

// A prior report is untrusted input. Its digest correlates the exact supplied bytes;
// it is not a signature, independent approval, or proof of environment identity.
export function selectPriorReview(bytes, requested = []) {
  if (!Buffer.isBuffer(bytes) || bytes.length === 0 || bytes.length > maxReportBytes ||
      !validFingerprints(requested, maxReviewFingerprints)) throw Error('Invalid prior review input');
  let prior;
  try { prior = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(bytes)); }
  catch { throw Error('Invalid prior inventory report'); }
  if (!prior || prior.readOnly !== true || prior.disposition !== reviewOnlyDisposition ||
      !Number.isSafeInteger(prior.minAgeHours) || prior.minAgeHours < 24 || prior.minAgeHours > 8760 ||
      !Number.isSafeInteger(prior.regularEvidenceFiles) || prior.regularEvidenceFiles < 0 || prior.regularEvidenceFiles > maxItems ||
      !validFingerprints(prior.unmatchedCandidateFingerprints, prior.regularEvidenceFiles)) throw Error('Invalid prior inventory report');
  const candidates = prior.unmatchedCandidateFingerprints;
  const reviewFingerprints = requested.length ? [...requested] : [...candidates];
  if (!reviewFingerprints.length || reviewFingerprints.length > maxReviewFingerprints) throw Error('Explicit bounded prior candidate selection required');
  const candidateSet = new Set(candidates);
  if (reviewFingerprints.some(value => !candidateSet.has(value))) throw Error('Selection is not in prior inventory candidates');
  return { reviewFingerprints, priorReport: {
    sha256: digest(bytes), candidateCount: candidates.length, selectedCount: reviewFingerprints.length,
    unreviewedCount: candidates.length - reviewFingerprints.length,
    sourceAuthenticated: false, scopeVerified: false
  } };
}

// Bounded, nonmutating file read. Refuse symlinks, FIFOs and changing report sizes.
export async function readPriorReview(path, requested = []) {
  if (!isAbsolute(path ?? '')) throw Error('Explicit absolute prior report path required');
  const handle = await open(path, constants.O_RDONLY | constants.O_NOFOLLOW | constants.O_NONBLOCK);
  try {
    const before = await handle.stat();
    if (!before.isFile() || before.size < 1 || before.size > maxReportBytes) throw Error('Invalid prior report file');
    const bytes = Buffer.alloc(before.size + 1);
    let offset = 0;
    while (offset < bytes.length) {
      const { bytesRead } = await handle.read(bytes, offset, bytes.length - offset, null);
      if (!bytesRead) break;
      offset += bytesRead;
    }
    const after = await handle.stat();
    if (offset !== before.size || after.size !== before.size || after.mtimeMs !== before.mtimeMs ||
        after.ctimeMs !== before.ctimeMs) throw Error('Prior report changed during read');
    return selectPriorReview(bytes.subarray(0, offset), requested);
  } finally { await handle.close(); }
}

// Only compare metadata. A candidate is not proof of an orphan or permission to delete.
export async function inventoryEvidence(client, root, { minAgeHours = 24, now = Date.now(), reviewFingerprints = [] } = {}) {
  if (!isAbsolute(root ?? '') || !Number.isSafeInteger(minAgeHours) || minAgeHours < 24 || minAgeHours > 8760 || !Number.isFinite(now)) throw Error('Invalid inventory scope');
  if (!validFingerprints(reviewFingerprints, maxReviewFingerprints)) throw Error('Invalid review fingerprints');
  const directory = await lstat(root);
  if (!directory.isDirectory() || directory.isSymbolicLink()) throw Error('Explicit real evidence directory required');
  const readReferences = async () => {
    const { rows } = await client.query(referenceSql, [maxItems + 1]);
    if (rows.length > maxItems || rows.some(row => !keyPattern.test(row.storage_key ?? ''))) throw Error('Reference inventory incomplete');
    return new Set(rows.map(row => row.storage_key));
  };
  await client.query('BEGIN ISOLATION LEVEL READ COMMITTED READ ONLY');
  try {
    // Do not accept a silently filtered RLS result as the authoritative inventory.
    await client.query('SET LOCAL row_security = off');
    await client.query("SET LOCAL statement_timeout = '15s'");
    const before = await readReferences();
    const files = new Map();
    let scanned = 0, unexpectedEntries = 0;
    const dir = await opendir(root);
    for await (const entry of dir) {
      if (++scanned > maxItems) throw Error('Directory inventory incomplete');
      if (!keyPattern.test(entry.name) || !entry.isFile()) { unexpectedEntries++; continue; }
      const info = await lstat(join(root, entry.name));
      if (!info.isFile() || info.isSymbolicLink()) { unexpectedEntries++; continue; }
      files.set(entry.name, info.mtimeMs);
    }
    // A second READ COMMITTED statement sees references added while files were scanned.
    const after = await readReferences();
    const references = new Set([...before, ...after]);
    const candidates = [];
    let recentUnmatched = 0;
    for (const [key, modified] of files) {
      if (references.has(key)) continue;
      if (now - modified < minAgeHours * day / 24) { recentUnmatched++; continue; }
      candidates.push(digest(key));
    }
    candidates.sort();
    // Recheck prior fingerprint-only findings against this scan, never resolve them to raw keys.
    const requested = new Set(reviewFingerprints);
    const reviewed = new Map();
    if (requested.size) {
      for (const key of new Set([...references, ...files.keys()])) {
        const fingerprint = digest(key);
        if (!requested.has(fingerprint)) continue;
        const observed = files.has(key);
        const referencedBefore = before.has(key);
        const referencedAfter = after.has(key);
        const status = referencedBefore || referencedAfter ? 'reference-observed'
          : now - files.get(key) < minAgeHours * day / 24 ? 'within-grace-period'
          : 'unmatched-candidate';
        reviewed.set(fingerprint, { fingerprint, status, observedInDirectory: observed,
          referenceObservedBefore: referencedBefore, referenceObservedAfter: referencedAfter });
      }
    }
    const review = reviewFingerprints.map(fingerprint => reviewed.get(fingerprint) ??
      { fingerprint, status: 'not-observed-in-scope', observedInDirectory: false,
        referenceObservedBefore: false, referenceObservedAfter: false });
    return { readOnly: true, minAgeHours, scanned, regularEvidenceFiles: files.size,
      unexpectedEntries, referencedKeys: references.size, recentUnmatched,
      unmatchedCandidateFingerprints: candidates,
      referencesNotObservedInDirectory: [...references].filter(key => !files.has(key)).length,
      ...(review.length ? { reviewedFingerprints: review } : {}),
      disposition: reviewOnlyDisposition };
  } finally { await client.query('ROLLBACK'); }
}

async function main() {
  const { values } = parseArgs({ options: { 'storage-dir': { type: 'string' }, 'min-age-hours': { type: 'string', default: '24' }, 'review-fingerprint': { type: 'string', multiple: true }, 'prior-report': { type: 'string' } }, strict: true });
  if (!process.env.EVIDENCE_AUDIT_DATABASE_URL || !values['storage-dir']) throw Error('Explicit operator read-only connection and storage directory required');
  const requested = values['review-fingerprint'] ?? [];
  const prior = values['prior-report'] === undefined ? null : await readPriorReview(values['prior-report'], requested);
  const { Pool } = await import('pg');
  const pool = new Pool({ connectionString: process.env.EVIDENCE_AUDIT_DATABASE_URL, max: 1, connectionTimeoutMillis: 5000 });
  try {
    const client = await pool.connect();
    try {
      const report = await inventoryEvidence(client, values['storage-dir'], {
        minAgeHours: Number(values['min-age-hours']), reviewFingerprints: prior?.reviewFingerprints ?? requested
      });
      console.log(JSON.stringify(prior ? { ...report, priorReport: prior.priorReport } : report, null, 2));
    }
    finally { client.release(); }
  } finally { await pool.end(); }
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) main().catch(() => { console.error('Evidence inventory failed; verify authorized read-only access and complete directory scope. No disposition made.'); process.exitCode = 1; });
