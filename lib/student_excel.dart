import 'package:excel/excel.dart';

import 'student_csv.dart';

/// Reads the first worksheet as the same student roster format accepted by
/// [studentCsv]. The worksheet must start with the standard five headers.
List<Map<String, dynamic>> studentExcel(List<int> bytes) {
  try {
    final workbook = Excel.decodeBytes(bytes);
    final sheet = workbook.tables.values.firstWhere(
      (candidate) => candidate.maxRows > 0,
      orElse: () => throw const FormatException('The Excel file is empty.'),
    );

    final csv = sheet.rows
        .map((row) {
          final cells = row
              .map<String>((cell) => _cellText(cell?.value))
              .toList();
          while (cells.isNotEmpty && cells.last.trim().isEmpty) {
            cells.removeLast();
          }
          return cells.map(_quoteCsv).join(',');
        })
        .join('\n');

    return studentCsv(csv);
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException(
      'Unable to read this Excel file. Save it as .xlsx and try again.',
    );
  }
}

String _cellText(CellValue? value) {
  if (value == null) return '';
  if (value is TextCellValue) return _textSpan(value.value);
  if (value is IntCellValue) return value.value.toString();
  if (value is DoubleCellValue) {
    return value.value == value.value.roundToDouble()
        ? value.value.toInt().toString()
        : value.value.toString();
  }
  if (value is BoolCellValue) return value.value ? 'TRUE' : 'FALSE';
  if (value is DateCellValue) {
    return value.asDateTimeLocal().toIso8601String().split('T').first;
  }
  if (value is TimeCellValue) return value.asDuration().toString();
  if (value is DateTimeCellValue) {
    return value.asDateTimeLocal().toIso8601String();
  }
  if (value is FormulaCellValue) {
    throw const FormatException(
      'Replace formulas with their values before importing.',
    );
  }
  return '';
}

String _textSpan(TextSpan span) =>
    '${span.text ?? ''}${span.children?.map(_textSpan).join() ?? ''}';

String _quoteCsv(String value) {
  if (!value.contains(RegExp(r'[,"\r\n]'))) return value;
  return '"${value.replaceAll('"', '""')}"';
}
