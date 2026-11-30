// Pengujian Authentication & Settings (Mawan, pekan 5).
//
// Memakai AuthService palsu: tidak ada Firebase produksi, tidak ada password
// asli, dan tidak ada akses jaringan.
import 'dart:async';

import 'package:datawise/features/auth/auth_provider.dart';
import 'package:datawise/models/models.dart';
import 'package:datawise/repositories/in_memory/in_memory_repositories.dart';
import 'package:datawise/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthService implements AuthService {
  final StreamController<AppUser?> _changes =
      StreamController<AppUser?>.broadcast();

  AppUser? _current;
  AppException? registerError;
  AppException? loginError;

  int registerCalls = 0;
  int loginCalls = 0;
  int logoutCalls = 0;

  @override
  Stream<AppUser?> authStateChanges() async* {
    // Meniru Firebase: sesi yang masih aktif langsung dikirim saat didengar.
    yield _current;
    yield* _changes.stream;
  }

  @override
  AppUser? get currentUser => _current;

  @override
  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    registerCalls++;

    final error = registerError;
    if (error != null) throw error;

    final user = AppUser(
      uid: 'uid-$email',
      displayName: displayName,
      email: email,
    );

    _current = user;
    _changes.add(user);

    return user;
  }

  @override
  Future<AppUser> login(String email, String password) async {
    loginCalls++;

    final error = loginError;
    if (error != null) throw error;

    final user = AppUser(uid: 'uid-$email', email: email);

    _current = user;
    _changes.add(user);

    return user;
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    _current = null;
    _changes.add(null);
  }

  @override
  Future<AppUser> updateDisplayName(String displayName) async {
    final user = _current!;
    final updated = AppUser(
      uid: user.uid,
      displayName: displayName,
      email: user.email,
      phoneNumber: user.phoneNumber,
    );
    _current = updated;
    return updated;
  }

  @override
  Future<void> requestEmailChange(String newEmail) async {}

  @override
  Future<void> updatePassword(String newPassword) async {}

  @override
  Future<void> reauthenticate(String password) async {}

  @override
  Future<String> sendPhoneVerificationCode(String phoneNumber) async {
    throw const AppException(
      AppException.authError,
      'Phone Auth belum dikonfigurasi pada test.',
    );
  }

  @override
  Future<AppUser> confirmPhoneVerificationCode(
    String verificationId,
    String code,
  ) async {
    throw const AppException(
      AppException.authError,
      'Phone Auth belum dikonfigurasi pada test.',
    );
  }

  @override
  Future<AppUser?> reloadCurrentUser() async => _current;

  Future<void> close() => _changes.close();
}

DataPackage _package({
  required String userId,
  required String name,
  PackageStatus status = PackageStatus.active,
}) {
  final now = DateTime.now();

  return DataPackage(
    userId: userId,
    packageName: name,
    operatorName: 'Telkomsel',
    advertisedTotalQuotaBytes: 10000000000,
    startDate: DateTime(now.year, now.month, now.day),
    endDate: DateTime(now.year, now.month, now.day + 30),
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late _FakeAuthService service;
  late InMemoryUserRepository users;
  late AuthProvider provider;

  setUp(() {
    service = _FakeAuthService();
    users = InMemoryUserRepository();
    provider = AuthProvider(service, users);
  });

  tearDown(() async {
    provider.dispose();
    await service.close();
  });

  group('Register', () {
    test('register berhasil menyimpan profil dan mengakhiri sesi', () async {
      final ok = await provider.register('Budi', 'budi@mail.com', 'rahasia123');

      await pumpEventQueue();

      expect(ok, isTrue);
      expect(provider.errorMessage, isNull);

      // Alur aplikasi: setelah daftar, pengguna kembali ke halaman login.
      expect(provider.currentUser, isNull);
      expect(provider.status, AuthStatus.unauthenticated);
      expect(service.currentUser, isNull);

      final stored = await users.getById('uid-budi@mail.com');

      expect(stored, isNotNull);
      expect(stored!.displayName, 'Budi');
      expect(stored.email, 'budi@mail.com');
    });

    test('register gagal memberi pesan tanpa membuat sesi', () async {
      service.registerError = const AppException(
        AppException.authError,
        'Email sudah terdaftar. Silakan masuk.',
      );

      final ok = await provider.register('Budi', 'budi@mail.com', 'rahasia123');

      expect(ok, isFalse);
      expect(provider.errorMessage, 'Email sudah terdaftar. Silakan masuk.');
      expect(provider.currentUser, isNull);
      expect(await users.getById('uid-budi@mail.com'), isNull);
    });
  });

  group('Login', () {
    test('login berhasil mengaktifkan sesi', () async {
      final ok = await provider.login('sarah@mail.com', 'rahasia123');

      await pumpEventQueue();

      expect(ok, isTrue);
      expect(provider.status, AuthStatus.authenticated);
      expect(provider.currentUser?.uid, 'uid-sarah@mail.com');
      expect(provider.currentUser?.email, 'sarah@mail.com');
      expect(await users.getById('uid-sarah@mail.com'), isNotNull);
    });

    test('login gagal tidak mengaktifkan sesi', () async {
      service.loginError = const AppException(
        AppException.authError,
        'Email atau password salah.',
      );

      final ok = await provider.login('sarah@mail.com', 'salah');

      expect(ok, isFalse);
      expect(provider.errorMessage, 'Email atau password salah.');
      expect(provider.currentUser, isNull);
      expect(provider.status, isNot(AuthStatus.authenticated));
    });
  });

  group('Logout dan sesi', () {
    test('logout membersihkan sesi tanpa menghapus profil lokal', () async {
      await provider.login('sarah@mail.com', 'rahasia123');

      await provider.logout();
      await pumpEventQueue();

      expect(provider.currentUser, isNull);
      expect(provider.status, AuthStatus.unauthenticated);
      expect(service.logoutCalls, greaterThanOrEqualTo(1));

      // Data lokal tidak ikut dihapus saat logout.
      expect(await users.getById('uid-sarah@mail.com'), isNotNull);
    });

    test('sesi tetap tersedia saat provider dibuat ulang', () async {
      await service.login('sarah@mail.com', 'rahasia123');

      final restarted = AuthProvider(service, users);

      addTearDown(restarted.dispose);

      await pumpEventQueue();

      expect(restarted.status, AuthStatus.authenticated);
      expect(restarted.currentUser?.uid, 'uid-sarah@mail.com');
    });

    test('stream sesi kosong membuat provider tidak terautentikasi', () async {
      await provider.login('sarah@mail.com', 'rahasia123');

      await service.logout();
      await pumpEventQueue();

      expect(provider.currentUser, isNull);
      expect(provider.status, AuthStatus.unauthenticated);
    });
  });

  group('Pergantian akun', () {
    test('akun A ke akun B tidak membawa data akun A', () async {
      final packages = InMemoryPackageRepository();
      final settings = InMemorySettingsRepository();

      await packages.add(_package(userId: 'uid-a@mail.com', name: 'Paket A'));
      await packages.add(_package(userId: 'uid-b@mail.com', name: 'Paket B'));

      await settings.updateNotifications(
        'uid-a@mail.com',
        enabled: false,
        updatedAt: DateTime.now(),
      );
      await settings.updateNotifications(
        'uid-b@mail.com',
        enabled: true,
        updatedAt: DateTime.now(),
      );

      await provider.login('a@mail.com', 'rahasia123');
      await pumpEventQueue();

      expect(provider.currentUser?.uid, 'uid-a@mail.com');
      expect(
        (await packages.getAll('uid-a@mail.com')).single.packageName,
        'Paket A',
      );
      expect(
        (await settings.getByUserId('uid-a@mail.com'))!.notificationsEnabled,
        isFalse,
      );

      await provider.logout();
      await provider.login('b@mail.com', 'rahasia123');
      await pumpEventQueue();

      expect(provider.currentUser?.uid, 'uid-b@mail.com');

      final packagesB = await packages.getAll('uid-b@mail.com');

      expect(packagesB, hasLength(1));
      expect(packagesB.single.packageName, 'Paket B');

      // Preferensi akun B tidak terpengaruh akun A.
      expect(
        (await settings.getByUserId('uid-b@mail.com'))!.notificationsEnabled,
        isTrue,
      );
    });

    test('paket akun A tidak pernah muncul pada akun B', () async {
      final packages = InMemoryPackageRepository();

      await packages.add(_package(userId: 'uid-a', name: 'Paket Rahasia A'));

      final packagesB = await packages.getAll('uid-b');

      expect(packagesB, isEmpty);
      expect(
        (await packages.getAll('uid-a')).single.packageName,
        'Paket Rahasia A',
      );
    });
  });

  group('Pemetaan error Firebase', () {
    test('email sudah terdaftar dipetakan ke pesan yang jelas', () {
      final mapped = mapFirebaseAuthException(
        FirebaseAuthException(code: 'email-already-in-use'),
      );

      expect(mapped.code, AppException.authError);
      expect(mapped.message, 'Email sudah terdaftar. Silakan masuk.');
    });

    test('password salah tidak membocorkan detail akun', () {
      final mapped = mapFirebaseAuthException(
        FirebaseAuthException(code: 'wrong-password'),
      );

      expect(mapped.message, 'Email atau password salah.');
    });

    test('kode tidak dikenal tetap memberi pesan aman', () {
      final mapped = mapFirebaseAuthException(
        FirebaseAuthException(code: 'sesuatu-baru'),
      );

      expect(mapped.code, AppException.unknown);
      expect(mapped.message, contains('sesuatu-baru'));
    });
  });
}
