// PEMILIK: Anggota A. Nama kelas dan anggota dibekukan (kontrak #3).
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/foundation.dart';

import '../../models/models.dart';
import '../../repositories/user_repository.dart';
import '../../services/auth_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._service, [this._userRepository]) {
    // Pemulihan sesi saat aplikasi dibuka kembali.
    _subscription = _service.authStateChanges().listen(
      (user) {
        if (_ignoreAuthEvents) return;
        unawaited(_handleAuthStateChange(user));
      },
      onError: (Object error, StackTrace stack) {
        logAuthFailure('authStateChanges', error, stack);
        _setUser(null);
        notifyListeners();
      },
    );
  }

  static const _unknownErrorMessage = 'Terjadi kesalahan. Coba lagi.';

  final AuthService _service;
  final UserRepository? _userRepository;
  late final StreamSubscription<AppUser?> _subscription;

  // Login/registrasi mengurus profilnya sendiri. Event sesi yang datang di
  // tengah proses ditahan agar tidak ada dua penulisan SQLite bersamaan.
  bool _ignoreAuthEvents = false;

  AuthStatus _status = AuthStatus.unknown;
  AppUser? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  String? _errorCode;

  AuthStatus get status => _status;
  AppUser? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// True bila Firebase menolak operasi sensitif dan meminta login ulang.
  bool get requiresRecentLogin =>
      _errorCode == AppException.requiresRecentLogin;

  /// Menyimpan profil ke SQLite lalu melengkapi nama dari SQLite bila
  /// Firebase belum mengembalikan nama.
  ///
  /// Autentikasi Firebase dan profil lokal adalah dua sistem berbeda:
  /// kegagalan profil lokal hanya dicatat untuk developer dan tidak boleh
  /// membatalkan sesi yang sudah berhasil.
  Future<AppUser> _syncProfile(AppUser user) async {
    final repo = _userRepository;
    if (repo == null) return user;

    try {
      await repo.upsert(user);
    } catch (error, stack) {
      logAuthFailure('profile.upsert(${user.uid})', error, stack);
      return user;
    }

    if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
      return user;
    }

    try {
      final stored = await repo.getById(user.uid);
      final storedName = stored?.displayName;
      if (storedName == null || storedName.trim().isEmpty) return user;

      return AppUser(
        uid: user.uid,
        displayName: storedName,
        email: user.email,
        phoneNumber: user.phoneNumber,
      );
    } catch (error, stack) {
      logAuthFailure('profile.getById(${user.uid})', error, stack);
      return user;
    }
  }

  Future<bool> login(String email, String password) {
    return _run(() async {
      _ignoreAuthEvents = true;
      try {
        final user = await _service.login(email, password);
        _setUser(await _syncProfile(user));
      } finally {
        _ignoreAuthEvents = false;
      }
    });
  }

  /// Akun baru (beserta nama) disimpan ke Firebase dan profil lokal,
  /// lalu pengguna kembali ke LoginPage.
  Future<bool> register(String name, String email, String password) {
    return _run(() async {
      _ignoreAuthEvents = true;
      try {
        final user = await _service.register(
          email,
          password,
          displayName: name,
        );
        await _syncProfile(user);
        await _logoutQuietly();
      } finally {
        _ignoreAuthEvents = false;
      }
      _setUser(null);
    });
  }

  Future<void> logout() async {
    await _run(() async {
      await _service.logout();
      // Jangan hapus profil lokal atau data paket ketika logout.
      _setUser(null);
    });
  }

  void clearError() {
    if (_errorMessage == null && _errorCode == null) return;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();
  }

  /// Memperbarui nama tampilan di Firebase lalu menyinkronkan `currentUser`
  /// dan profil SQLite sehingga popup avatar dan halaman Profil langsung
  /// menampilkan nama baru.
  Future<bool> updateDisplayName(String name) {
    return _run(() async {
      final updated = await _service.updateDisplayName(name);
      _setUser(await _syncProfile(updated));
    });
  }

  /// Meminta perubahan email. Email di `currentUser` sengaja tidak diubah:
  /// Firebase baru menggantinya setelah tautan verifikasi ditekan pengguna.
  Future<bool> requestEmailChange(String email) {
    return _run(() => _service.requestEmailChange(email));
  }

  /// Mengubah password. Bila [currentPassword] diberikan, sesi diautentikasi
  /// ulang lebih dulu untuk memenuhi `requires-recent-login`.
  Future<bool> changePassword(String newPassword, {String? currentPassword}) {
    return _run(() async {
      final password = currentPassword?.trim();
      if (password != null && password.isNotEmpty) {
        await _service.reauthenticate(password);
      }
      await _service.updatePassword(newPassword);
    });
  }

  /// Mengirim kode OTP ke nomor telepon. Mengembalikan verificationId, atau
  /// null bila gagal (pesan error tersedia di [errorMessage]).
  Future<String?> sendPhoneVerificationCode(String phoneNumber) async {
    _isLoading = true;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      return await _service.sendPhoneVerificationCode(phoneNumber);
    } on AppException catch (e) {
      _errorMessage = e.message;
      _errorCode = e.code;
      return null;
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('sendPhoneVerificationCode', e, stack);
      final mapped = mapFirebaseAuthException(e);
      _errorMessage = mapped.message;
      _errorCode = mapped.code;
      return null;
    } catch (error, stack) {
      logAuthFailure('sendPhoneVerificationCode', error, stack);
      _errorMessage = _unknownErrorMessage;
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Menyelesaikan verifikasi nomor. `currentUser` hanya diperbarui setelah
  /// Firebase mengonfirmasi kode OTP benar.
  Future<bool> confirmPhoneVerificationCode(
    String verificationId,
    String code,
  ) {
    return _run(() async {
      final updated = await _service.confirmPhoneVerificationCode(
        verificationId,
        code,
      );
      _setUser(await _syncProfile(updated));
    });
  }

  /// Autentikasi ulang memakai password saat ini. Password tidak disimpan.
  Future<bool> reauthenticate(String password) {
    return _run(() => _service.reauthenticate(password));
  }

  /// Membaca ulang profil dari Firebase (mis. setelah verifikasi email).
  Future<void> reloadProfile() async {
    try {
      final user = await _service.reloadCurrentUser();
      _setUser(user == null ? null : await _syncProfile(user));
    } on AppException catch (e) {
      _errorMessage = e.message;
      _errorCode = e.code;
    } catch (error, stack) {
      logAuthFailure('reloadProfile', error, stack);
    } finally {
      notifyListeners();
    }
  }

  Future<void> _handleAuthStateChange(AppUser? user) async {
    if (user != null) {
      _setUser(await _syncProfile(user));
    } else {
      _setUser(null);
    }

    notifyListeners();
  }

  Future<void> _logoutQuietly() async {
    try {
      await _service.logout();
    } catch (error, stack) {
      logAuthFailure('logout', error, stack);
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      await action();
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      _errorCode = e.code;
      debugPrint('[DATAWISE auth] gagal (${e.code}): ${e.message}');
      return false;
    } on FirebaseAuthException catch (e, stack) {
      // Jaring pengaman bila ada layanan yang belum memetakan error Firebase.
      logAuthFailure('unhandled FirebaseAuthException', e, stack);
      final mapped = mapFirebaseAuthException(e);
      _errorMessage = mapped.message;
      _errorCode = mapped.code;
      return false;
    } catch (error, stack) {
      logAuthFailure('unexpected', error, stack);
      _errorMessage = _unknownErrorMessage;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _setUser(AppUser? user) {
    _currentUser = user;
    _status = user == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
