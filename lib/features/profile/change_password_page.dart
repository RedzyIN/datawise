// Halaman Ganti Password.
//
// Firebase tidak menyimpan password lama dan aplikasi juga tidak. Bila Firebase
// meminta `requires-recent-login`, pengguna diminta mengetik password saat ini
// sekali saja untuk autentikasi ulang; nilainya hanya ada di memori.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_validators.dart';
import '../auth/auth_widgets.dart';
import '../auth/reauth_password_dialog.dart';
import 'profile_scaffold.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _saving = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthProvider>()..clearError();

    setState(() => _saving = true);
    try {
      final ok = await auth.changePassword(_passwordController.text);
      if (!mounted) return;

      if (ok) {
        _showMessage('Password berhasil diperbarui.');
        Navigator.pop(context);
        return;
      }

      if (auth.requiresRecentLogin) {
        final currentPassword = await askCurrentPassword(context);
        if (!mounted || currentPassword == null || currentPassword.isEmpty) {
          return;
        }

        final retried = await auth.changePassword(
          _passwordController.text,
          currentPassword: currentPassword,
        );
        if (!mounted) return;

        if (retried) {
          _showMessage('Password berhasil diperbarui.');
          Navigator.pop(context);
          return;
        }
      }

      _showMessage(auth.errorMessage ?? 'Password gagal diperbarui.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final auth = context.watch<AuthProvider>();
    final busy = _saving || auth.isLoading;

    return ProfileScaffold(
      title: 'Ganti Password',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: profileCardDecoration(pal),
              child: Column(
                children: [
                  AuthTextField(
                    themeAware: true,
                    label: 'Password Baru',
                    hint: 'Minimal 6 karakter (huruf & angka)',
                    icon: Icons.lock_outline,
                    controller: _passwordController,
                    validator: validatePassword,
                    isPassword: true,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => auth.clearError(),
                  ),
                  const SizedBox(height: 16),
                  AuthTextField(
                    themeAware: true,
                    label: 'Konfirmasi Password Baru',
                    hint: 'Ulangi password baru',
                    icon: Icons.verified_user_outlined,
                    controller: _confirmController,
                    validator: (value) => validateConfirmPassword(
                      _passwordController.text,
                      value,
                    ),
                    isPassword: true,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => auth.clearError(),
                    onSubmitted: (_) => _submit(),
                  ),
                ],
              ),
            ),
            if (auth.errorMessage != null) ...[
              const SizedBox(height: 12),
              AuthErrorText(auth.errorMessage!),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: busy ? null : _submit,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.lock_reset_outlined),
                label: Text(busy ? 'Menyimpan...' : 'Simpan Password'),
                style: FilledButton.styleFrom(
                  backgroundColor: pal.primary,
                  foregroundColor: pal.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
