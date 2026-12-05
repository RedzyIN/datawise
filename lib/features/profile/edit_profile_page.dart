// Halaman Edit Akun: nama, email, dan nomor telepon.
//
// Nama disimpan lewat Firebase Authentication. Email baru berlaku setelah
// tautan verifikasi dikonfirmasi. Nomor telepon hanya tersimpan setelah kode
// OTP Firebase Phone Authentication berhasil diverifikasi.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_validators.dart';
import '../auth/auth_widgets.dart';
import '../auth/reauth_password_dialog.dart';
import 'profile_scaffold.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();

  bool _initialized = false;
  bool _saving = false;
  String? _verificationId;
  String? _sentToPhone;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_initialized) return;
    _initialized = true;

    final user = context.read<AuthProvider>().currentUser;
    _nameController.text = user?.displayName ?? '';
    _emailController.text = user?.email ?? '';
    _phoneController.text = user?.phoneNumber ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthProvider>()..clearError();
    final user = auth.currentUser;
    if (user == null) return;

    final name = normalizeName(_nameController.text);
    final email = normalizeEmail(_emailController.text);

    setState(() => _saving = true);
    try {
      var changed = false;

      if (name != (user.displayName ?? '')) {
        final ok = await auth.updateDisplayName(name);
        if (!mounted) return;
        if (!ok) {
          _showMessage(auth.errorMessage ?? 'Nama gagal diperbarui.');
          return;
        }
        changed = true;
      }

      if (email != (user.email ?? '')) {
        var ok = await auth.requestEmailChange(email);

        // Firebase dapat meminta autentikasi ulang sebelum email diubah.
        if (!ok && mounted && auth.requiresRecentLogin) {
          final password = await askCurrentPassword(
            context,
            reason:
                'Firebase meminta konfirmasi sebelum email diubah. '
                'Masukkan password akun saat ini.',
          );
          if (!mounted || password == null || password.isEmpty) return;

          final reauthenticated = await auth.reauthenticate(password);
          if (!mounted) return;
          if (!reauthenticated) {
            _showMessage(auth.errorMessage ?? 'Autentikasi ulang gagal.');
            return;
          }

          ok = await auth.requestEmailChange(email);
        }

        if (!mounted) return;
        if (!ok) {
          _showMessage(auth.errorMessage ?? 'Email gagal diperbarui.');
          return;
        }
        changed = true;
        _showMessage(
          'Tautan verifikasi dikirim ke $email. Email baru aktif setelah '
          'kamu menekan tautan tersebut.',
        );
      }

      if (changed && mounted) {
        if (email == (user.email ?? '')) {
          _showMessage('Perubahan profil disimpan.');
        }
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sendCode() async {
    final auth = context.read<AuthProvider>()..clearError();
    final phone = _phoneController.text.trim();

    if (phone.isEmpty) {
      _showMessage('Isi nomor telepon lebih dulu.');
      return;
    }

    setState(() => _saving = true);
    try {
      final verificationId = await auth.sendPhoneVerificationCode(phone);
      if (!mounted) return;

      if (verificationId == null) {
        _showMessage(
          auth.errorMessage ??
              'Verifikasi nomor belum tersedia. Pastikan Phone Authentication '
                  'aktif di Firebase Console.',
        );
        return;
      }

      setState(() {
        _verificationId = verificationId;
        _sentToPhone = phone;
      });
      _showMessage('Kode verifikasi dikirim ke $phone.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _verifyCode() async {
    final auth = context.read<AuthProvider>()..clearError();
    final verificationId = _verificationId;

    if (verificationId == null) return;

    setState(() => _saving = true);
    try {
      final ok = await auth.confirmPhoneVerificationCode(
        verificationId,
        _codeController.text,
      );
      if (!mounted) return;

      if (!ok) {
        _showMessage(auth.errorMessage ?? 'Kode verifikasi tidak valid.');
        return;
      }

      setState(() {
        _verificationId = null;
        _sentToPhone = null;
        _codeController.clear();
        _phoneController.text = auth.currentUser?.phoneNumber ?? '';
      });
      _showMessage('Nomor telepon berhasil diverifikasi.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final auth = context.watch<AuthProvider>();
    final busy = _saving || auth.isLoading;
    final error = auth.errorMessage;

    return ProfileScaffold(
      title: 'Edit Akun',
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
                    label: 'Nama Akun',
                    hint: 'Nama lengkap',
                    icon: Icons.person_outline,
                    controller: _nameController,
                    validator: validateName,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => auth.clearError(),
                  ),
                  const SizedBox(height: 16),
                  AuthTextField(
                    themeAware: true,
                    label: 'Email',
                    hint: 'user@email.com',
                    icon: Icons.email_outlined,
                    controller: _emailController,
                    validator: validateEmail,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => auth.clearError(),
                  ),
                  const SizedBox(height: 16),
                  AuthTextField(
                    themeAware: true,
                    label: 'Nomor Telepon',
                    hint: '+628123456789',
                    helper:
                        'Nomor baru aktif setelah kode verifikasi berhasil.',
                    icon: Icons.phone_outlined,
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => auth.clearError(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: profileCardDecoration(pal),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Verifikasi Nomor Telepon',
                    style: TextStyle(
                      color: pal.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Kode OTP dikirim oleh Firebase Phone Authentication.',
                    style: TextStyle(color: pal.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: busy || _verificationId != null
                        ? null
                        : _sendCode,
                    icon: const Icon(Icons.sms_outlined),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: pal.primary,
                      side: BorderSide(color: pal.primary),
                    ),
                    label: Text(
                      _verificationId == null
                          ? 'Kirim Kode Verifikasi'
                          : 'Kode sudah dikirim',
                    ),
                  ),
                  if (_verificationId != null) ...[
                    const SizedBox(height: 12),
                    AuthTextField(
                      themeAware: true,
                      label: 'Kode Verifikasi',
                      hint: '6 digit dari SMS',
                      icon: Icons.password_outlined,
                      controller: _codeController,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: busy ? null : _verifyCode,
                      icon: const Icon(Icons.verified_outlined),
                      label: Text(
                        _sentToPhone == null
                            ? 'Verifikasi Nomor'
                            : 'Verifikasi $_sentToPhone',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: pal.primary,
                        foregroundColor: pal.onPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              AuthErrorText(error),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: busy ? null : _save,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(busy ? 'Menyimpan...' : 'Simpan Perubahan'),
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
