import { ApiError } from '../api/client';
import { dateTime, usd } from './format';

/** Money stays exact cents and times stay ISO until a file is written, so Excel gets real numbers and dates. */
export type Cell = string | number | null | undefined | { usd: string | null | undefined } | { time: string | null | undefined };
export interface Section { title: string; columns: string[]; rows: Cell[][] }
export interface Report {
  title: string;
  /** Who or what the report is about, for example one investor. */
  subject?: string;
  /** The filters and dates that were applied. */
  filters?: [string, string][];
  /** A limit of the data that the reader must know. */
  note?: string;
  sections: Section[];
}
export interface ExportStamp { exportId: string; exportedAt: string }

/** The limit the owner approved for audit log exports, used for every list. */
export const maxExportRows = 1000;

export const money = (cents: string | null | undefined): Cell => ({ usd: cents });
export const time = (iso: string | null | undefined): Cell => ({ time: iso });
export const facts = (title: string, rows: [string, Cell][]): Section => ({ title, columns: ['Item', 'Value'], rows });
export const rowCount = (report: Report) => report.sections.reduce((sum, s) => sum + s.rows.length, 0);

const filled = (v: unknown) => v !== null && v !== undefined && v !== '';
export function cellText(cell: Cell): string {
  if (typeof cell === 'object' && cell !== null) return 'usd' in cell ? usd(cell.usd) : dateTime(cell.time);
  return filled(cell) ? String(cell) : '—';
}

// An export is complete or it fails: it is never cut short without saying so.
function add<T>(all: T[], items: T[], more: boolean): void {
  all.push(...items);
  if (all.length > maxExportRows || (more && all.length === maxExportRows)) throw new ApiError(422, 'export_too_large');
  if (more && !items.length) throw new ApiError(409, 'export_changed');
}

export async function collect<T, C>(load: (cursor: C | null) => Promise<{ items: T[]; nextCursor: C | null }>): Promise<T[]> {
  const all: T[] = [];
  let cursor: C | null = null;
  do {
    const page: { items: T[]; nextCursor: C | null } = await load(cursor);
    add(all, page.items, page.nextCursor !== null);
    cursor = page.nextCursor;
  } while (cursor !== null);
  return all;
}

/** For lists paged by position, where a record added meanwhile would repeat a row. */
export async function collectOffset<T>(load: (offset: number) => Promise<{ items: T[]; hasMore: boolean }>): Promise<T[]> {
  const all: T[] = [];
  let more = true;
  while (more) {
    const page = await load(all.length);
    more = page.hasMore;
    add(all, page.items, more);
  }
  if (new Set(all.map((x) => JSON.stringify(x))).size !== all.length) throw new ApiError(409, 'export_changed');
  return all;
}

export function fileName(report: Report, format: 'pdf' | 'xlsx', exportedAt: string): string {
  const slug = `${report.title} ${report.subject ?? ''}`.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 80);
  return `shehnat-${slug}-${exportedAt.slice(0, 10)}.${format}`;
}
