// Halaman Ganti Password: validasi konfirmasi, sukses, dan error Firebase.
import 'package:datawise/core/theme.dart';
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/features/profile/change_password_page.dart';
import 'package:datawise/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fake_auth_service.dart';

Future<void> _openPage(WidgetTester tester, FakeAuthService fake) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final auth = AuthProvider(fake);

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const ChangePasswordPage(),
                ),
              ),
              child: const Text('Buka Ganti Password'),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Buka Ganti Password'));
  await tester.pumpAndSettle();
}

const _user = AppUser(uid: 'u1', email: 'mawan@example.com');

void main() {
  testWidgets('konfirmasi password harus sama dengan password baru', (
    tester,
  ) async {
    final fake = FakeAuthService(_user);
    await _openPage(tester, fake);

    await tester.enterText(find.byType(TextFormField).at(0), 'Baru12345');
    await tester.enterText(find.byType(TextFormField).at(1), 'Beda12345');
    await tester.tap(find.text('Simpan Password'));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi password tidak sama.'), findsOneWidget);
    expect(fake.passwordCalls, 0);
  });

  testWidgets('password valid memperbarui password lalu kembali', (
    tester,
  ) async {
    final fake = FakeAuthService(_user);
    await _openPage(tester, fake);

    await tester.enterText(find.byType(TextFormField).at(0), 'Baru12345');
    await tester.enterText(find.byType(TextFormField).at(1), 'Baru12345');
    await tester.tap(find.text('Simpan Password'));
    await tester.pumpAndSettle();

    expect(fake.passwordCalls, 1);
    expect(fake.lastPassword, 'Baru12345');
    expect(find.text('Password berhasil diperbarui.'), findsOneWidget);
    expect(find.text('Buka Ganti Password'), findsOneWidget);
  });

  testWidgets('requires-recent-login meminta password saat ini', (
    tester,
  ) async {
    final fake = FakeAuthService(_user)
      ..passwordError = const AppException(
        AppException.requiresRecentLogin,
        'Sesi sudah terlalu lama. Masukkan password akun untuk melanjutkan.',
      );
    await _openPage(tester, fake);

    await tester.enterText(find.byType(TextFormField).at(0), 'Baru12345');
    await tester.enterText(find.byType(TextFormField).at(1), 'Baru12345');
    await tester.tap(find.text('Simpan Password'));
    // TextField di dialog berkedip; pumpAndSettle tidak pernah tenang.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Dialog autentikasi ulang muncul; password tidak disimpan di mana pun.
    expect(find.text('Konfirmasi password'), findsOneWidget);
    expect(find.text('Password saat ini'), findsOneWidget);
  });

  testWidgets('error Firebase lain ditampilkan di halaman', (tester) async {
    final fake = FakeAuthService(_user)
      ..passwordError = const AppException(
        AppException.authError,
        'Password terlalu lemah (minimal 6 karakter).',
      );
    await _openPage(tester, fake);

    await tester.enterText(find.byType(TextFormField).at(0), 'Baru12345');
    await tester.enterText(find.byType(TextFormField).at(1), 'Baru12345');
    await tester.tap(find.text('Simpan Password'));
    await tester.pumpAndSettle();

    expect(
      find.text('Password terlalu lemah (minimal 6 karakter).'),
      findsWidgets,
    );
    expect(find.text('Konfirmasi password'), findsNothing);
  });
}
