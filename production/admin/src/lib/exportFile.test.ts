import { readFileSync } from 'node:fs';
import { strFromU8, unzipSync } from 'fflate';
import { expect, it } from 'vitest';
import { toExcel, toPdf, turnArabic } from './exportFile';
import { money, time, type Report } from './exportReport';

const font = readFileSync('src/assets/IBMPlexSansArabic-Regular.ttf').toString('base64');
const stamp = { exportId: '00000000-0000-4000-8000-000000000001', exportedAt: '2027-01-02T03:04:00Z' };
const report: Report = {
  title: 'Investor transactions', subject: 'Zoë Šimková', filters: [['Type', 'All']],
  sections: [
    { title: 'Wallet: in/out [all] and a very long heading', columns: ['Name', 'Amount', 'Posted', 'Count'], rows: [['=HYPERLINK("http://x")', money('-123456'), time('2027-01-02T12:00:00Z'), 3], ['Big', money('900719925474099301'), time(null), null]] },
    { title: 'Wallet: in/out [all] and a very long heading', columns: ['Empty'], rows: [] },
  ],
};
async function sheets(r: Report) {
  const files = unzipSync(new Uint8Array(await (await toExcel(r, stamp)).arrayBuffer()));
  return (name: string) => strFromU8(files[name]!);
}

it('writes money and dates as real Excel values and never writes text as a formula', async () => {
  const read = await sheets(report), sheet = read('xl/worksheets/sheet1.xml');
  expect(sheet).toContain('<v>-1234.56</v>');
  expect(sheet).toContain('<v>46389.5</v>');
  expect(sheet).not.toContain('<f>');
  const text = read('xl/sharedStrings.xml');
  expect(text).toContain('=HYPERLINK(');
  expect(text).toContain('USD 9,007,199,254,740,993.01');
});

it('gives each table its own valid sheet and ends with what the file is', async () => {
  const read = await sheets(report), names = [...read('xl/workbook.xml').matchAll(/<sheet [^>]*name="([^"]+)"/g)].map((m) => m[1]!);
  expect(names).toEqual(['Wallet in out all and a very lo', 'Wallet in out all and a very 2', 'About this export']);
  expect(read('xl/sharedStrings.xml')).toContain(stamp.exportId);
});

it('writes a PDF with every row, over as many pages as it needs', async () => {
  const pdf = async (r: Report) => new TextDecoder('latin1').decode(await toPdf(r, stamp, font).arrayBuffer());
  const pages = (s: string) => s.match(/\/Type \/Page\b/g)!.length;
  const one = await pdf(report);
  expect(one.startsWith('%PDF-')).toBe(true);
  expect(pages(one)).toBe(1);
  const many = await pdf({ title: 'Long', sections: [{ title: 'Rows', columns: ['N'], rows: Array.from({ length: 300 }, (_, i) => [i]) }] });
  expect(pages(many)).toBeGreaterThan(5);
});

it('turns Arabic round for the PDF and leaves numbers, brackets and Latin text alone', () => {
  expect(turnArabic('Dates (\u0645\u062d\u062f \u0639\u0644\u064a) 12.5 kg')).toBe('Dates (\u064a\u0644\u0639 \u062f\u062d\u0645) 12.5 kg');
});
