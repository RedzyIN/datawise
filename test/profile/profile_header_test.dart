// Header halaman profil dan form paket: hanya tombol kembali + judul.
import 'package:datawise/core/theme.dart';
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/features/package/package_theme.dart';
import 'package:datawise/features/profile/change_password_page.dart';
import 'package:datawise/features/profile/edit_profile_page.dart';
import 'package:datawise/features/profile/profile_page.dart';
import 'package:datawise/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fake_auth_service.dart';

void main() {
  AuthProvider buildAuth() => AuthProvider(
    FakeAuthService(
      const AppUser(uid: 'u1', displayName: 'Kiki', email: 'kiki@mail.com'),
    ),
  );

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: buildAuth(),
        child: MaterialApp(theme: buildAppTheme(), home: page),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectSimpleHeader(String title) {
    expect(find.byKey(const ValueKey('page-header-title')), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(find.byKey(const ValueKey('header-avatar')), findsNothing);
    expect(find.text('DATAWISE'), findsNothing);
  }

  testWidgets('Lihat Profil memakai header sederhana tanpa avatar', (
    tester,
  ) async {
    await pumpPage(tester, const ProfilePage());
    expectSimpleHeader('Profil Pengguna');
  });

  testWidgets('Edit Akun memakai header sederhana tanpa avatar', (
    tester,
  ) async {
    await pumpPage(tester, const EditProfilePage());
    expectSimpleHeader('Edit Akun');
  });

  testWidgets('Ganti Password memakai header sederhana tanpa avatar', (
    tester,
  ) async {
    await pumpPage(tester, const ChangePasswordPage());
    expectSimpleHeader('Ganti Password');
  });

  testWidgets('tombol kembali pada header meninggalkan halaman profil', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: buildAuth(),
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfilePage(),
                    ),
                  ),
                  child: const Text('Halaman Awal'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Halaman Awal'));
    await tester.pumpAndSettle();
    expect(find.text('Profil Pengguna'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('page-header-back')));
    await tester.pumpAndSettle();

    expect(find.text('Halaman Awal'), findsOneWidget);
    expect(find.text('Profil Pengguna'), findsNothing);
  });

  testWidgets('header form paket tanpa avatar profil', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          appBar: PkgAppBar(title: 'Tambah Paket'),
          body: SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tambah Paket'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byType(PkgAvatar), findsNothing);
  });
}
