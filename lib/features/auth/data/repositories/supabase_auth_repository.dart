import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uangmu/features/auth/domain/repositories/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient? _client;

  const SupabaseAuthRepository({SupabaseClient? client}) : _client = client;

  @override
  bool get isConfigured => _client != null;

  GoTrueClient get _auth {
    final client = _client;
    if (client == null) throw const AuthRepositoryUnavailable();
    return client.auth;
  }

  @override
  AuthAccount? get currentAccount => _toAccount(_client?.auth.currentUser);

  @override
  Stream<AuthAccount?> get authChanges {
    final client = _client;
    if (client == null) return Stream.value(null);
    return client.auth.onAuthStateChange
        .map((state) => _toAccount(state.session?.user))
        .distinct(
          (previous, next) =>
              previous?.id == next?.id &&
              previous?.email == next?.email &&
              previous?.isAnonymous == next?.isAnonymous &&
              previous?.isEmailVerified == next?.isEmailVerified,
        );
  }

  @override
  Future<AuthAccount> ensureGuestSession() async {
    final current = _auth.currentUser;
    if (current != null) return _toAccount(current)!;
    final response = await _auth.signInAnonymously();
    final user = response.user;
    if (user == null) throw const AuthRepositoryUnavailable();
    return _toAccount(user)!;
  }

  @override
  Future<String?> getAccessToken() async {
    if (_client == null) return null;
    if (_auth.currentUser == null) await ensureGuestSession();
    final session = await _auth.getSession();
    return session?.accessToken;
  }

  @override
  Future<void> startEmailRegistration({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim().toLowerCase();
    final current = _auth.currentUser;
    if (current == null) await ensureGuestSession();
    final guest = _auth.currentUser;
    if (guest?.isAnonymous != true) {
      throw const AuthException(
        'Daftarkan akun dari sesi guest atau keluar dari akun aktif terlebih dahulu.',
      );
    }
    await _auth.updateUser(
      UserAttributes(email: trimmedEmail, password: password),
    );
  }

  @override
  Future<void> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    await _auth.verifyOTP(
      email: email.trim().toLowerCase(),
      token: code.trim(),
      type: OtpType.emailChange,
    );
  }

  @override
  Future<void> resendEmailCode(String email) async {
    await _auth.resend(
      type: OtpType.emailChange,
      email: email.trim().toLowerCase(),
    );
  }

  @override
  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    await _auth.resetPasswordForEmail(email.trim().toLowerCase());
  }

  @override
  Future<void> completePasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _auth.verifyOTP(
      email: email.trim().toLowerCase(),
      token: code.trim(),
      type: OtpType.recovery,
    );
    await _auth.updateUser(UserAttributes(password: newPassword));
  }

  @override
  Future<void> signOutToGuest() async {
    await _auth.signOut();
    await ensureGuestSession();
  }

  AuthAccount? _toAccount(User? user) {
    if (user == null) return null;
    return AuthAccount(
      id: user.id,
      email: user.email,
      isAnonymous: user.isAnonymous,
      isEmailVerified: user.emailConfirmedAt != null,
    );
  }
}
