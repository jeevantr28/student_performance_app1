import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class PredictionScreen extends StatefulWidget {
  const PredictionScreen({super.key});

  @override
  State<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends State<PredictionScreen> {
  final _formKey = GlobalKey<FormState>();

  final _g1Controller = TextEditingController();
  final _g2Controller = TextEditingController();

  int _studytime = 2;
  int _failures = 0;

  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _result;

  // Android USB debugging via adb reverse.
  static const String _apiUrl = String.fromEnvironment(
    'PREDICTION_URL',
    defaultValue: 'http://127.0.0.1:8000/predict',
  );

  @override
  void dispose() {
    _g1Controller.dispose();
    _g2Controller.dispose();
    super.dispose();
  }

  String? _validateGrade(String? value) {
    final grade = int.tryParse(value?.trim() ?? '');

    if (grade == null || grade < 0 || grade > 20) {
      return 'Enter a whole number from 0 to 20';
    }

    return null;
  }

  Future<void> _predict() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_loading) return;

    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });

    try {
      final uri = Uri.parse(_apiUrl);
      if (uri.scheme != 'https' &&
          !(uri.scheme == 'http' && uri.host == '127.0.0.1')) {
        throw const FormatException(
          'Use an HTTPS prediction server or USB loopback.',
        );
      }
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('Please log in with your faculty account.');
      }

      final token = await user.getIdToken();

      if (token == null || token.isEmpty) {
        throw Exception('Unable to obtain Firebase login token.');
      }

      final requestData = {
        'G1': int.parse(_g1Controller.text.trim()),
        'G2': int.parse(_g2Controller.text.trim()),
        'studytime': _studytime,
        'failures': _failures,
      };

      final response = await http
          .post(
            Uri.parse(_apiUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(requestData),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 401) {
        throw Exception(
          'Your login session is not authorized. '
          'Please sign in again.',
        );
      }

      if (response.statusCode == 403) {
        throw Exception('This account is not approved for faculty access.');
      }

      if (response.statusCode != 200) {
        throw Exception(
          'Prediction server error '
          '(${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Unexpected prediction response.');
      }

      if (decoded['category'] is! String ||
          decoded['prediction'] is! num ||
          decoded['support_probability'] is! num) {
        throw const FormatException('Required prediction fields are missing.');
      }

      if (!mounted) return;

      setState(() {
        _result = decoded;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _error =
            'Connection timed out. '
            'Check the FastAPI server and USB connection.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Academic Performance Prediction',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter earlier academic indicators '
              'to estimate the final performance category.',
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _g1Controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'First Period Grade (G1)',
                hintText: '0 to 20',
                border: OutlineInputBorder(),
              ),
              validator: _validateGrade,
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _g2Controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Second Period Grade (G2)',
                hintText: '0 to 20',
                border: OutlineInputBorder(),
              ),
              validator: _validateGrade,
            ),

            const SizedBox(height: 16),

            DropdownButtonFormField<int>(
              initialValue: _studytime,
              decoration: const InputDecoration(
                labelText: 'Weekly Study Time',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 1, child: Text('Less than 2 hours')),
                DropdownMenuItem(value: 2, child: Text('2 to 5 hours')),
                DropdownMenuItem(value: 3, child: Text('5 to 10 hours')),
                DropdownMenuItem(value: 4, child: Text('More than 10 hours')),
              ],
              onChanged: _loading
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _studytime = value);
                      }
                    },
            ),

            const SizedBox(height: 16),

            DropdownButtonFormField<int>(
              initialValue: _failures,
              decoration: const InputDecoration(
                labelText: 'Previous Class Failures',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 0, child: Text('0')),
                DropdownMenuItem(value: 1, child: Text('1')),
                DropdownMenuItem(value: 2, child: Text('2')),
                DropdownMenuItem(value: 3, child: Text('3 or more')),
              ],
              onChanged: _loading
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _failures = value);
                      }
                    },
            ),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _loading ? null : _predict,
                icon: const Icon(Icons.auto_graph),
                label: Text(_loading ? 'Predicting...' : 'Predict Performance'),
              ),
            ),

            if (_loading) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],

            if (_error != null) ...[
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            ],

            if (_result != null) ...[
              const SizedBox(height: 24),
              _buildResult(context),
            ],

            const SizedBox(height: 20),

            const Text(
              'Research prototype: model trained on '
              'Portuguese secondary-school data. '
              'Not validated for engineering students. '
              'Results must not be used as the sole basis '
              'for academic decisions.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(BuildContext context) {
    final category = _result!['category'] as String;
    final probability = (_result!['support_probability'] as num).toDouble();

    final percentage = (probability * 100).toStringAsFixed(1);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prediction Result',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),

            Text(category, style: Theme.of(context).textTheme.titleMedium),

            const SizedBox(height: 12),

            Text(
              'Model estimate for support category: '
              '$percentage%',
            ),

            const SizedBox(height: 8),

            LinearProgressIndicator(value: probability.clamp(0.0, 1.0)),

            const SizedBox(height: 12),

            Text('Model: ${_result!['model_version']}'),

            const SizedBox(height: 12),

            const Text(
              'This is an ML model estimate, '
              'not a verified probability of '
              'an individual student failing.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
