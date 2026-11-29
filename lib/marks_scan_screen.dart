import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'marks_sheet_parser.dart';
import 'ocr_service.dart';

class MarksScanScreen extends StatefulWidget {
  const MarksScanScreen({super.key});

  @override
  State<MarksScanScreen> createState() => _MarksScanScreenState();
}

class _MarksScanScreenState extends State<MarksScanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _studentUsn = TextEditingController();
  final _studentName = TextEditingController();
  final _course = TextEditingController();
  final _section = TextEditingController();
  final _subjectCode = TextEditingController();
  final _subjectName = TextEditingController();
  final _marks = TextEditingController();
  final _maxMarks = TextEditingController(text: '50');
  final _attended = TextEditingController(text: '0');
  final _conducted = TextEditingController(text: '0');
  final _picker = ImagePicker();

  int _semester = 1;
  bool _scanning = false;
  bool _saving = false;
  bool _tableMode = false;
  String? _rawText;
  List<_BatchStudent> _batch = [];

  bool get _canScan =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void dispose() {
    for (final controller in [
      _studentUsn,
      _studentName,
      _course,
      _section,
      _subjectCode,
      _subjectName,
      _marks,
      _maxMarks,
      _attended,
      _conducted,
    ]) {
      controller.dispose();
    }
    for (final student in _batch) {
      student.dispose();
    }
    super.dispose();
  }

  Future<void> _scan() async {
    if (!_canScan) {
      _message('Paper scanning is available in the Android app.');
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose a photo'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    setState(() => _scanning = true);
    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        imageQuality: 95,
      );
      if (image == null) return;

      final document = await readPaperImage(image.path);
      final tableRows = parseMarksTable(document);
      final labeled = parseLabeledMarks(document.text);
      if (!mounted) return;

      setState(() {
        _rawText = document.text;
        if (tableRows.isNotEmpty) {
          for (final student in _batch) {
            student.dispose();
          }
          _tableMode = true;
          _batch = tableRows.map(_BatchStudent.fromScanned).toList();
          _studentUsn.clear();
          _studentName.clear();
          _marks.clear();
        } else {
          _tableMode = false;
          _studentUsn.text = labeled['usn'] ?? '';
          _studentName.text = labeled['name'] ?? '';
          _course.text = labeled['course'] ?? _course.text;
          _section.text = labeled['section'] ?? _section.text;
          _subjectCode.text = labeled['subjectCode'] ?? _subjectCode.text;
          _subjectName.text = labeled['subjectName'] ?? _subjectName.text;
          _marks.text = labeled['marks'] ?? '';
          _maxMarks.text = labeled['maxMarks'] ?? _maxMarks.text;
          _attended.text = labeled['attended'] ?? _attended.text;
          _conducted.text = labeled['conducted'] ?? _conducted.text;
          final semester = int.tryParse(labeled['semester'] ?? '');
          if (semester != null && semester >= 1 && semester <= 8) {
            _semester = semester;
          }
          for (final student in _batch) {
            student.dispose();
          }
          _batch = [];
        }
      });

      final count = tableRows.length;
      _message(
        count > 0
            ? 'Read $count student rows. Review each value before saving.'
            : 'Paper scanned. Review the values and complete any blank fields.',
      );
    } catch (error) {
      if (mounted) _message('Could not read this paper: $error');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  int? _wholeNumber(String value) => int.tryParse(value.trim());

  bool _validUsn(String value) {
    final usn = value.trim().toUpperCase();
    return usn.isNotEmpty &&
        usn.length <= 30 &&
        !usn.contains('/') &&
        usn != '.' &&
        usn != '..' &&
        !RegExp(r'^__.*__$').hasMatch(usn);
  }

  void _toggleEntryMode() {
    setState(() {
      if (!_tableMode) {
        _batch = [
          _BatchStudent(
            usn: TextEditingController(text: _studentUsn.text),
            name: TextEditingController(text: _studentName.text),
            marks: TextEditingController(text: _marks.text),
          ),
        ];
        _tableMode = true;
      } else {
        if (_batch.isNotEmpty) {
          _studentUsn.text = _batch.first.usn.text;
          _studentName.text = _batch.first.name.text;
          _marks.text = _batch.first.marks.text;
        }
        for (final student in _batch) {
          student.dispose();
        }
        _batch = [];
        _tableMode = false;
      }
    });
  }

  bool _validateData() {
    if (!_formKey.currentState!.validate()) return false;
    final maximum = _wholeNumber(_maxMarks.text);
    final present = _wholeNumber(_attended.text);
    final total = _wholeNumber(_conducted.text);
    final code = _subjectCode.text.trim().toUpperCase();
    if (!_validUsn(_studentUsn.text) && !_tableMode) {
      _message('Enter a valid student USN.');
      return false;
    }
    if (!_tableMode && _studentName.text.trim().isEmpty) {
      _message('Enter the student name.');
      return false;
    }
    if (!_tableMode && _studentName.text.trim().length > 100) {
      _message('Student names can be up to 100 characters.');
      return false;
    }
    if (_course.text.trim().isEmpty ||
        _course.text.trim().length > 60 ||
        _section.text.trim().isEmpty ||
        _section.text.trim().length > 20 ||
        !RegExp(r'^[A-Z0-9_-]{1,30}$').hasMatch(code) ||
        _subjectName.text.trim().isEmpty ||
        _subjectName.text.trim().length > 100 ||
        maximum == null ||
        maximum < 1 ||
        maximum > 1000 ||
        present == null ||
        total == null ||
        present < 0 ||
        total < 0 ||
        present > total ||
        total > 1000) {
      _message('Check the course, subject, marks maximum and attendance.');
      return false;
    }

    final ids = <String>{};
    if (_tableMode) {
      if (_batch.isEmpty || _batch.length > 100) {
        _message('The scanned table must contain 1 to 100 students.');
        return false;
      }
      for (final student in _batch) {
        final usn = student.usn.text.trim().toUpperCase();
        final marks = _wholeNumber(student.marks.text);
        if (!_validUsn(usn) ||
            student.name.text.trim().isEmpty ||
            student.name.text.trim().length > 100 ||
            !ids.add(usn) ||
            marks == null ||
            marks < 0 ||
            marks > maximum) {
          _message('Check the USN, name and marks in each table row.');
          return false;
        }
      }
    } else {
      final obtained = _wholeNumber(_marks.text);
      if (obtained == null || obtained < 0 || obtained > maximum) {
        _message('Marks must be between 0 and the maximum marks.');
        return false;
      }
    }
    return true;
  }

  Future<void> _save() async {
    if (_saving || !_validateData()) return;

    final count = _tableMode ? _batch.length : 1;
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save scanned marks?'),
        content: Text(
          _tableMode
              ? 'Save marks for $count students? Existing records for this subject will be updated.'
              : 'Save this student and subject record? Existing records for this subject will be updated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Review'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (shouldSave != true || !mounted) return;

    setState(() => _saving = true);
    _BatchStudent? singleStudent;
    try {
      final firestore = FirebaseFirestore.instance;
      final batch = firestore.batch();
      final maximum = _wholeNumber(_maxMarks.text)!;
      final present = _wholeNumber(_attended.text)!;
      final total = _wholeNumber(_conducted.text)!;
      final subjectCode = _subjectCode.text.trim().toUpperCase();
      if (!_tableMode) {
        singleStudent = _BatchStudent(
          usn: TextEditingController(text: _studentUsn.text),
          name: TextEditingController(text: _studentName.text),
          marks: TextEditingController(text: _marks.text),
        );
      }
      final students = _tableMode ? _batch : [singleStudent!];

      for (final student in students) {
        final usn = student.usn.text.trim().toUpperCase();
        final studentRef = firestore.collection('students').doc(usn);
        final academicRef = studentRef.collection('academics').doc(subjectCode);
        batch.set(studentRef, {
          'usn': usn,
          'name': student.name.text.trim(),
          'course': _course.text.trim(),
          'semester': _semester,
          'section': _section.text.trim().toUpperCase(),
        }, SetOptions(merge: true));
        batch.set(academicRef, {
          'subjectCode': subjectCode,
          'subjectName': _subjectName.text.trim(),
          'marks': _wholeNumber(student.marks.text)!,
          'maxMarks': maximum,
          'attended': present,
          'conducted': total,
        });
      }

      await batch.commit();
      if (mounted) Navigator.pop(context, count);
    } catch (error) {
      if (mounted) _message('Unable to save the scanned records: $error');
    } finally {
      singleStudent?.dispose();
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool numeric = false,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator:
            validator ??
            (value) => value == null || value.trim().isEmpty
                ? '$label is required'
                : null,
      ),
    );
  }

  Widget _commonFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Class and subject details',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 12),
      _field('Course', _course),
      DropdownButtonFormField<int>(
        initialValue: _semester,
        decoration: const InputDecoration(
          labelText: 'Semester',
          border: OutlineInputBorder(),
        ),
        items: List.generate(
          8,
          (index) => DropdownMenuItem(
            value: index + 1,
            child: Text('Semester ${index + 1}'),
          ),
        ),
        onChanged: _saving
            ? null
            : (value) {
                if (value != null) setState(() => _semester = value);
              },
      ),
      const SizedBox(height: 12),
      _field('Section', _section),
      _field('Subject Code', _subjectCode),
      _field('Subject Name', _subjectName),
      Row(
        children: [
          Expanded(child: _field('Maximum Marks', _maxMarks, numeric: true)),
          const SizedBox(width: 12),
          Expanded(
            child: _field('Classes Conducted', _conducted, numeric: true),
          ),
        ],
      ),
      _field('Classes Attended', _attended, numeric: true),
    ],
  );

  Widget _tableRows() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Students (${_batch.length})',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      for (var i = 0; i < _batch.length; i++)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(
                  'Student ${i + 1}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                _field('USN', _batch[i].usn),
                _field('Student Name', _batch[i].name),
                _field('Marks Obtained', _batch[i].marks, numeric: true),
              ],
            ),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _saving
              ? null
              : () => setState(() => _batch.add(_BatchStudent.empty())),
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('Add a row'),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Marks Paper')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Scan a student marks sheet or a table of student marks. The scan runs on the device. Review every value before saving.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _scanning || _saving ? null : _scan,
                      icon: _scanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        _scanning
                            ? 'Reading paper...'
                            : 'Scan or choose a photo',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _scanning || _saving ? null : _toggleEntryMode,
                      icon: Icon(
                        _tableMode ? Icons.person_outline : Icons.table_rows,
                      ),
                      label: Text(
                        _tableMode
                            ? 'Enter one student instead'
                            : 'Enter marks for several students',
                      ),
                    ),
                    if (!_canScan) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Scanning is supported in the Android app. CSV and Excel imports are also supported.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_rawText != null)
              Card(
                child: ExpansionTile(
                  title: const Text('Text read from paper'),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(
                        _rawText!.isEmpty ? 'No text found.' : _rawText!,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (_tableMode)
              _tableRows()
            else ...[
              const Text(
                'Student details',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _field('Student USN', _studentUsn),
              _field('Student Name', _studentName),
              _commonFields(),
              _field('Marks Obtained', _marks, numeric: true),
            ],
            if (_tableMode) ...[const SizedBox(height: 12), _commonFields()],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving || _scanning ? null : _save,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(
                _saving ? 'Saving...' : 'Review and Save to Database',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BatchStudent {
  _BatchStudent({required this.usn, required this.name, required this.marks});

  factory _BatchStudent.fromScanned(ScannedMarkRow row) => _BatchStudent(
    usn: TextEditingController(text: row.usn),
    name: TextEditingController(text: row.name),
    marks: TextEditingController(text: row.marks.toString()),
  );

  factory _BatchStudent.empty() => _BatchStudent(
    usn: TextEditingController(),
    name: TextEditingController(),
    marks: TextEditingController(),
  );

  final TextEditingController usn;
  final TextEditingController name;
  final TextEditingController marks;

  void dispose() {
    usn.dispose();
    name.dispose();
    marks.dispose();
  }
}
