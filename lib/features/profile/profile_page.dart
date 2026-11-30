// Halaman Profil Pengguna: identitas akun dari Firebase Authentication.
//
// Password hanya ditampilkan tersensor. Firebase tidak menyediakan password
// asli dan aplikasi tidak menyimpannya dalam bentuk apa pun.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../auth/auth_provider.dart';
import 'change_password_page.dart';
import 'edit_profile_page.dart';
import 'profile_scaffold.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);
    final user = context.watch<AuthProvider>().currentUser;

    return ProfileScaffold(
      title: 'Profil Pengguna',
      child: user == null
          ? _EmptyProfile(pal: pal)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: profileCardDecoration(pal),
                  child: Column(
                    children: [
                      _ProfileRow(
                        label: 'Nama Akun',
                        value: user.effectiveDisplayName,
                      ),
                      _divider(pal),
                      _ProfileRow(
                        label: 'Email Akun',
                        value: user.email ?? 'Belum ditambahkan',
                      ),
                      _divider(pal),
                      _ProfileRow(
                        label: 'Nomor Telepon',
                        value: (user.phoneNumber?.trim().isNotEmpty ?? false)
                            ? user.phoneNumber!
                            : 'Belum ditambahkan',
                      ),
                      _divider(pal),
                      _ProfileRow(
                        label: 'Password',
                        value: '••••••••',
                        trailing: TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const ChangePasswordPage(),
                              ),
                            );
                          },
                          child: const Text('Ubah Password'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const EditProfilePage(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit Akun'),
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
    );
  }

  Widget _divider(AppPageColors pal) => Divider(height: 1, color: pal.line);
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.label, required this.value, this.trailing});

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final pal = AppPageColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: pal.muted, fontSize: 11.5)),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: pal.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _EmptyProfile extends StatelessWidget {
  const _EmptyProfile({required this.pal});

  final AppPageColors pal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: profileCardDecoration(pal),
      child: Column(
        children: [
          Icon(Icons.person_off_outlined, size: 40, color: pal.muted),
          const SizedBox(height: 10),
          Text(
            'Belum ada akun yang login',
            style: TextStyle(color: pal.ink, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
