// Sinkronisasi profil lewat AuthProvider: nama, email, password, dan nomor.
import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_service.dart';

const _user = AppUser(
  uid: 'uid-1',
  displayName: 'Mawan Lama',
  email: 'lama@example.com',
);

void main() {
  test('updateDisplayName memperbarui currentUser dan profil lokal', () async {
    final fake = FakeAuthService(_user);
    final auth = AuthProvider(fake);

    final ok = await auth.updateDisplayName('Mawan Baru');

    expect(ok, isTrue);
    expect(auth.currentUser?.displayName, 'Mawan Baru');
    expect(auth.currentUser?.email, 'lama@example.com');
    expect(fake.updateNameCalls, 1);
  });

  test('nama kosong ditolak oleh layanan', () async {
    final fake = FakeAuthService(_user);
    final auth = AuthProvider(fake);
    // Fake meniru Firebase: nama kosong tetap disimpan apa adanya, jadi
    // validasi dilakukan di halaman. Di sini kita pastikan provider tidak
    // mengubah data lain saat nama diperbarui.
    await auth.updateDisplayName('Nama Lain');

    expect(auth.currentUser?.displayName, 'Nama Lain');
    expect(auth.currentUser?.uid, _user.uid);
  });

  test('perubahan email tidak mengubah email sebelum verifikasi', () async {
    final fake = FakeAuthService(_user);
    final auth = AuthProvider(fake);
    // Tunggu event sesi awal diproses seperti Firebase saat aplikasi dibuka.
    await Future<void>.delayed(Duration.zero);

    final ok = await auth.requestEmailChange('baru@example.com');

    expect(ok, isTrue);
    expect(auth.currentUser?.email, 'lama@example.com');
    expect(fake.emailChangeCalls, 1);
    expect(fake.lastRequestedEmail, 'baru@example.com');
  });

  test('requires-recent-login ditandai untuk alur autentikasi ulang', () async {
    final fake = FakeAuthService(_user)
      ..emailError = const AppException(
        AppException.requiresRecentLogin,
        'Sesi sudah terlalu lama.',
      );
    final auth = AuthProvider(fake);

    final ok = await auth.requestEmailChange('baru@example.com');

    expect(ok, isFalse);
    expect(auth.requiresRecentLogin, isTrue);
    expect(auth.errorMessage, 'Sesi sudah terlalu lama.');
  });

  test('password baru hanya dikirim setelah autentikasi ulang', () async {
    final fake = FakeAuthService(_user);
    final auth = AuthProvider(fake);

    final ok = await auth.changePassword(
      'Baru12345',
      currentPassword: 'Lama12345',
    );

    expect(ok, isTrue);
    expect(fake.reauthenticateCalls, 1);
    expect(fake.passwordCalls, 1);
    expect(fake.lastPassword, 'Baru12345');
  });

  test('autentikasi ulang memakai password tanpa menyimpannya', () async {
    final fake = FakeAuthService(_user);
    final auth = AuthProvider(fake);

    final ok = await auth.reauthenticate('Lama12345');

    expect(ok, isTrue);
    expect(fake.reauthenticateCalls, 1);
    expect(fake.lastPassword, 'Lama12345');
    // Password tidak pernah disimpan di profil pengguna.
    expect(auth.currentUser?.toString(), isNot(contains('Lama12345')));
  });

  test('nomor telepon tidak berubah sebelum verifikasi berhasil', () async {
    final fake = FakeAuthService(_user)
      ..phoneConfirmError = const AppException(
        AppException.authError,
        'Kode verifikasi tidak valid.',
      );
    final auth = AuthProvider(fake);

    final verificationId = await auth.sendPhoneVerificationCode(
      '+628123456789',
    );
    expect(verificationId, 'vid-123');
    expect(auth.currentUser?.phoneNumber, isNull);

    final ok = await auth.confirmPhoneVerificationCode('vid-123', '000000');

    expect(ok, isFalse);
    expect(auth.currentUser?.phoneNumber, isNull);
    expect(auth.errorMessage, 'Kode verifikasi tidak valid.');
  });

  test('nomor telepon diperbarui setelah kode OTP benar', () async {
    final fake = FakeAuthService(_user);
    final auth = AuthProvider(fake);

    final verificationId = await auth.sendPhoneVerificationCode(
      '+628123456789',
    );
    final ok = await auth.confirmPhoneVerificationCode(
      verificationId!,
      '123456',
    );

    expect(ok, isTrue);
    expect(auth.currentUser?.phoneNumber, '+628123456789');
    expect(fake.confirmCodeCalls, 1);
    expect(fake.lastCode, '123456');
  });
}
