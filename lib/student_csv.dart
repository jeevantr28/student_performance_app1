/// Reads a UTF-8 roster with quoted fields, escaped quotes and CRLF or LF.
List<Map<String, dynamic>> studentCsv(String input) {
  const columns = ['usn', 'name', 'course', 'semester', 'section'];
  final rows = <List<String>>[];
  var row = <String>[];
  var field = StringBuffer();
  var quoted = false;
  var closed = false;
  final source = input.replaceFirst(RegExp(r'^\uFEFF'), '');
  void endField() {
    row.add(field.toString().trim());
    field = StringBuffer();
    closed = false;
  }

  void endRow() {
    endField();
    if (row.length > 1 || row.first.isNotEmpty) rows.add(row);
    row = [];
  }

  for (var i = 0; i < source.length; i++) {
    final c = source[i];
    if (quoted) {
      if (c != '"') {
        field.write(c);
      } else if (i + 1 < source.length && source[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
        closed = true;
      }
    } else if (c == ',') {
      endField();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < source.length && source[i + 1] == '\n') i++;
      endRow();
    } else if (c == '"' && field.isEmpty && !closed) {
      quoted = true;
    } else if (closed || c == '"') {
      throw const FormatException('Invalid quoting in CSV.');
    } else {
      field.write(c);
    }
  }
  if (quoted) throw const FormatException('Unclosed quoted field.');
  endRow();
  if (rows.isEmpty) throw const FormatException('CSV is empty.');
  final header = rows.removeAt(0).map((v) => v.toLowerCase()).toList();
  if (header.length != 5 || !columns.every(header.contains)) {
    throw const FormatException(
      'Expected headers: usn,name,course,semester,section',
    );
  }
  if (rows.isEmpty || rows.length > 100) {
    throw const FormatException('Include 1 to 100 students per import.');
  }
  final ids = <String>{};
  final result = <Map<String, dynamic>>[];
  for (final (index, cells) in rows.indexed) {
    if (cells.length != 5 || cells.any((v) => v.isEmpty)) {
      throw FormatException('Record ${index + 1} needs five nonempty fields.');
    }
    final data = Map<String, dynamic>.fromIterables(header, cells);
    final id = (data['usn'] as String).toUpperCase();
    final semester = int.tryParse(data['semester']);
    if (id.length > 30 ||
        id.contains('/') ||
        id == '.' ||
        id == '..' ||
        RegExp(r'^__.*__$').hasMatch(id) ||
        !ids.add(id) ||
        semester == null ||
        semester < 1 ||
        semester > 8 ||
        data['name'].length > 100 ||
        data['course'].length > 60 ||
        data['section'].length > 20) {
      throw FormatException(
        'Check the USN, semester or field lengths in record ${index + 1}. USNs must be unique.',
      );
    }
    result.add({
      ...data,
      'usn': id,
      'semester': semester,
      'section': data['section'].toUpperCase(),
    });
  }
  return result;
}
