import 'ocr_document.dart';

class ScannedMarkRow {
  const ScannedMarkRow({
    required this.usn,
    required this.name,
    required this.marks,
  });

  final String usn;
  final String name;
  final int marks;
}

List<ScannedMarkRow> parseMarksTable(OcrDocument document) {
  final rows = _groupRows(document.tokens);
  for (var headerIndex = 0; headerIndex < rows.length; headerIndex++) {
    final header = rows[headerIndex].tokens;
    final usnHeader = header.where(_isUsnHeader).toList();
    final subjectHeaderX = header
        .where((token) => _normalized(token).contains('SUBJECT'))
        .map((token) => token.centerX)
        .toList();
    final nameHeader = header.where((token) {
      if (!_isStudentNameHeader(token)) return false;
      return subjectHeaderX.every((x) => (x - token.centerX).abs() > 100);
    }).toList();
    final markHeader = header.where(_isMarksHeader).toList();
    if (usnHeader.isEmpty || nameHeader.isEmpty || markHeader.isEmpty) {
      continue;
    }

    final usnX = usnHeader.first.centerX;
    final nameX = nameHeader.first.centerX;
    final marksX = markHeader.first.centerX;
    if ((usnX - nameX).abs() < 12 ||
        (usnX - marksX).abs() < 12 ||
        (nameX - marksX).abs() < 12) {
      continue;
    }

    final parsed = <ScannedMarkRow>[];
    for (final row in rows.skip(headerIndex + 1)) {
      final usnTokens = <OcrToken>[];
      final nameTokens = <OcrToken>[];
      final marksTokens = <OcrToken>[];
      for (final token in row.tokens) {
        final distances = [
          (column: 'usn', distance: (token.centerX - usnX).abs()),
          (column: 'name', distance: (token.centerX - nameX).abs()),
          (column: 'marks', distance: (token.centerX - marksX).abs()),
        ]..sort((a, b) => a.distance.compareTo(b.distance));
        final nearestWindow = distances[1].distance * 0.95;
        if (distances.first.distance > nearestWindow) continue;
        switch (distances.first.column) {
          case 'usn':
            usnTokens.add(token);
            break;
          case 'name':
            nameTokens.add(token);
            break;
          case 'marks':
            marksTokens.add(token);
            break;
        }
      }

      final usn = usnTokens
          .map((token) => token.text)
          .join()
          .replaceAll(RegExp(r'[^A-Za-z0-9/-]'), '')
          .toUpperCase();
      final name = nameTokens
          .map((token) => token.text)
          .join(' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final markText = marksTokens.map((token) => token.text).join(' ');
      final markValue = RegExp(r'\d+').firstMatch(markText)?.group(0);
      final marks = int.tryParse(markValue ?? '');

      if (usn.length >= 3 &&
          usn.length <= 30 &&
          name.isNotEmpty &&
          marks != null) {
        parsed.add(ScannedMarkRow(usn: usn, name: name, marks: marks));
      }
    }

    if (parsed.isNotEmpty) return parsed;
  }
  return const [];
}

Map<String, String> parseLabeledMarks(String text) {
  final patterns = <String, List<RegExp>>{
    'usn': [
      RegExp(
        r'^\s*(?:student\s*)?(?:usn|register\s*(?:no\.?|number)?|roll\s*(?:no\.?|number)?|student\s*id)\s*[:=\-]\s*(.+?)\s*$',
        caseSensitive: false,
      ),
    ],
    'name': [
      RegExp(
        r'^\s*(?:student|candidate)\s+name\s*[:=\-]\s*(.+?)\s*$',
        caseSensitive: false,
      ),
      RegExp(r'^\s*name\s*[:=\-]\s*(.+?)\s*$', caseSensitive: false),
    ],
    'course': [
      RegExp(r'^\s*course\s*[:=\-]\s*(.+?)\s*$', caseSensitive: false),
    ],
    'semester': [
      RegExp(
        r'^\s*(?:semester|sem)\s*[:=\-]\s*(\d+)\s*$',
        caseSensitive: false,
      ),
    ],
    'section': [
      RegExp(r'^\s*section\s*[:=\-]\s*(.+?)\s*$', caseSensitive: false),
    ],
    'subjectCode': [
      RegExp(
        r'^\s*subject\s*(?:code|id)\s*[:=\-]\s*(.+?)\s*$',
        caseSensitive: false,
      ),
    ],
    'subjectName': [
      RegExp(
        r'^\s*subject\s*(?:name|title)?\s*[:=\-]\s*(.+?)\s*$',
        caseSensitive: false,
      ),
    ],
    'marks': [
      RegExp(
        r'^\s*(?:marks?\s*(?:obtained|scored|secured)|score|obtained)\s*[:=\-]\s*(\d+)\s*$',
        caseSensitive: false,
      ),
      RegExp(r'^\s*marks?\s*[:=\-]\s*(\d+)\s*$', caseSensitive: false),
    ],
    'maxMarks': [
      RegExp(
        r'^\s*(?:maximum|max|full)\s*marks?\s*[:=\-]\s*(\d+)\s*$',
        caseSensitive: false,
      ),
    ],
    'attended': [
      RegExp(
        r'^\s*(?:classes\s*)?attended\s*[:=\-]\s*(\d+)\s*$',
        caseSensitive: false,
      ),
    ],
    'conducted': [
      RegExp(
        r'^\s*(?:classes\s*)?conducted\s*[:=\-]\s*(\d+)\s*$',
        caseSensitive: false,
      ),
    ],
  };

  final result = <String, String>{};
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    for (final entry in patterns.entries) {
      if (result.containsKey(entry.key)) continue;
      for (final pattern in entry.value) {
        final match = pattern.firstMatch(line);
        final value = match?.group(1)?.trim();
        if (value != null && value.isNotEmpty) {
          result[entry.key] = value;
          break;
        }
      }
    }
  }
  return result;
}

class _OcrRow {
  _OcrRow(this.tokens);

  final List<OcrToken> tokens;
  double get centerY =>
      tokens.fold<double>(0, (sum, token) => sum + token.centerY) /
      tokens.length;
  double get height =>
      tokens.fold<double>(0, (sum, token) => sum + token.height) /
      tokens.length;
}

List<_OcrRow> _groupRows(List<OcrToken> input) {
  final tokens = [...input]..sort((a, b) => a.centerY.compareTo(b.centerY));
  final rows = <_OcrRow>[];
  for (final token in tokens) {
    if (rows.isEmpty) {
      rows.add(_OcrRow([token]));
      continue;
    }
    final last = rows.last;
    final tolerance = (token.height + last.height) * 0.45;
    if ((token.centerY - last.centerY).abs() <= tolerance) {
      last.tokens.add(token);
    } else {
      rows.add(_OcrRow([token]));
    }
  }
  for (final row in rows) {
    row.tokens.sort((a, b) => a.left.compareTo(b.left));
  }
  return rows;
}

String _normalized(OcrToken token) =>
    token.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

bool _isUsnHeader(OcrToken token) {
  final word = _normalized(token);
  return word == 'USN' ||
      word == 'ID' ||
      word == 'ROLL' ||
      word == 'ROLLNO' ||
      word == 'REGISTER' ||
      word == 'REGISTERNO' ||
      word == 'REG' ||
      word == 'REGNO';
}

bool _isStudentNameHeader(OcrToken token) {
  if (_normalized(token) != 'NAME') return false;
  // Ignore a Subject Name heading when it is part of the same header row.
  return true;
}

bool _isMarksHeader(OcrToken token) {
  final word = _normalized(token);
  return word.contains('MARK') || word == 'SCORE' || word == 'OBTAINED';
}
