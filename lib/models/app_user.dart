class AppUser {
  final String uid;
  final String? displayName;
  final String? email;

  /// Nomor telepon terverifikasi dari Firebase Authentication.
  ///
  /// Tidak disimpan di SQLite: Firebase adalah sumber kebenarannya dan nomor
  /// hanya dianggap valid setelah proses verifikasi OTP berhasil.
  final String? phoneNumber;

  const AppUser({
    required this.uid,
    this.displayName,
    this.email,
    this.phoneNumber,
  });

  /// Nama tampilan; bila kosong memakai bagian sebelum `@` dari email.
  String get effectiveDisplayName {
    final name = displayName?.trim();
    if (name != null && name.isNotEmpty) return name;

    final emailValue = email?.trim() ?? '';
    final local = emailValue.split('@').first;
    if (local.isEmpty) return 'Pengguna';

    return local[0].toUpperCase() + local.substring(1);
  }
}
