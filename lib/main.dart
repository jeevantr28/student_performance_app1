import 'warning_settings.dart';

import 'app_settings.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'class_performance_dashboard_screen.dart';
import 'faculty_profile_screen.dart';
import 'firebase_options.dart';
import 'login_screen.dart';
import 'password_setup_screen.dart';
import 'prediction_screen.dart';
import 'student_management_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const StudentPerformanceApp());
}

class StudentPerformanceApp extends StatefulWidget {
  const StudentPerformanceApp({super.key});

  @override
  State<StudentPerformanceApp> createState() => _StudentPerformanceAppState();
}

class _StudentPerformanceAppState extends State<StudentPerformanceApp> {
  late final AppSettingsController _settings;

  @override
  void initState() {
    super.initState();
    _settings = AppSettingsController();
    _settings.load();
  }

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSettingsScope(
      controller: _settings,
      child: AnimatedBuilder(
        animation: _settings,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Student Performance',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1565C0),
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1565C0),
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          themeMode: _settings.themeMode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(_settings.textScale)),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const AuthGate(),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _titles = [
    'Class Performance',
    'Student Management',
    'Prediction',
  ];

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsScope.of(context);
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => WarningSettings(
        limits: (
          marks: settings.marksThreshold,
          attendance: settings.attendanceThreshold,
        ),
        update: (limits) => settings.setWarningThresholds(
          marks: limits.marks,
          attendance: limits.attendance,
        ),
        child: Scaffold(
          appBar: AppBar(
            title: Text(_titles[_selectedIndex]),
            actions: [
              IconButton(
                tooltip: 'Faculty profile',
                icon: const Icon(Icons.account_circle_outlined),
                onPressed: () {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user == null) return;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FacultyProfileScreen(user: user),
                    ),
                  );
                },
              ),
            ],
          ),
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              const ClassPerformanceDashboardScreen(),
              StudentManagementScreen(
                limits: (
                  marks: settings.marksThreshold,
                  attendance: settings.attendanceThreshold,
                ),
              ),
              const PredictionScreen(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: 'Students',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_graph_outlined),
                selectedIcon: Icon(Icons.auto_graph),
                label: 'Predict',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _setupUid;
  Future<bool>? _setupFuture;

  Future<bool> _isPasswordSetupComplete(String uid) async {
    final complete = await SharedPreferencesAsync().getBool(
      'password_setup_complete_$uid',
    );
    return complete ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('Unable to check login status.')),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.data == null) {
          _setupUid = null;
          _setupFuture = null;
          return const LoginScreen();
        }

        final user = snapshot.data!;
        if (_setupUid != user.uid) {
          _setupUid = user.uid;
          _setupFuture = _isPasswordSetupComplete(user.uid);
        }

        return FutureBuilder<bool>(
          future: _setupFuture,
          builder: (context, setup) {
            if (setup.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (setup.hasError) {
              return const Scaffold(
                body: Center(child: Text('Unable to check account setup.')),
              );
            }
            if (setup.data != true) {
              return PasswordSetupScreen(
                user: user,
                onCompleted: () {
                  setState(() => _setupFuture = Future.value(true));
                },
              );
            }
            return const HomeShell();
          },
        );
      },
    );
  }
}
