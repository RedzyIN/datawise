// Popup avatar pada header: nama, email, Lihat Profil, dan logout.
import 'package:datawise/core/theme.dart';
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/shared/widgets/datawise_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fake_auth_service.dart';

const _user = AppUser(
  uid: 'uid-rahasia-123',
  displayName: 'Mawan Pratama',
  email: 'mawan@example.com',
  phoneNumber: '+628123456789',
);

Future<AuthProvider> _pumpHeader(WidgetTester tester) async {
  final auth = AuthProvider(FakeAuthService(_user));

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(body: DatawiseHeader(pageLabel: 'Beranda')),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return auth;
}

void main() {
  testWidgets('popup avatar menampilkan nama dan email tanpa UID', (
    tester,
  ) async {
    await _pumpHeader(tester);

    await tester.tap(find.byKey(const ValueKey('header-avatar')));
    await tester.pumpAndSettle();

    expect(find.text('Mawan Pratama'), findsOneWidget);
    expect(find.text('mawan@example.com'), findsOneWidget);
    expect(find.text('Lihat Profil'), findsOneWidget);
    expect(find.text('Keluar dari Akun'), findsOneWidget);
    expect(find.textContaining('uid-rahasia-123'), findsNothing);
    expect(find.textContaining('UID'), findsNothing);
  });

  testWidgets('nama kosong memakai bagian sebelum @ dari email', (
    tester,
  ) async {
    final auth = AuthProvider(
      FakeAuthService(const AppUser(uid: 'u1', email: 'sarah@mail.com')),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: DatawiseHeader(pageLabel: 'Beranda')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('header-avatar')));
    await tester.pumpAndSettle();

    expect(find.text('Sarah'), findsOneWidget);
    expect(find.text('sarah@mail.com'), findsOneWidget);
  });

  testWidgets('mengetuk area luar menutup popup', (tester) async {
    await _pumpHeader(tester);

    await tester.tap(find.byKey(const ValueKey('header-avatar')));
    await tester.pumpAndSettle();
    expect(find.text('Lihat Profil'), findsOneWidget);

    await tester.tapAt(const Offset(5, 300));
    await tester.pumpAndSettle();

    expect(find.text('Lihat Profil'), findsNothing);
  });

  testWidgets('Lihat Profil membuka halaman Profil Pengguna', (tester) async {
    await _pumpHeader(tester);

    await tester.tap(find.byKey(const ValueKey('header-avatar')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lihat Profil'));
    await tester.pumpAndSettle();

    expect(find.text('Profil Pengguna'), findsOneWidget);
    expect(find.text('Edit Akun'), findsOneWidget);
    expect(find.text('Email Akun'), findsOneWidget);
  });

  testWidgets('Keluar dari Akun memakai dialog konfirmasi yang sama', (
    tester,
  ) async {
    await _pumpHeader(tester);

    await tester.tap(find.byKey(const ValueKey('header-avatar')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keluar dari Akun'));
    await tester.pumpAndSettle();

    expect(find.text('Keluar dari akun?'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
    expect(find.text('Keluar'), findsOneWidget);
  });
}
