import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/models.dart';

/// Mencatat kegagalan autentikasi/persistensi ke debug console.
///
/// Hanya untuk pesan error dan stack trace. Jangan pernah mengirim password,
/// token, atau data sensitif lain ke fungsi ini.
void logAuthFailure(String operation, Object error, [StackTrace? stack]) {
  debugPrint('[DATAWISE auth] $operation gagal: $error');
  if (stack != null) {
    debugPrintStack(stackTrace: stack, label: '[DATAWISE auth] $operation');
  }
}

AppException mapFirebaseAuthException(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-email':
      return const AppException(
        AppException.validation,
        'Format email tidak valid.',
      );

    case 'missing-password':
      return const AppException(
        AppException.validation,
        'Password wajib diisi.',
      );

    case 'email-already-in-use':
      return const AppException(
        AppException.authError,
        'Email sudah terdaftar. Silakan masuk.',
      );

    case 'credential-already-in-use':
      return const AppException(
        AppException.authError,
        'Nomor atau kredensial ini sudah dipakai akun lain.',
      );

    case 'provider-already-linked':
      return const AppException(
        AppException.authError,
        'Akun ini sudah memiliki nomor telepon terverifikasi.',
      );

    case 'invalid-verification-code':
    case 'invalid-verification-id':
      return const AppException(
        AppException.validation,
        'Kode verifikasi tidak valid atau sudah kedaluwarsa.',
      );

    case 'weak-password':
      return const AppException(
        AppException.validation,
        'Password terlalu lemah (minimal 6 karakter).',
      );

    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return const AppException(
        AppException.authError,
        'Email atau password salah.',
      );

    case 'user-disabled':
      return const AppException(
        AppException.authError,
        'Akun ini telah dinonaktifkan.',
      );

    case 'too-many-requests':
      return const AppException(
        AppException.authError,
        'Terlalu banyak percobaan. Coba lagi nanti.',
      );

    case 'network-request-failed':
      return const AppException(
        AppException.authError,
        'Koneksi internet bermasalah. Periksa jaringan lalu coba lagi.',
      );

    case 'operation-not-allowed':
      return const AppException(
        AppException.authError,
        'Metode login Email/Password belum diaktifkan di Firebase Console.',
      );

    case 'api-key-not-valid':
    case 'invalid-api-key':
    case 'app-not-authorized':
    case 'configuration-not-found':
    case 'project-not-found':
    case 'unauthorized-domain':
      return const AppException(
        AppException.authError,
        'Konfigurasi Firebase aplikasi tidak cocok. Hubungi pengembang.',
      );

    case 'channel-error':
    case 'internal-error':
      return const AppException(
        AppException.authError,
        'Layanan Firebase tidak merespons. Coba lagi.',
      );

    case 'requires-recent-login':
      return const AppException(
        AppException.requiresRecentLogin,
        'Sesi sudah terlalu lama. Masukkan password akun untuk melanjutkan.',
      );

    default:
      return AppException(
        AppException.unknown,
        'Autentikasi gagal (${e.code}). Coba lagi.',
      );
  }
}

abstract class AuthService {
  Stream<AppUser?> authStateChanges();
  AppUser? get currentUser;
  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  });
  Future<AppUser> login(String email, String password);
  Future<void> logout();

  /// Memperbarui nama tampilan Firebase.
  Future<AppUser> updateDisplayName(String displayName);

  /// Mengirim tautan verifikasi ke email baru. Email Firebase belum berubah
  /// sampai pengguna menekan tautan tersebut.
  Future<void> requestEmailChange(String newEmail);

  /// Memperbarui password akun yang sedang login.
  Future<void> updatePassword(String newPassword);

  /// Autentikasi ulang memakai password akun (tidak disimpan di mana pun).
  Future<void> reauthenticate(String password);

  /// Mengirim kode OTP ke nomor telepon; mengembalikan verificationId.
  Future<String> sendPhoneVerificationCode(String phoneNumber);

  /// Menyelesaikan verifikasi nomor dan menautkannya ke akun.
  Future<AppUser> confirmPhoneVerificationCode(
    String verificationId,
    String code,
  );

  /// Membaca ulang data pengguna dari Firebase (mis. status verifikasi email).
  Future<AppUser?> reloadCurrentUser();
}

class FirebaseAuthService implements AuthService {
  // Menggunakan FirebaseAuth bawaan jika tidak ada yang diberikan.
  FirebaseAuthService([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  // Mengubah User Firebase menjadi AppUser aplikasi.
  AppUser? _toAppUser(User? user) {
    if (user == null) return null;

    return AppUser(
      uid: user.uid,
      displayName: user.displayName,
      email: user.email,
      phoneNumber: user.phoneNumber,
    );
  }

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException(
        AppException.authError,
        'Sesi login tidak ditemukan. Silakan masuk ulang.',
      );
    }
    return user;
  }

  @override
  Stream<AppUser?> authStateChanges() {
    return _auth.authStateChanges().map(_toAppUser);
  }

  @override
  AppUser? get currentUser {
    return _toAppUser(_auth.currentUser);
  }

  @override
  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final created = result.user;
      if (created == null) {
        throw const AppException(
          AppException.authError,
          'Registrasi gagal. Data pengguna tidak ditemukan.',
        );
      }

      // Akun Firebase sudah jadi di titik ini. Nama tampilan bersifat
      // pelengkap: kegagalannya tidak boleh membuat registrasi dianggap gagal.
      final name = displayName?.trim();
      if (name != null && name.isNotEmpty) {
        try {
          await created.updateDisplayName(name);
          await created.reload();
        } catch (error, stack) {
          logAuthFailure('register.updateDisplayName', error, stack);
        }
      }

      return AppUser(
        uid: created.uid,
        displayName: (created.displayName?.trim().isEmpty ?? true)
            ? name
            : created.displayName,
        email: created.email,
        phoneNumber: created.phoneNumber,
      );
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('register', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<AppUser> login(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = _toAppUser(result.user);

      if (user == null) {
        throw const AppException(
          AppException.authError,
          'Login gagal. Data pengguna tidak ditemukan.',
        );
      }

      return user;
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('login', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('logout', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<AppUser> updateDisplayName(String displayName) async {
    final user = _requireUser();
    final name = displayName.trim();

    if (name.isEmpty) {
      throw const AppException(
        AppException.validation,
        'Nama akun tidak boleh kosong.',
      );
    }

    try {
      await user.updateDisplayName(name);
      await user.reload();

      final updated = _toAppUser(_auth.currentUser ?? user);
      if (updated == null) {
        throw const AppException(
          AppException.authError,
          'Profil Firebase tidak ditemukan.',
        );
      }
      return updated;
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('updateDisplayName', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<void> requestEmailChange(String newEmail) async {
    final user = _requireUser();
    final email = newEmail.trim().toLowerCase();

    if (email.isEmpty || !email.contains('@')) {
      throw const AppException(
        AppException.validation,
        'Format email tidak valid.',
      );
    }
    if (email == user.email?.toLowerCase()) {
      throw const AppException(
        AppException.validation,
        'Email baru sama dengan email saat ini.',
      );
    }

    try {
      // verifyBeforeUpdateEmail: email baru baru aktif setelah pengguna
      // menekan tautan verifikasi yang dikirim Firebase.
      await user.verifyBeforeUpdateEmail(email);
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('requestEmailChange', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    final user = _requireUser();

    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('updatePassword', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<void> reauthenticate(String password) async {
    final user = _requireUser();
    final email = user.email;

    if (email == null || email.isEmpty) {
      throw const AppException(
        AppException.authError,
        'Akun ini tidak memakai login email/password.',
      );
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('reauthenticate', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<String> sendPhoneVerificationCode(String phoneNumber) async {
    _requireUser();

    final phone = phoneNumber.trim();
    if (!phone.startsWith('+') || phone.length < 8) {
      throw const AppException(
        AppException.validation,
        'Gunakan format internasional, contoh +628123456789.',
      );
    }

    final completer = Completer<String>();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (_) {
          // Verifikasi otomatis hanya berlaku pada perangkat tertentu; alur
          // utama tetap memakai kode OTP yang diketik pengguna.
        },
        verificationFailed: (e) {
          if (!completer.isCompleted) {
            completer.completeError(mapFirebaseAuthException(e));
          }
        },
        codeSent: (verificationId, _) {
          if (!completer.isCompleted) completer.complete(verificationId);
        },
        codeAutoRetrievalTimeout: (_) {
          if (!completer.isCompleted) {
            completer.completeError(
              const AppException(
                AppException.authError,
                'Waktu pengambilan kode habis. Kirim ulang kode.',
              ),
            );
          }
        },
      );
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('sendPhoneVerificationCode', e, stack);
      throw mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (error, stack) {
      logAuthFailure('sendPhoneVerificationCode', error, stack);
      throw const AppException(
        AppException.authError,
        'Verifikasi nomor telepon belum dapat dijalankan di perangkat ini. '
        'Pastikan Phone Authentication aktif di Firebase Console.',
      );
    }

    return completer.future;
  }

  @override
  Future<AppUser> confirmPhoneVerificationCode(
    String verificationId,
    String code,
  ) async {
    final user = _requireUser();
    final smsCode = code.trim();

    if (smsCode.isEmpty) {
      throw const AppException(
        AppException.validation,
        'Kode verifikasi wajib diisi.',
      );
    }

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );

      // linkWithCredential menautkan nomor ke akun yang sudah login tanpa
      // mengubah UID pengguna.
      final result = await user.linkWithCredential(credential);
      final linked = result.user ?? _auth.currentUser ?? user;
      await linked.reload();

      final updated = _toAppUser(linked);
      if (updated == null) {
        throw const AppException(
          AppException.authError,
          'Nomor terverifikasi, tetapi profil tidak dapat dibaca.',
        );
      }
      return updated;
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('confirmPhoneVerificationCode', e, stack);
      throw mapFirebaseAuthException(e);
    }
  }

  @override
  Future<AppUser?> reloadCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      await user.reload();
    } on FirebaseAuthException catch (e, stack) {
      logAuthFailure('reloadCurrentUser', e, stack);
      throw mapFirebaseAuthException(e);
    }

    return _toAppUser(_auth.currentUser);
  }
}
