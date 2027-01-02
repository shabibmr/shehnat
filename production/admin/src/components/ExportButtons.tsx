import { useEffect, useRef, useState } from 'react';
import { captureApiSession } from '../api/client';
import { recordExport } from '../api/exports';
import fontUrl from '../assets/IBMPlexSansArabic-Regular.ttf?url';
import { fileName, rowCount, type ExportStamp, type Report } from '../lib/exportReport';
import { saveBlob } from '../lib/saveBlob';
import { ErrorNote } from './ui';

type Format = 'pdf' | 'xlsx';

async function font(): Promise<string> {
  const res = await fetch(fontUrl);
  if (!res.ok) throw new Error('PDF font unavailable');
  const bytes = new Uint8Array(await res.arrayBuffer());
  let binary = '';
  for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(binary);
}

/** The PDF and Excel writers are large, so they load only when someone exports. */
export async function renderReport(report: Report, format: Format, stamp: ExportStamp): Promise<Blob> {
  const files = await import('../lib/exportFile');
  return format === 'pdf' ? files.toPdf(report, stamp, await font()) : files.toExcel(report, stamp);
}

/**
 * Exports everything that matches, not only the page on screen. `build` reads it
 * again from the server, so the file follows the access this person has now.
 */
export function ExportButtons({ report, name, entityId, disabled, build, record }: {
  /** The name kept in the audit log, such as investor-statement. */
  report: string;
  /** What is exported, for screen readers when a page has several. */
  name: string;
  /** The investor, listing or broker the report is about. */
  entityId?: string;
  disabled?: boolean;
  build: () => Promise<Report>;
  /** Only for an export that the server already recorded while building it. */
  record?: () => ExportStamp;
}) {
  const [busy, setBusy] = useState<Format | null>(null);
  const [error, setError] = useState<unknown>(null);
  const [done, setDone] = useState(false);
  const open = useRef(true);
  useEffect(() => { open.current = true; return () => { open.current = false; }; }, []);
  async function run(format: Format) {
    setBusy(format); setError(null); setDone(false);
    const sameSession = captureApiSession();
    try {
      const data = await build();
      sameSession();
      if (!open.current) return;
      const stamp = record ? record() : await recordExport({ report, format, rows: rowCount(data), ...(entityId ? { entityId } : {}) });
      const blob = await renderReport(data, format, stamp);
      sameSession();
      if (!open.current) return;
      saveBlob(blob, fileName(data, format, stamp.exportedAt));
      setDone(true);
    } catch (e) {
      if (open.current) setError(e);
    } finally {
      if (open.current) setBusy(null);
    }
  }
  const button = (format: Format, label: string) => (
    <button type="button" className="btn btn-secondary btn-sm" disabled={disabled || busy !== null} aria-label={`${label}: ${name}`} onClick={() => void run(format)}>
      {busy === format ? 'Preparing…' : label}
    </button>
  );
  return (
    <div className="export-actions">
      {button('pdf', 'Export PDF')}
      {button('xlsx', 'Export Excel')}
      {done && <span className="muted" role="status">Downloaded.</span>}
      {error !== null && <ErrorNote error={error} />}
    </div>
  );
}
