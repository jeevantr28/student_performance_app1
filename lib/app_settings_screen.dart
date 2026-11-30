import 'package:flutter/material.dart';

import 'app_settings.dart';

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  String _themeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'System default',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  Future<void> _editWarningThresholds(
    BuildContext context,
    AppSettingsController settings,
  ) async {
    var marks = settings.marksThreshold;
    var attendance = settings.attendanceThreshold;
    final result = await showDialog<({int marks, int attendance})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Performance warning limits'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Warn when marks are below $marks%'),
              Slider(
                semanticFormatterCallback: (value) => '${value.round()}%',
                value: marks.toDouble(),
                max: 100,
                divisions: 100,
                onChanged: (value) =>
                    setDialogState(() => marks = value.round()),
              ),
              const SizedBox(height: 8),
              Text('Warn when attendance is below $attendance%'),
              Slider(
                semanticFormatterCallback: (value) => '${value.round()}%',
                value: attendance.toDouble(),
                max: 100,
                divisions: 100,
                onChanged: (value) =>
                    setDialogState(() => attendance = value.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, (
                marks: marks,
                attendance: attendance,
              )),
              child: const Text('Save limits'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !context.mounted) return;

    settings.setWarningThresholds(
      marks: result.marks,
      attendance: result.attendance,
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Warning limits saved on this phone.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsScope.of(context);
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ThemeMode>(
                      key: ValueKey(settings.themeMode),
                      initialValue: settings.themeMode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Theme',
                        border: OutlineInputBorder(),
                      ),
                      items: ThemeMode.values
                          .map(
                            (mode) => DropdownMenuItem(
                              value: mode,
                              child: Text(_themeLabel(mode)),
                            ),
                          )
                          .toList(),
                      onChanged: (mode) {
                        if (mode != null) settings.setThemeMode(mode);
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Larger text'),
                      subtitle: const Text(
                        'Use larger text throughout the app',
                      ),
                      value: settings.largeText,
                      onChanged: settings.setLargeText,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.warning_amber_outlined),
                    title: Text('Performance warnings'),
                    subtitle: Text('Saved on this phone'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.bar_chart_outlined),
                    title: const Text('Low marks warning'),
                    subtitle: Text('Warn below ${settings.marksThreshold}%'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _editWarningThresholds(context, settings),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.event_available_outlined),
                    title: const Text('Low attendance warning'),
                    subtitle: Text(
                      'Warn below ${settings.attendanceThreshold}%',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _editWarningThresholds(context, settings),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      'App information',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Student Performance'),
                    subtitle: Text('Version 1.0.0'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
