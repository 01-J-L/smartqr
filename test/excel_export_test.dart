import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartqr/excel_export.dart';

void main() {
  test('builds a workbook with the requested sheets and values', () {
    final bytes = buildExcelBytes([
      ExcelSheetData(
        name: 'History',
        headers: const ['Queue No', 'Status'],
        rows: const [
          ['A001', 'WAITING'],
          ['A002', 'DONE'],
        ],
      ),
      ExcelSheetData(
        name: 'Summary',
        headers: const ['Metric', 'Value'],
        rows: const [
          ['Total Tickets', 2],
        ],
      ),
    ]);

    expect(bytes, isNotEmpty);

    final workbook = Excel.decodeBytes(bytes);
    expect(workbook.sheets.keys, containsAll(['History', 'Summary']));

    final history = workbook['History'];
    expect(history.rows.first.first?.value.toString(), 'Queue No');
    expect(history.rows[1][0]?.value.toString(), 'A001');
    expect(history.rows[2][1]?.value.toString(), 'DONE');

    final summary = workbook['Summary'];
    expect(summary.rows[1][0]?.value.toString(), 'Total Tickets');
    expect(summary.rows[1][1]?.value.toString(), '2');
  });

  test('formats export timestamps and file date stamps', () {
    final value = DateTime(2026, 1, 2, 3, 4);
    expect(formatExportDateTime(value), '2026-01-02 03:04');
    expect(exportDateStamp(value), '2026-01-02');
  });
}
