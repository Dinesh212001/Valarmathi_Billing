import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'report_format.dart';

enum ExportKind { excel, pdf }

/// Everything an export needs. Built from exactly the rows the user sees
/// (current branch, dates, search, filter and sort), never a page of them.
class ReportExportData {
  final String title, branch, rangeLabel, filterNote;
  final DateTime generatedAt, rangeEnd;
  final List<String> headers;
  final List<List<Object>> rows;
  final Set<int> moneyCols, qtyCols;
  final List<MapEntry<String, String>> summary;
  final Uint8List? logo; // optional company logo (PNG / JPG bytes)

  const ReportExportData({
    required this.title,
    required this.branch,
    required this.rangeLabel,
    required this.rangeEnd,
    required this.generatedAt,
    required this.headers,
    required this.rows,
    this.moneyCols = const {},
    this.qtyCols = const {},
    this.summary = const [],
    this.filterNote = '',
    this.logo,
  });

  List<int> get sumCols => <int>{...moneyCols, ...qtyCols}.toList()..sort();

  double total(int col) =>
      rows.fold<double>(0, (s, r) => s + (r[col] is num ? (r[col] as num).toDouble() : 0));
}

/// Sales_Register_Dec_2026.xlsx
String exportFileName(ReportExportData d, ExportKind kind) {
  final base = d.title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
  final ext = kind == ExportKind.excel ? 'xlsx' : 'pdf';
  return '${base}_${kMonths[d.rangeEnd.month - 1]}_${d.rangeEnd.year}.$ext';
}

class ReportExporter {
  // ------------------------------------------------------------- Excel

  /// Indian digit grouping with the rupee sign: 2,01,300.00 and 1,23,45,678.90
  static const _moneyFormat =
      r'[>=10000000]"₹"##\,##\,##\,##0.00;[>=100000]"₹"##\,##\,##0.00;"₹"##,##0.00';

  static String _sheetName(String title) {
    final s = title.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    if (s.isEmpty) return 'Report';
    return s.length > 31 ? s.substring(0, 31) : s;
  }

  static Uint8List buildExcel(ReportExportData d) {
    final excel = xl.Excel.createExcel();
    final name = _sheetName(d.title);
    excel.rename('Sheet1', name); // rename first, then take the sheet
    final sheet = excel[name];

    xl.ExcelColor hex(String h) => xl.ExcelColor.fromHexString(h);
    final blue = hex('#0759A5');
    final white = hex('#FFFFFF');
    final grey = hex('#5B6B7F');
    final zebra = hex('#F4F7FB');
    final softBlue = hex('#DCE6F2');
    final edge = xl.Border(borderStyle: xl.BorderStyle.Thin, borderColorHex: hex('#D5DCE6'));
    final strong = xl.Border(borderStyle: xl.BorderStyle.Medium, borderColorHex: blue);

    xl.CellValue cellValue(Object v) {
      if (v is DateTime) {
        if (v.hour != 0 || v.minute != 0) return xl.TextCellValue(fmtDateTime(v));
        return xl.DateCellValue(year: v.year, month: v.month, day: v.day);
      }
      if (v is int) return xl.IntCellValue(v);
      if (v is double) return xl.DoubleCellValue(v);
      return xl.TextCellValue(v.toString());
    }

    void put(int c, int r, xl.CellValue v, [xl.CellStyle? style]) => sheet.updateCell(
        xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r), v,
        cellStyle: style);

    final cache = <String, xl.CellStyle>{};
    xl.CellStyle styled(String key, xl.CellStyle Function() make) =>
        cache.putIfAbsent(key, make);

    xl.CellStyle body(String kind, bool odd) => styled('b$kind$odd', () {
          return xl.CellStyle(
            backgroundColorHex: odd ? zebra : xl.ExcelColor.none,
            horizontalAlign: kind == 'text'
                ? xl.HorizontalAlign.Left
                : (kind == 'date' ? xl.HorizontalAlign.Center : xl.HorizontalAlign.Right),
            verticalAlign: xl.VerticalAlign.Center,
            leftBorder: edge,
            rightBorder: edge,
            topBorder: edge,
            bottomBorder: edge,
            numberFormat: kind == 'money'
                ? xl.NumFormat.custom(formatCode: _moneyFormat)
                : (kind == 'date'
                    ? xl.NumFormat.custom(formatCode: 'dd-mm-yyyy')
                    : xl.NumFormat.standard_0),
          );
        });

    final isMoney = d.moneyCols;
    final isQty = d.qtyCols;
    String kindOf(int c, Object v) {
      if (isMoney.contains(c) && v is num) return 'money';
      if (isQty.contains(c) && v is num) return 'qty';
      if (v is DateTime && v.hour == 0 && v.minute == 0) return 'date';
      return 'text';
    }

    var r = 0;
    put(0, r++, xl.TextCellValue(kCompany),
        xl.CellStyle(bold: true, fontSize: 16, fontColorHex: blue));
    put(0, r++, xl.TextCellValue(d.title), xl.CellStyle(bold: true, fontSize: 13));
    final info = xl.CellStyle(fontColorHex: grey);
    put(0, r++, xl.TextCellValue('Branch: ${d.branch}     Period: ${d.rangeLabel}'), info);
    put(0, r++, xl.TextCellValue('Generated: ${fmtDateTime(d.generatedAt)}'), info);
    if (d.filterNote.isNotEmpty) put(0, r++, xl.TextCellValue(d.filterNote), info);
    r++;

    if (d.summary.isNotEmpty) {
      final label = xl.CellStyle(
          bold: true,
          backgroundColorHex: softBlue,
          leftBorder: edge,
          rightBorder: edge,
          topBorder: edge,
          bottomBorder: edge);
      final value = xl.CellStyle(
          horizontalAlign: xl.HorizontalAlign.Right,
          leftBorder: edge,
          rightBorder: edge,
          topBorder: edge,
          bottomBorder: edge);
      for (final s in d.summary) {
        put(0, r, xl.TextCellValue(s.key), label);
        put(1, r, xl.TextCellValue(s.value), value);
        r++;
      }
      r++;
    }

    final headRow = r;
    for (var c = 0; c < d.headers.length; c++) {
      final numeric = isMoney.contains(c) || isQty.contains(c);
      put(
        c,
        r,
        xl.TextCellValue(d.headers[c]),
        styled('head$numeric', () => xl.CellStyle(
              bold: true,
              fontColorHex: white,
              backgroundColorHex: blue,
              horizontalAlign: numeric ? xl.HorizontalAlign.Right : xl.HorizontalAlign.Center,
              verticalAlign: xl.VerticalAlign.Center,
              textWrapping: xl.TextWrapping.WrapText,
              leftBorder: edge,
              rightBorder: edge,
              topBorder: edge,
              bottomBorder: edge,
            )),
      );
    }
    sheet.setRowHeight(headRow, 30);
    r++;

    for (var i = 0; i < d.rows.length; i++) {
      final row = d.rows[i];
      for (var c = 0; c < row.length; c++) {
        put(c, r, cellValue(row[c]), body(kindOf(c, row[c]), i.isOdd));
      }
      r++;
    }

    if (d.rows.isNotEmpty && d.sumCols.isNotEmpty) {
      for (var c = 0; c < d.headers.length; c++) {
        final money = isMoney.contains(c);
        final style = styled('tot${money}${d.sumCols.contains(c)}', () => xl.CellStyle(
              bold: true,
              backgroundColorHex: softBlue,
              horizontalAlign: d.sumCols.contains(c)
                  ? xl.HorizontalAlign.Right
                  : xl.HorizontalAlign.Left,
              leftBorder: edge,
              rightBorder: edge,
              topBorder: strong,
              bottomBorder: edge,
              numberFormat: money
                  ? xl.NumFormat.custom(formatCode: _moneyFormat)
                  : xl.NumFormat.standard_0,
            ));
        if (c == 0) {
          put(c, r, xl.TextCellValue('Total'), style);
        } else if (d.sumCols.contains(c)) {
          put(c, r, xl.DoubleCellValue(d.total(c)), style);
        } else {
          put(c, r, xl.TextCellValue(''), style);
        }
      }
    }

    for (var c = 0; c < d.headers.length; c++) {
      var w = d.headers[c].length;
      for (final row in d.rows) {
        if (c < row.length) {
          final len = fmtCell(row[c], money: isMoney.contains(c)).length;
          if (len > w) w = len;
        }
      }
      sheet.setColumnWidth(c, (w + 4).clamp(12, 44).toDouble());
    }

    final bytes = excel.encode();
    if (bytes == null) throw Exception('Could not build the Excel file');
    return Uint8List.fromList(bytes);
  }

  // ------------------------------------------------------------- PDF

  static Future<Uint8List> buildPdf(ReportExportData d) async {
    final navy = PdfColor.fromHex('#0F2A4A');
    final grey = PdfColor.fromHex('#5B6B7F');
    final line = PdfColor.fromHex('#D5DCE6');
    final soft = PdfColor.fromHex('#EEF2F7');
    final wide = d.headers.length > 6;
    final fontSize = d.headers.length > 9 ? 7.0 : 8.5;

    pw.Widget cell(String text, {bool right = false, bool bold = false, PdfColor? color}) =>
        pw.Container(
          alignment: right ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: pw.Text(text,
              style: pw.TextStyle(
                  fontSize: fontSize,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                  color: color)),
        );

    final rightCols = d.sumCols.toSet();
    final widths = <int, pw.TableColumnWidth>{};
    for (var c = 0; c < d.headers.length; c++) {
      var len = d.headers[c].length;
      for (final row in d.rows.take(200)) {
        final l = fmtCell(row[c], money: d.moneyCols.contains(c), pdf: true).length;
        if (l > len) len = l;
      }
      widths[c] = pw.FlexColumnWidth((len / 8).clamp(1.0, 4.0).toDouble());
    }

    final tableRows = <pw.TableRow>[
      pw.TableRow(
        repeat: true,
        decoration: pw.BoxDecoration(color: navy),
        children: [
          for (var c = 0; c < d.headers.length; c++)
            cell(d.headers[c], right: rightCols.contains(c), bold: true, color: PdfColors.white),
        ],
      ),
      for (var i = 0; i < d.rows.length; i++)
        pw.TableRow(
          decoration: pw.BoxDecoration(color: i.isOdd ? soft : PdfColors.white),
          children: [
            for (var c = 0; c < d.headers.length; c++)
              cell(fmtCell(d.rows[i][c], money: d.moneyCols.contains(c), pdf: true),
                  right: rightCols.contains(c)),
          ],
        ),
      if (d.rows.isNotEmpty && d.sumCols.isNotEmpty)
        pw.TableRow(
          decoration: pw.BoxDecoration(color: PdfColor.fromHex('#DCE4EF')),
          children: [
            for (var c = 0; c < d.headers.length; c++)
              cell(
                c == 0
                    ? 'Total'
                    : (rightCols.contains(c)
                        ? fmtCell(d.total(c), money: d.moneyCols.contains(c), pdf: true)
                        : ''),
                right: rightCols.contains(c),
                bold: true,
              ),
          ],
        ),
    ];

    final doc = pw.Document(title: d.title, author: kCompany);
    doc.addPage(pw.MultiPage(
      pageFormat: wide ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 34),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text('$kCompany  |  ${d.title}',
                  style: pw.TextStyle(fontSize: 8, color: grey))),
      footer: (ctx) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Generated on ${fmtDateTime(d.generatedAt)}',
                style: pw.TextStyle(fontSize: 8, color: grey)),
            pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: pw.TextStyle(fontSize: 8, color: grey)),
          ],
        ),
      ),
      build: (ctx) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (d.logo != null)
              pw.Padding(
                padding: const pw.EdgeInsets.only(right: 10),
                child: pw.Image(pw.MemoryImage(d.logo!), height: 38),
              ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(kCompany,
                      style: pw.TextStyle(
                          fontSize: 17, fontWeight: pw.FontWeight.bold, color: navy)),
                  pw.SizedBox(height: 2),
                  pw.Text(d.title,
                      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 2),
                  pw.Text('Branch: ${d.branch}    Period: ${d.rangeLabel}',
                      style: pw.TextStyle(fontSize: 9, color: grey)),
                  if (d.filterNote.isNotEmpty)
                    pw.Text(d.filterNote, style: pw.TextStyle(fontSize: 9, color: grey)),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(color: line, thickness: 1),
        if (d.summary.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in d.summary)
                pw.Container(
                  width: 120,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: line, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(s.key, style: pw.TextStyle(fontSize: 7.5, color: grey)),
                      pw.SizedBox(height: 2),
                      pw.Text(s.value,
                          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: 12),
        ],
        if (d.rows.isEmpty)
          pw.Text('No records for the selected filters.',
              style: pw.TextStyle(fontSize: 10, color: grey))
        else
          pw.Table(
            columnWidths: widths,
            border: pw.TableBorder.all(color: line, width: 0.5),
            children: tableRows,
          ),
      ],
    ));
    return doc.save();
  }

  // ------------------------------------------------------------- Save / Share

  static String mime(ExportKind k) => k == ExportKind.excel
      ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
      : 'application/pdf';

  /// Builds the file, then saves it (share: false) or opens the native
  /// share sheet with the real file (share: true). Returns the file name.
  static Future<String> run(ReportExportData d, ExportKind kind, {required bool share}) async {
    final Uint8List bytes =
        kind == ExportKind.excel ? buildExcel(d) : await buildPdf(d);
    final name = exportFileName(d, kind);
    if (share) {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: mime(kind), name: name)],
        fileNameOverrides: [name],
        subject: '${d.title} - $kCompany',
        text: '${d.title}\nBranch: ${d.branch}\nPeriod: ${d.rangeLabel}',
      ));
    } else {
      // NOTE: if your file_picker version has a different save API, this is
      // the only call to adjust.
      await FilePicker.saveFile(
        dialogTitle: 'Save ${d.title}',
        fileName: name,
        bytes: bytes,
      );
    }
    return name;
  }
}
