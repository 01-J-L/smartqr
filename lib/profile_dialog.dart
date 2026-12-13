import 'package:flutter/material.dart';

import 'database.dart';

/// Profile dialog shared by the student dashboard and the My Queue screen.
/// Shows the signed-in account and lets the student fix their name, email and
/// contact number; the Student ID itself is the identity and never changes.
Future<void> showProfileDialog(BuildContext context) {
  return showDialog(
    context: context,
    builder: (_) => const _ProfileDialog(),
  );
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog();

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  // Color Palette
  static const Color primaryNavy = Color(0xFF0F1E5C);
  static const Color labelGrey = Color(0xFF64748B);
  static const Color fieldBorder = Color(0xFFE2E8F0);

  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _contact;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: Session.fullName);
    _email =
        TextEditingController(text: (Session.user?['email'] as String?) ?? '');
    _contact = TextEditingController(
        text: (Session.user?['contact'] as String?) ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);

    final error = await DatabaseHelper.instance.updateMyProfile(
      fullName: _name.text,
      email: _email.text,
      contact: _contact.text,
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    // Keep the in-memory session in step so every screen shows the new values.
    Session.user = {
      ...?Session.user,
      'full_name': _name.text.trim(),
      'email': _email.text.trim(),
      'contact': _contact.text.trim(),
    };

    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(content: Text('Profile updated.')));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'My Profile',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildField(
              label: 'Student ID',
              child: Text(
                Session.studentId,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildField(
              label: 'FULL NAME',
              child: TextField(
                controller: _name,
                style: const TextStyle(fontSize: 14),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Enter your full name',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildField(
              label: 'EMAIL',
              child: TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(fontSize: 14),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Enter your email',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildField(
              label: 'CONTACT',
              child: TextField(
                controller: _contact,
                keyboardType: TextInputType.phone,
                style: const TextStyle(fontSize: 14),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Enter your contact number',
                ),
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () {
            Session.clear();
            Navigator.pop(context);
            Navigator.pushNamedAndRemoveUntil(context, '/', (r) => false);
          },
          child: const Text('Logout', style: TextStyle(color: Colors.red)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryNavy,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save'),
        ),
      ],
    );
  }

  Widget _buildField({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: labelGrey,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: fieldBorder),
          ),
          child: child,
        ),
      ],
    );
  }
}
