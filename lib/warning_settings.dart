import 'package:flutter/material.dart';

typedef WarningLimits = ({int marks, int attendance});

class WarningSettings extends InheritedWidget {
  const WarningSettings({
    super.key,
    required this.limits,
    required this.update,
    required super.child,
  });
  final WarningLimits limits;
  final ValueChanged<WarningLimits> update;
  static WarningSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WarningSettings>()!;
  @override
  bool updateShouldNotify(WarningSettings oldWidget) =>
      limits != oldWidget.limits;
}

Future<void> editWarningLimits(BuildContext context) async {
  final settings = WarningSettings.of(context);
  var marks = settings.limits.marks;
  var attendance = settings.limits.attendance;
  final result = await showDialog<WarningLimits>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Warning thresholds'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Marks below $marks%'),
            Slider(
              semanticFormatterCallback: (v) => '${v.round()}%',
              value: marks.toDouble(),
              max: 100,
              divisions: 100,
              onChanged: (v) => setLocal(() => marks = v.round()),
            ),
            Text('Attendance below $attendance%'),
            Slider(
              semanticFormatterCallback: (v) => '${v.round()}%',
              value: attendance.toDouble(),
              max: 100,
              divisions: 100,
              onChanged: (v) => setLocal(() => attendance = v.round()),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, (marks: marks, attendance: attendance)),
            child: const Text('Apply for this session'),
          ),
        ],
      ),
    ),
  );
  if (result != null && context.mounted) settings.update(result);
}
