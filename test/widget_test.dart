import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_performance_app/prediction_screen.dart';
import 'package:student_performance_app/student_csv.dart';

void main() {
  test('CSV normalizes ids and handles quoted names and reordered headers', () {
    final result = studentCsv(
      'name,semester,usn,section,course\r\n"Lee, A.",2,s1,b,CSE\r\n',
    );
    expect(result.single, {
      'usn': 'S1',
      'name': 'Lee, A.',
      'course': 'CSE',
      'semester': 2,
      'section': 'B',
    });
  });
  test('CSV rejects duplicate USNs and invalid semesters', () {
    const header = 'usn,name,course,semester,section\n';
    for (final rows in [
      's1,A,C,1,B\nS1,B,C,1,B',
      's1,A,C,0,B',
      's1,"unfinished,C,1,B',
    ]) {
      expect(() => studentCsv(header + rows), throwsFormatException);
    }
  });
  testWidgets(
    'prediction form validates missing grades before contacting API',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: PredictionScreen())),
      );
      final predict = find.text('Predict Performance');
      await tester.ensureVisible(predict);
      await tester.tap(predict);
      await tester.pump();
      expect(find.text('Enter a whole number from 0 to 20'), findsNWidgets(2));
    },
  );
}
