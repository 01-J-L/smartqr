import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';

class ExcelSheetData {
  const ExcelSheetData({
    required this.name,
    required this.headers,
    required this.rows,
  });

  final String name;
  final List<String> headers;
  final List<List<Object?>> rows;
}

Future<String> saveExcelWorkbook({
  required String fileName,
  required List<ExcelSheetData> sheets,
}) {
  return FileSaver.instance.saveFile(
    name: fileName,
    bytes: buildExcelBytes(sheets),
    fileExtension: 'xlsx',
    mimeType: MimeType.microsoftExcel,
  );
}

Uint8List buildExcelBytes(List<ExcelSheetData> sheets) {
  final workbook = Excel.createExcel();
  final defaultSheet = workbook.getDefaultSheet();

  for (final data in sheets) {
    final sheet = workbook[data.name];
    sheet.appendRow(
      data.headers.map<CellValue?>((header) => TextCellValue(header)).toList(),
    );
    for (final row in data.rows) {
      sheet.appendRow(row.map<CellValue?>(_toCell).toList());
    }
    for (var column = 0; column < data.headers.length; column++) {
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0))
          .cellStyle = CellStyle(
        bold: true,
        fontColorHex: ExcelColor.white,
        backgroundColorHex: ExcelColor.blueGrey,
      );
    }
  }

  if (defaultSheet != null &&
      sheets.every((sheet) => sheet.name != defaultSheet)) {
    workbook.delete(defaultSheet);
  }

  final bytes = workbook.encode();
  if (bytes == null) {
    throw Exception('The Excel workbook could not be created.');
  }
  return Uint8List.fromList(bytes);
}

CellValue? _toCell(Object? value) {
  return switch (value) {
    null => null,
    int number => IntCellValue(number),
    double number => DoubleCellValue(number),
    bool flag => BoolCellValue(flag),
    DateTime date => TextCellValue(formatExportDateTime(date)),
    _ => TextCellValue(value.toString()),
  };
}

String exportDateStamp([DateTime? date]) {
  final local = (date ?? DateTime.now()).toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)}';
}

String formatExportDateTime(Object? value) {
  final parsed =
      value is DateTime ? value : DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) return value?.toString() ?? '';
  final local = parsed.toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}';
}

String _two(int value) => value.toString().padLeft(2, '0');
