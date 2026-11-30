import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'app_settings_screen.dart';

class FacultyProfileScreen extends StatefulWidget {
  const FacultyProfileScreen({super.key, required this.user});

  final User user;

  @override
  State<FacultyProfileScreen> createState() => _FacultyProfileScreenState();
}

class _FacultyProfileScreenState extends State<FacultyProfileScreen> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _address = TextEditingController();
  final _picker = ImagePicker();

  bool _loading = true;
  bool _saving = false;
  bool _busy = false;
  String? _photoBase64;

  DocumentReference<Map<String, dynamic>> get _profileRef => FirebaseFirestore
      .instance
      .collection('faculty')
      .doc(widget.user.uid)
      .collection('profile')
      .doc('details');

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);
    try {
      final snapshot = await _profileRef.get();
      final data = snapshot.data() ?? const <String, dynamic>{};
      _name.text = (data['name'] as String?) ?? widget.user.displayName ?? '';
      _mobile.text = (data['mobileNumber'] as String?) ?? '';
      _address.text = (data['address'] as String?) ?? '';
      _photoBase64 = data['photoBase64'] as String?;
    } catch (error) {
      if (mounted) _showMessage(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 65,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      final encoded = base64Encode(bytes);
      if (encoded.length > 420000) {
        _showMessage('That photo is too large. Please choose a smaller image.');
        return;
      }
      setState(() => _photoBase64 = encoded);
    } catch (error) {
      _showMessage('Could not open that photo: ${_friendlyError(error)}');
    }
  }

  Future<void> _saveProfile() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _showMessage('Please enter your name.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _profileRef.set({
        'name': name,
        'mobileNumber': _mobile.text.trim(),
        'address': _address.text.trim(),
        'photoBase64': _photoBase64 ?? '',
      });
      try {
        await widget.user.updateDisplayName(name);
      } on FirebaseAuthException {
        // The saved profile remains authoritative if Auth display name fails.
      }
      if (mounted) _showMessage('Profile saved.');
    } catch (error) {
      if (mounted) _showMessage(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = widget.user.email;
    if (email == null || email.isEmpty) {
      _showMessage('This account does not have an email address for reset.');
      return;
    }
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) _showMessage('Password reset link sent to $email.');
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete faculty account?'),
        content: const Text(
          'This removes your sign-in and saved profile details. Student and '
          'marks records will not be deleted. You will need an administrator '
          'to create a new faculty account later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final email = widget.user.email;
    if (email == null || email.isEmpty) {
      _showMessage(
        'This account cannot be re-verified with an email password.',
      );
      return;
    }

    final passwordController = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm your password'),
        content: TextField(
          controller: passwordController,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Current password'),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, passwordController.text),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    passwordController.dispose();
    if (password == null || password.isEmpty || !mounted) return;

    setState(() => _busy = true);
    Map<String, dynamic>? previousProfile;
    try {
      await widget.user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
      final snapshot = await _profileRef.get();
      previousProfile = snapshot.data();
      if (snapshot.exists) await _profileRef.delete();
      try {
        await widget.user.delete();
      } catch (_) {
        if (previousProfile != null) await _profileRef.set(previousProfile);
        rethrow;
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(_friendlyError(error));
    } catch (error) {
      if (mounted) _showMessage(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  String _friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'wrong-password' || 'invalid-credential' =>
          'The password was not accepted. Please try again.',
        'requires-recent-login' =>
          'Please sign in again, then retry this action.',
        'network-request-failed' => 'No internet connection. Please try again.',
        _ => error.message ?? 'Something went wrong. Please try again.',
      };
    }
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return 'Profile access is not enabled yet. Ask the app administrator '
            'to publish the updated Firestore rules.';
      }
      if (error.code == 'unavailable') {
        return 'Could not reach the server. Check your internet connection.';
      }
      return error.message ?? 'Something went wrong. Please try again.';
    }
    return 'Something went wrong. Please try again.';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _profileAvatar() {
    ImageProvider? image;
    if (_photoBase64 != null && _photoBase64!.isNotEmpty) {
      try {
        image = MemoryImage(base64Decode(_photoBase64!));
      } on FormatException {
        image = null;
      }
    }
    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        CircleAvatar(
          radius: 48,
          backgroundImage: image,
          child: image == null ? const Icon(Icons.person, size: 48) : null,
        ),
        IconButton.filled(
          tooltip: 'Change photo',
          onPressed: _busy || _saving ? null : _choosePhoto,
          icon: const Icon(Icons.camera_alt_outlined, size: 18),
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Faculty profile')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : AbsorbPointer(
              absorbing: _busy,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          _profileAvatar(),
                          const SizedBox(height: 12),
                          Text(
                            widget.user.email ?? 'Faculty account',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Name',
                              prefixIcon: Icon(Icons.person_outline),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _mobile,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Mobile number',
                              prefixIcon: Icon(Icons.phone_outlined),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _address,
                            minLines: 2,
                            maxLines: 4,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'Address',
                              alignLabelWithHint: true,
                              prefixIcon: Icon(Icons.location_on_outlined),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _saving ? null : _saveProfile,
                              icon: _saving
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: Text(_saving ? 'Saving…' : 'Save profile'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.settings_outlined),
                      title: const Text('Settings'),
                      subtitle: const Text(
                        'Theme, text size and performance warnings',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AppSettingsScreen(),
                        ),
                      ),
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
                            'About',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const ListTile(
                          leading: Icon(Icons.school_outlined),
                          title: Text('Student Performance'),
                          subtitle: Text(
                            'Manage student records, marks, attendance, and '
                            'performance from one place.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.lock_reset_outlined),
                          title: const Text('Reset password'),
                          subtitle: const Text(
                            'Email a secure password reset link',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _busy ? null : _sendPasswordReset,
                        ),
                        const Divider(height: 1, indent: 16, endIndent: 16),
                        ListTile(
                          leading: Icon(
                            Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          title: Text(
                            'Delete account',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _busy ? null : _deleteAccount,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Log out'),
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 14),
                    const Center(child: CircularProgressIndicator()),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}
