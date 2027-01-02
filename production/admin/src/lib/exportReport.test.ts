import { expect, it } from 'vitest';
import { cellText, collect, collectOffset, fileName, maxExportRows, money, rowCount, time, type Report } from './exportReport';

const range = (n: number, from = 0) => Array.from({ length: n }, (_, i) => ({ id: from + i }));

it('reads every page, in order, by cursor and by position', async () => {
  const cursors: (number | null)[] = [], offsets: number[] = [];
  const byCursor = await collect<{ id: number }, number>(async (c) => { cursors.push(c); const at = c ?? 0; return { items: range(100, at), nextCursor: at < 200 ? at + 100 : null }; });
  const byOffset = await collectOffset(async (o) => { offsets.push(o); return { items: range(o < 200 ? 100 : 7, o), hasMore: o < 200 }; });
  expect([byCursor.length, cursors, byOffset.length, offsets]).toEqual([300, [null, 100, 200], 207, [0, 100, 200]]);
});

it('allows exactly the limit and refuses more instead of cutting the list', async () => {
  expect(await collect<{ id: number }, number>(async () => ({ items: range(maxExportRows), nextCursor: null }))).toHaveLength(maxExportRows);
  await expect(collect<{ id: number }, number>(async () => ({ items: range(maxExportRows), nextCursor: 1 }))).rejects.toMatchObject({ code: 'export_too_large' });
  await expect(collectOffset(async (o) => ({ items: range(100, o), hasMore: true }))).rejects.toMatchObject({ code: 'export_too_large' });
});

it('refuses a list that moved while it was read', async () => {
  await expect(collectOffset(async (o) => ({ items: range(2, o ? 1 : 0), hasMore: o === 0 }))).rejects.toMatchObject({ code: 'export_changed' });
  await expect(collectOffset(async () => ({ items: [], hasMore: true }))).rejects.toMatchObject({ code: 'export_changed' });
});

it('prints money exactly, times in UTC and nothing for a missing value', () => {
  expect([cellText(money('-123456')), cellText(money('900719925474099301')), cellText(money(null)), cellText(time('2027-01-02T03:04:00Z')), cellText(0), cellText('')])
    .toEqual(['-USD 1,234.56', 'USD 9,007,199,254,740,993.01', '—', '2 Jan 2027, 03:04 UTC', '0', '—']);
});

it('counts the rows of every table and makes a safe file name', () => {
  const report: Report = { title: 'Investor statement', subject: 'Zoë / ../علي (P-1)', sections: [{ title: 'A', columns: ['x'], rows: [[1], [2]] }, { title: 'B', columns: ['x'], rows: [[3]] }] };
  expect([rowCount(report), fileName(report, 'pdf', '2027-01-02T00:00:00Z')]).toEqual([3, 'shehnat-investor-statement-zo-p-1-2027-01-02.pdf']);
});
