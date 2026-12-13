import { createHash } from 'node:crypto';
import { lstat, opendir } from 'node:fs/promises';
import { isAbsolute, join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

const keyPattern = /^[a-f0-9]{64}$/;
const maxItems = 100000;
const maxReviewFingerprints = 1000;
const day = 24 * 60 * 60 * 1000;
const digest = key => createHash('sha256').update(key).digest('hex');
const referenceSql = `SELECT DISTINCT storage_key FROM public.document_versions
  WHERE storage_key ~ '^[a-f0-9]{64}$' ORDER BY storage_key LIMIT $1`;

// Only compare metadata. A candidate is not proof of an orphan or permission to delete.
export async function inventoryEvidence(client, root, { minAgeHours = 24, now = Date.now(), reviewFingerprints = [] } = {}) {
  if (!isAbsolute(root ?? '') || !Number.isSafeInteger(minAgeHours) || minAgeHours < 24 || minAgeHours > 8760 || !Number.isFinite(now)) throw Error('Invalid inventory scope');
  if (!Array.isArray(reviewFingerprints) || reviewFingerprints.length > maxReviewFingerprints ||
    reviewFingerprints.some(value => typeof value !== 'string' || !keyPattern.test(value)) ||
    new Set(reviewFingerprints).size !== reviewFingerprints.length) throw Error('Invalid review fingerprints');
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
      disposition: 'review-only; not proof of orphanhood or authorization to delete' };
  } finally { await client.query('ROLLBACK'); }
}

async function main() {
  const { values } = parseArgs({ options: { 'storage-dir': { type: 'string' }, 'min-age-hours': { type: 'string', default: '24' }, 'review-fingerprint': { type: 'string', multiple: true } }, strict: true });
  if (!process.env.EVIDENCE_AUDIT_DATABASE_URL || !values['storage-dir']) throw Error('Explicit operator read-only connection and storage directory required');
  const { Pool } = await import('pg');
  const pool = new Pool({ connectionString: process.env.EVIDENCE_AUDIT_DATABASE_URL, max: 1, connectionTimeoutMillis: 5000 });
  try {
    const client = await pool.connect();
    try { console.log(JSON.stringify(await inventoryEvidence(client, values['storage-dir'], { minAgeHours: Number(values['min-age-hours']), reviewFingerprints: values['review-fingerprint'] ?? [] }), null, 2)); }
    finally { client.release(); }
  } finally { await pool.end(); }
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) main().catch(() => { console.error('Evidence inventory failed; verify authorized read-only access and complete directory scope. No disposition made.'); process.exitCode = 1; });
