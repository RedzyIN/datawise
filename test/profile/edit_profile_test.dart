// Halaman Edit Akun: nama, email (verifikasi), dan nomor (OTP).
import 'package:datawise/core/theme.dart';
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/features/profile/edit_profile_page.dart';
import 'package:datawise/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fake_auth_service.dart';

const _user = AppUser(
  uid: 'uid-1',
  displayName: 'Mawan Lama',
  email: 'lama@example.com',
);

Future<AuthProvider> _pumpEdit(
  WidgetTester tester, {
  AppUser user = _user,
}) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final auth = AuthProvider(FakeAuthService(user));

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(theme: buildAppTheme(), home: const EditProfilePage()),
    ),
  );
  await tester.pumpAndSettle();

  return auth;
}

void main() {
  testWidgets('field terisi data akun saat ini dan nama bisa diperbarui', (
    tester,
  ) async {
    final auth = await _pumpEdit(tester);

    expect(find.text('Mawan Lama'), findsOneWidget);
    expect(find.text('lama@example.com'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Mawan Baru');
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();

    expect(auth.currentUser?.displayName, 'Mawan Baru');
    expect(find.text('Perubahan profil disimpan.'), findsOneWidget);
  });

  testWidgets('email baru belum berubah sebelum verifikasi Firebase', (
    tester,
  ) async {
    final auth = await _pumpEdit(tester);

    await tester.enterText(
      find.byType(TextFormField).at(1),
      'baru@example.com',
    );
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();

    // Email lama tetap dipakai sampai tautan verifikasi dikonfirmasi.
    expect(auth.currentUser?.email, 'lama@example.com');
    expect(find.textContaining('Tautan verifikasi dikirim'), findsOneWidget);
  });

  testWidgets('requires-recent-login meminta password lalu mengirim ulang', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fake = FakeAuthService(_user)
      ..emailError = const AppException(
        AppException.requiresRecentLogin,
        'Sesi sudah terlalu lama.',
      );
    final auth = AuthProvider(fake);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const EditProfilePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(1),
      'baru@example.com',
    );
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Konfirmasi password'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Lama12345',
    );
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();

    expect(fake.reauthenticateCalls, 1);
    expect(fake.emailChangeCalls, 2);
    expect(find.textContaining('Tautan verifikasi dikirim'), findsOneWidget);
  });

  testWidgets('nomor telepon hanya berubah setelah kode OTP diverifikasi', (
    tester,
  ) async {
    final auth = await _pumpEdit(tester);

    await tester.enterText(find.byType(TextFormField).at(2), '+628123456789');
    await tester.tap(find.text('Kirim Kode Verifikasi'));
    await tester.pumpAndSettle();

    // Sebelum OTP diverifikasi, nomor belum tersimpan.
    expect(auth.currentUser?.phoneNumber, isNull);

    await tester.enterText(find.byType(TextFormField).at(3), '123456');
    await tester.tap(find.textContaining('Verifikasi +628123456789'));
    await tester.pumpAndSettle();

    expect(auth.currentUser?.phoneNumber, '+628123456789');
    expect(find.text('Nomor telepon berhasil diverifikasi.'), findsOneWidget);
  });

  testWidgets('error Firebase saat ubah email ditampilkan dengan jelas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fake = FakeAuthService(_user)
      ..emailError = const AppException(
        AppException.authError,
        'Email sudah terdaftar. Silakan masuk.',
      );
    final auth = AuthProvider(fake);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const EditProfilePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(1),
      'baru@example.com',
    );
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();

    expect(fake.emailChangeCalls, 1);
    expect(auth.currentUser?.email, 'lama@example.com');
    expect(find.text('Email sudah terdaftar. Silakan masuk.'), findsWidgets);
  });
}
