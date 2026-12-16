import 'dart:convert';

/// The two statement files the demo can produce from its transaction rows.
List<int> statementCsv(List<List<String>> rows) => utf8.encode(
  '${rows.map((row) => row.map((v) => '"${v.replaceAll('"', '""')}"').join(',')).join('\r\n')}\r\n',
);

/// A one-page text PDF. Rows beyond the page are counted, not drawn.
List<int> statementPdf(List<List<String>> rows) {
  const fit = 55;
  final lines = [
    'DEMO STATEMENT - PRETEND MONEY',
    ...rows.take(fit).map((row) => row.join('   ')),
    if (rows.length > fit) '${rows.length - fit} more rows: use the CSV file.',
  ];
  final text = lines
      .map((l) => l.replaceAll(RegExp(r'[^\x20-\x7e]'), ' '))
      .map(
        (l) =>
            '(${l.replaceAllMapped(RegExp(r'[\\()]'), (m) => '\\${m[0]}')}) Tj T*',
      )
      .join('\n');
  final content = 'BT /F1 8 Tf 40 800 Td 13 TL\n$text\nET';
  final objects = [
    '<</Type/Catalog/Pages 2 0 R>>',
    '<</Type/Pages/Kids[3 0 R]/Count 1>>',
    '<</Type/Page/Parent 2 0 R/MediaBox[0 0 595 842]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>',
    '<</Length ${content.length}>>\nstream\n$content\nendstream',
    '<</Type/Font/Subtype/Type1/BaseFont/Courier>>',
  ];
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<</Size ${objects.length + 1}/Root 1 0 R>>\nstartxref\n$xref\n%%EOF',
  );
  return latin1.encode(out.toString());
}
