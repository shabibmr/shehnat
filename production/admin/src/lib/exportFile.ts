import { jsPDF } from 'jspdf';
import autoTable from 'jspdf-autotable';
import writeExcelFile from 'write-excel-file/universal';
import { cellText, type Cell, type ExportStamp, type Report } from './exportReport';
import { dateTime } from './format';

const about = (report: Report, stamp: ExportStamp): [string, string][] => [
  ...(report.subject ? [['About', report.subject] as [string, string]] : []),
  ...(report.filters ?? []),
  ...(report.note ? [['Note', report.note] as [string, string]] : []),
  ['Exported', dateTime(stamp.exportedAt)],
  ['Export reference', stamp.exportId],
];

const header = { fontWeight: 'bold', backgroundColor: '#E8EDF3' } as const;
function excelCell(cell: Cell) {
  if (cell === null || cell === undefined || cell === '') return null;
  if (typeof cell === 'number') return { type: Number, value: cell };
  if (typeof cell === 'string') return { type: String, value: cell };
  if ('usd' in cell) {
    // Excel keeps 15 digits. Anything longer stays as exact text.
    if (!cell.usd || !/^-?\d+$/.test(cell.usd)) return null;
    return Number.isSafeInteger(Number(cell.usd)) && cell.usd.replace('-', '').length <= 15
      ? { type: Number, value: Number(cell.usd) / 100, format: '#,##0.00' }
      : { type: String, value: cellText(cell) };
  }
  return cell.time && Number.isFinite(Date.parse(cell.time)) ? { type: Date, value: new Date(cell.time), format: 'yyyy-mm-dd hh:mm' } : null;
}

/** Excel refuses long, repeated or punctuated sheet names. */
function sheetNames(titles: string[]): string[] {
  const used = new Set<string>();
  return titles.map((title) => {
    const base = title.replace(/[[\]:*?/\\]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 31) || 'Sheet';
    let name = base;
    for (let n = 2; used.has(name.toLowerCase()); n++) name = `${base.slice(0, 31 - ` ${n}`.length).trim()} ${n}`;
    used.add(name.toLowerCase());
    return name;
  });
}

/** One sheet for each table with its headings in row 1, ready to sort and filter, then an About sheet. */
export async function toExcel(report: Report, stamp: ExportStamp): Promise<Blob> {
  const sections = [...report.sections, { title: 'About this export', columns: ['Item', 'Value'], rows: [['Report', report.title], ['Currency and time', 'Amounts in USD, times in UTC'], ...about(report, stamp)] as Cell[][] }];
  const names = sheetNames(sections.map((s) => s.title));
  return writeExcelFile(sections.map((s, i) => ({
    sheet: names[i]!,
    stickyRowsCount: 1,
    columns: s.columns.map((label, c) => ({ width: Math.min(60, Math.max(label.length, ...s.rows.map((r) => cellText(r[c]).length)) + 2) })),
    data: [s.columns.map((value) => ({ type: String, value, ...header })), ...s.rows.map((r) => r.map(excelCell))],
  }))).toBlob();
}

const font = 'IBMPlexSansArabic';
/** jsPDF draws left to right, so each run of joined Arabic letters is turned round. Numbers and brackets stay where they are. */
export const turnArabic = (line: string) => line.replace(/[\u0620-\u065f\u066e-\u06ef\u06fa-\u06ff\ufb50-\ufdff\ufe70-\ufefc]+(?: +[\u0620-\u065f\u066e-\u06ef\u06fa-\u06ff\ufb50-\ufdff\ufe70-\ufefc]+)*/g, (run) => [...run].reverse().join(''));
/** `fontBase64` covers Latin and Arabic names. A letter it lacks prints as ¤ and the file says so. */
export function toPdf(report: Report, stamp: ExportStamp, fontBase64: string): Blob {
  const wide = report.sections.some((s) => s.columns.length > 6);
  const doc = new jsPDF({ orientation: wide ? 'landscape' : 'portrait', unit: 'pt', format: 'a4' });
  doc.addFileToVFS(`${font}.ttf`, fontBase64);
  doc.addFont(`${font}.ttf`, font, 'normal');
  doc.setFont(font, 'normal');
  const glyphs = (doc.getFont() as unknown as { metadata: { characterToGlyph: (code: number) => number | undefined } }).metadata;
  const has = (c: string) => !!glyphs.characterToGlyph(c.codePointAt(0)!);
  const join = (doc as unknown as { processArabic: (line: string) => string }).processArabic;
  // Joined forms the font lacks fall back to the plain letter.
  const visual = (line: string) => turnArabic(Array.from(join(line), (c) => (has(c) ? c : c.normalize('NFKC'))).join(''));
  const draw = doc.text.bind(doc);
  doc.text = (value, ...rest) => draw(Array.isArray(value) ? value.map(visual) : visual(value), ...rest);
  let missing = false;
  const text = (value: string) => Array.from(value, (c) => {
    if (/\s/.test(c)) return ' ';
    if (has(c)) return c;
    missing = true;
    return '¤';
  }).join('');
  const margin = 36, width = doc.internal.pageSize.getWidth(), height = doc.internal.pageSize.getHeight();
  const styles = { font, fontStyle: 'normal', fontSize: 8, cellPadding: 4, overflow: 'linebreak' } as const;
  const sections = report.sections.map((s) => ({ ...s, title: text(s.title), columns: s.columns.map(text), body: s.rows.map((r) => r.map((c) => text(cellText(c)))) }));
  const title = text(report.title), facts = about(report, stamp).map((r) => r.map(text));
  if (missing) facts.push(['Letters', 'Some letters cannot be printed in this PDF and show as ¤. The Excel file has them all.']);
  doc.setFontSize(16);
  doc.text(title, margin, margin + 10);
  autoTable(doc, { startY: margin + 22, margin, theme: 'plain', styles: { ...styles, cellPadding: 2 }, columnStyles: { 0: { cellWidth: 100, textColor: 90 } }, body: facts });
  const end = () => (doc as unknown as { lastAutoTable: { finalY: number } }).lastAutoTable.finalY;
  for (const s of sections) {
    let y = end() + 24;
    // Keep a heading with the first rows of its table.
    if (y > height - 110) { doc.addPage(); y = margin + 10; }
    doc.setFont(font, 'normal');
    doc.setFontSize(11);
    doc.setTextColor(20);
    doc.text(s.title, margin, y);
    const right = s.columns.map((_, c) => s.rows.some((r) => typeof r[c] === 'number' || (typeof r[c] === 'object' && r[c] !== null && 'usd' in (r[c] as object))) && s.columns.length > 2);
    autoTable(doc, {
      startY: y + 8, margin: { top: margin, left: margin, right: margin, bottom: margin + 14 }, theme: 'grid', styles,
      headStyles: { font, fontStyle: 'normal', fillColor: [232, 237, 243], textColor: 20 },
      head: [s.columns.map((content, c) => ({ content, styles: { halign: right[c] ? 'right' as const : 'left' as const } }))],
      columnStyles: Object.fromEntries(right.map((r, c) => [c, { halign: r ? 'right' as const : 'left' as const }])),
      body: s.body.length ? s.body : [[{ content: 'Nothing to show.', colSpan: s.columns.length }]],
    });
  }
  const pages = doc.getNumberOfPages();
  for (let p = 1; p <= pages; p++) {
    doc.setPage(p);
    doc.setFont(font, 'normal');
    doc.setFontSize(7);
    doc.setTextColor(110);
    doc.text(`Shehnat · Confidential · ${stamp.exportId}`, margin, height - 20);
    doc.text(`Page ${p} of ${pages}`, width - margin, height - 20, { align: 'right' });
  }
  return doc.output('blob');
}
