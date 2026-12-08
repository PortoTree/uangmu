import 'package:flutter/foundation.dart';

@immutable
class AuthAccount {
  final String id;
  final String? email;
  final bool isAnonymous;
  final bool isEmailVerified;

  const AuthAccount({
    required this.id,
    required this.email,
    required this.isAnonymous,
    required this.isEmailVerified,
  });

  int get dailyPromptLimit => isEmailVerified ? 15 : 5;
}

abstract interface class AuthRepository {
  bool get isConfigured;
  AuthAccount? get currentAccount;
  Stream<AuthAccount?> get authChanges;
  Future<AuthAccount> ensureGuestSession();
  Future<String?> getAccessToken();
  Future<void> startEmailRegistration({
    required String email,
    required String password,
  });
  Future<void> verifyEmailCode({required String email, required String code});
  Future<void> resendEmailCode(String email);
  Future<void> signInWithEmail({
    required String email,
    required String password,
  });
  Future<void> requestPasswordReset(String email);
  Future<void> completePasswordReset({
    required String email,
    required String code,
    required String newPassword,
  });
  Future<void> signOutToGuest();
}

class AuthRepositoryUnavailable implements Exception {
  const AuthRepositoryUnavailable();

  @override
  String toString() =>
      'Akun dan asisten belum dikonfigurasi. Coba lagi setelah layanan tersedia.';
}
