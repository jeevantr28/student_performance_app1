import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const documents = MethodChannel('student_performance/documents');

Future<void> printReport(
  BuildContext context,
  String title,
  List<String> headers,
  List<List<String>> rows,
) async {
  const escape = HtmlEscape();
  String cells(String tag, List<String> values) =>
      values.map((v) => '<$tag>${escape.convert(v)}</$tag>').join();
  final html =
      '''<!doctype html><meta charset="utf-8"><style>
    body{font:12pt sans-serif;color:#162332}h1{font-size:19pt}
    table{width:100%;border-collapse:collapse}th,td{padding:7pt;border:1px solid #bbb;text-align:left}
    th{background:#e9eff7}tr{break-inside:avoid}</style>
    <h1>${escape.convert(title)}</h1><table><thead><tr>${cells('th', headers)}</tr></thead>
    <tbody>${rows.map((r) => '<tr>${cells('td', r)}</tr>').join()}</tbody></table>''';
  try {
    await documents.invokeMethod<void>('print', {'title': title, 'html': html});
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Open the Android app to print or save a PDF.'),
        ),
      );
    }
  }
}
