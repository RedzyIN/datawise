// AuthService palsu untuk pengujian profil tanpa Firebase asli.
import 'dart:async';

import 'package:datawise/models/models.dart';
import 'package:datawise/services/auth_service.dart';

class FakeAuthService implements AuthService {
  FakeAuthService(AppUser? user) : _current = user;

  AppUser? _current;
  final StreamController<AppUser?> _changes =
      StreamController<AppUser?>.broadcast();

  AppException? emailError;
  AppException? passwordError;
  AppException? phoneSendError;
  AppException? phoneConfirmError;

  int updateNameCalls = 0;
  int emailChangeCalls = 0;
  int passwordCalls = 0;
  int reauthenticateCalls = 0;
  int sendCodeCalls = 0;
  int confirmCodeCalls = 0;

  String? lastRequestedEmail;
  String? lastPassword;
  String? lastVerificationId;
  String? lastCode;
  String? lastSentPhone;
  String verificationId = 'vid-123';

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  AppUser? get currentUser => _current;

  @override
  Future<AppUser> login(String email, String password) async {
    final user = AppUser(uid: 'uid-1', email: email);
    _current = user;
    return user;
  }

  @override
  Future<AppUser> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    final user = AppUser(uid: 'uid-1', displayName: displayName, email: email);
    _current = user;
    return user;
  }

  @override
  Future<void> logout() async {
    _current = null;
  }

  @override
  Future<AppUser> updateDisplayName(String displayName) async {
    updateNameCalls++;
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
  Future<void> requestEmailChange(String newEmail) async {
    emailChangeCalls++;
    lastRequestedEmail = newEmail;
    final error = emailError;
    if (error != null) throw error;
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    passwordCalls++;
    lastPassword = newPassword;
    final error = passwordError;
    if (error != null) throw error;
  }

  @override
  Future<void> reauthenticate(String password) async {
    reauthenticateCalls++;
    lastPassword = password;

    // Meniru Firebase: setelah autentikasi ulang, operasi sensitif boleh
    // dicoba kembali.
    if (emailError?.code == AppException.requiresRecentLogin) {
      emailError = null;
    }
  }

  @override
  Future<String> sendPhoneVerificationCode(String phoneNumber) async {
    sendCodeCalls++;
    lastSentPhone = phoneNumber;
    final error = phoneSendError;
    if (error != null) throw error;
    return verificationId;
  }

  @override
  Future<AppUser> confirmPhoneVerificationCode(
    String verificationId,
    String code,
  ) async {
    confirmCodeCalls++;
    lastVerificationId = verificationId;
    lastCode = code;
    final error = phoneConfirmError;
    if (error != null) throw error;

    final user = _current!;
    final updated = AppUser(
      uid: user.uid,
      displayName: user.displayName,
      email: user.email,
      phoneNumber: lastSentPhone ?? user.phoneNumber,
    );
    _current = updated;
    return updated;
  }

  @override
  Future<AppUser?> reloadCurrentUser() async => _current;
}
