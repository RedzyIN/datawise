// Halaman Profil Pengguna: informasi akun dan navigasi ke Edit/Ubah Password.
import 'package:datawise/core/theme.dart';
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/features/profile/profile_page.dart';
import 'package:datawise/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fake_auth_service.dart';

Future<void> _pumpProfile(WidgetTester tester, AppUser user) async {
  final auth = AuthProvider(FakeAuthService(user));

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(theme: buildAppTheme(), home: const ProfilePage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('menampilkan nama, email, password tersensor, tanpa UID', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpProfile(
      tester,
      const AppUser(
        uid: 'uid-rahasia-999',
        displayName: 'Mawan Pratama',
        email: 'mawan@example.com',
      ),
    );

    expect(find.text('Mawan Pratama'), findsOneWidget);
    expect(find.text('mawan@example.com'), findsOneWidget);
    expect(find.text('••••••••'), findsOneWidget);
    expect(find.text('Ubah Password'), findsOneWidget);
    expect(find.text('Edit Akun'), findsOneWidget);
    expect(find.textContaining('UID'), findsNothing);
    expect(find.textContaining('uid-rahasia-999'), findsNothing);
  });

  testWidgets('nomor telepon kosong ditampilkan sebagai Belum ditambahkan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpProfile(
      tester,
      const AppUser(uid: 'u1', displayName: 'Kiki', email: 'kiki@mail.com'),
    );

    expect(find.text('Nomor Telepon'), findsOneWidget);
    expect(find.text('Belum ditambahkan'), findsOneWidget);
  });

  testWidgets('nomor telepon terverifikasi ikut ditampilkan', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpProfile(
      tester,
      const AppUser(
        uid: 'u1',
        displayName: 'Kiki',
        email: 'kiki@mail.com',
        phoneNumber: '+628123456789',
      ),
    );

    expect(find.text('+628123456789'), findsOneWidget);
    expect(find.text('Belum ditambahkan'), findsNothing);
  });

  testWidgets('tombol Edit Akun membuka halaman edit', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpProfile(
      tester,
      const AppUser(uid: 'u1', displayName: 'Kiki', email: 'kiki@mail.com'),
    );

    await tester.tap(find.text('Edit Akun'));
    await tester.pumpAndSettle();

    expect(find.text('Simpan Perubahan'), findsOneWidget);
    expect(find.text('Nama Akun'), findsOneWidget);
  });

  testWidgets('tautan Ubah Password membuka halaman ganti password', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pumpProfile(
      tester,
      const AppUser(uid: 'u1', displayName: 'Kiki', email: 'kiki@mail.com'),
    );

    await tester.tap(find.text('Ubah Password'));
    await tester.pumpAndSettle();

    expect(find.text('Password Baru'), findsOneWidget);
    expect(find.text('Konfirmasi Password Baru'), findsOneWidget);
  });
}
