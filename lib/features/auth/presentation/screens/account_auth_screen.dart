import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/repositories/auth_repository.dart';

enum _AuthMode {
  login,
  register,
  verifyEmail,
  forgotPassword,
  resetPassword,
  account,
}

class AccountAuthScreen extends StatefulWidget {
  final AuthRepository repository;

  const AccountAuthScreen({super.key, required this.repository});

  @override
  State<AccountAuthScreen> createState() => _AccountAuthScreenState();
}

class _AccountAuthScreenState extends State<AccountAuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _codeController = TextEditingController();
  bool _isBusy = false;
  bool _passwordVisible = false;
  String? _errorMessage;
  _AuthMode _mode = _AuthMode.login;

  @override
  void initState() {
    super.initState();
    final account = widget.repository.currentAccount;
    if (account != null) {
      _emailController.text = account.email ?? '';
      if (!account.isAnonymous) _mode = _AuthMode.account;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  String _friendlyError(Object error) {
    final message = error is FormatException
        ? error.message.toString()
        : error.toString().replaceFirst('AuthException: ', '').trim();
    final normalized = message.toLowerCase();
    if (normalized.contains('invalid login credentials') ||
        normalized.contains('invalid email or password')) {
      return 'Email atau password salah. Periksa kembali lalu coba lagi.';
    }
    if (normalized.contains('email not confirmed') ||
        normalized.contains('email is not confirmed')) {
      return 'Email belum diverifikasi. Masukkan kode yang dikirim ke emailmu.';
    }
    if (normalized.contains('already registered') ||
        normalized.contains('already been registered') ||
        normalized.contains('user already exists')) {
      return 'Email ini sudah terdaftar. Silakan masuk dengan akunmu.';
    }
    if (normalized.contains('invalid email') ||
        normalized.contains('email address is invalid')) {
      return 'Format email belum benar. Periksa kembali alamat emailmu.';
    }
    if (normalized.contains('weak password') ||
        normalized.contains('password should be at least') ||
        normalized.contains('password is too short')) {
      return 'Password terlalu lemah. Gunakan minimal 8 karakter.';
    }
    if (normalized.contains('invalid otp') ||
        normalized.contains('invalid token') ||
        normalized.contains('token has expired') ||
        normalized.contains('otp expired')) {
      return 'Kode salah atau sudah kedaluwarsa. Periksa email atau kirim ulang kode.';
    }
    if (normalized.contains('too many requests') ||
        normalized.contains('rate limit')) {
      return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
    }
    if (error is AuthRepositoryUnavailable) {
      return 'Layanan akun belum tersedia. Coba lagi nanti.';
    }
    return 'Belum bisa memproses permintaan. Periksa koneksi lalu coba lagi.';
  }

  Future<void> _resendCode() async {
    final emailError = _emailValidationError();
    if (emailError != null) {
      setState(() => _errorMessage = emailError);
      return;
    }
    await _run(() => widget.repository.resendEmailCode(_emailController.text));
  }

  Future<void> _signOut() async {
    await _run(() async {
      await widget.repository.signOutToGuest();
      if (mounted) setState(() => _mode = _AuthMode.account);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.repository.isConfigured) {
      return Scaffold(
        backgroundColor: const Color(0xFFF9FAFB),
        appBar: AppBar(title: const Text('Akun Temansly')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Text(
              'Supabase belum dikonfigurasi. Akun dan kuota asisten belum tersedia.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return StreamBuilder<AuthAccount?>(
      stream: widget.repository.authChanges,
      initialData: widget.repository.currentAccount,
      builder: (context, snapshot) {
        final account = snapshot.data;
        return Scaffold(
          backgroundColor: const Color(0xFFF9FAFB),
          appBar: AppBar(
            title: const Text('Akun Temansly'),
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: Colors.black87,
          ),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (_mode == _AuthMode.account && account?.isAnonymous != false)
                _buildGuestActions()
              else if (_mode == _AuthMode.account)
                _buildSignedInActions(account!)
              else
                _buildForm(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGuestActions() {
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Simpan akun untuk mendapatkan 15 prompt asisten per hari.',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => setState(() => _mode = _AuthMode.register),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Buat akun email'),
          ),
          TextButton(
            onPressed: () => setState(() => _mode = _AuthMode.login),
            child: const Text('Sudah punya akun? Masuk'),
          ),
        ],
      ),
    );
  }

  Widget _buildSignedInActions(AuthAccount account) {
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!account.isEmailVerified) ...[
            const Text(
              'Verifikasi email untuk mengaktifkan 15 prompt per hari.',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => setState(() => _mode = _AuthMode.verifyEmail),
              child: const Text('Masukkan kode verifikasi'),
            ),
          ],
          OutlinedButton.icon(
            onPressed: _isBusy ? null : _signOut,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Keluar dari akun'),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    final title = switch (_mode) {
      _AuthMode.login => 'Masuk',
      _AuthMode.register => 'Buat akun',
      _AuthMode.verifyEmail => 'Verifikasi email',
      _AuthMode.forgotPassword => 'Lupa password',
      _AuthMode.resetPassword => 'Atur password baru',
      _AuthMode.account => 'Akun',
    };
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('account_email_field'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          if (_mode == _AuthMode.login || _mode == _AuthMode.register) ...[
            const SizedBox(height: 10),
            _passwordField(_passwordController, 'Password'),
          ],
          if (_mode == _AuthMode.register) ...[
            const SizedBox(height: 10),
            _passwordField(_confirmPasswordController, 'Ulangi password'),
          ],
          if (_mode == _AuthMode.verifyEmail ||
              _mode == _AuthMode.resetPassword) ...[
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('account_verification_code_field'),
              controller: _codeController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Kode dari email',
                helperText: 'Masukkan kode 6 digit yang dikirim ke emailmu.',
              ),
            ),
          ],
          if (_mode == _AuthMode.resetPassword) ...[
            const SizedBox(height: 10),
            _passwordField(_passwordController, 'Password baru'),
            const SizedBox(height: 10),
            _passwordField(_confirmPasswordController, 'Ulangi password baru'),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 10),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _isBusy ? null : _submit,
            child: _isBusy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_submitLabel),
          ),
          if (_mode == _AuthMode.verifyEmail) ...[
            TextButton(
              onPressed: _isBusy ? null : _resendCode,
              child: const Text('Kirim ulang kode'),
            ),
          ],
          if (_mode == _AuthMode.login) ...[
            TextButton(
              onPressed: () => setState(() => _mode = _AuthMode.forgotPassword),
              child: const Text('Lupa password?'),
            ),
            TextButton(
              onPressed: () => setState(() => _mode = _AuthMode.register),
              child: const Text('Buat akun baru'),
            ),
          ],
          if (_mode == _AuthMode.register ||
              _mode == _AuthMode.forgotPassword) ...[
            TextButton(
              onPressed: () => setState(() => _mode = _AuthMode.login),
              child: const Text('Kembali ke masuk'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _passwordField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      obscureText: !_passwordVisible,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          tooltip: _passwordVisible
              ? 'Sembunyikan password'
              : 'Tampilkan password',
          onPressed: () => setState(() => _passwordVisible = !_passwordVisible),
          icon: Icon(
            _passwordVisible ? Icons.visibility_off : Icons.visibility,
          ),
        ),
      ),
    );
  }

  String get _submitLabel => switch (_mode) {
    _AuthMode.login => 'Masuk',
    _AuthMode.register => 'Kirim kode verifikasi',
    _AuthMode.verifyEmail => 'Verifikasi email',
    _AuthMode.forgotPassword => 'Kirim kode reset',
    _AuthMode.resetPassword => 'Simpan password baru',
    _AuthMode.account => 'Lanjut',
  };

  String? _emailValidationError() {
    final email = _emailController.text.trim();
    if (email.isEmpty) return 'Masukkan email.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Format email belum benar. Periksa kembali alamat emailmu.';
    }
    return null;
  }

  String? _formValidationError() {
    final emailError = _emailValidationError();
    if (emailError != null) return emailError;

    switch (_mode) {
      case _AuthMode.login:
        if (_passwordController.text.isEmpty) return 'Masukkan password.';
        break;
      case _AuthMode.register:
        if (_passwordController.text.length < 8) {
          return 'Password harus terdiri dari minimal 8 karakter.';
        }
        if (_passwordController.text != _confirmPasswordController.text) {
          return 'Ulangi password dengan benar.';
        }
        break;
      case _AuthMode.verifyEmail:
      case _AuthMode.resetPassword:
        if (!RegExp(r'^\d{6}$').hasMatch(_codeController.text.trim())) {
          return 'Masukkan kode verifikasi 6 digit dari email.';
        }
        if (_mode == _AuthMode.resetPassword) {
          if (_passwordController.text.length < 8) {
            return 'Password baru harus terdiri dari minimal 8 karakter.';
          }
          if (_passwordController.text != _confirmPasswordController.text) {
            return 'Ulangi password baru dengan benar.';
          }
        }
        break;
      case _AuthMode.forgotPassword:
      case _AuthMode.account:
        break;
    }
    return null;
  }

  Future<void> _submit() async {
    final validationError = _formValidationError();
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      switch (_mode) {
        case _AuthMode.login:
          await widget.repository.signInWithEmail(
            email: _emailController.text,
            password: _passwordController.text,
          );
          if (mounted) setState(() => _mode = _AuthMode.account);
          break;
        case _AuthMode.register:
          await _register();
          break;
        case _AuthMode.verifyEmail:
          await widget.repository.verifyEmailCode(
            email: _emailController.text,
            code: _codeController.text,
          );
          if (mounted) setState(() => _mode = _AuthMode.account);
          break;
        case _AuthMode.forgotPassword:
          await widget.repository.requestPasswordReset(_emailController.text);
          if (mounted) setState(() => _mode = _AuthMode.resetPassword);
          break;
        case _AuthMode.resetPassword:
          await widget.repository.completePasswordReset(
            email: _emailController.text,
            code: _codeController.text,
            newPassword: _passwordController.text,
          );
          if (mounted) setState(() => _mode = _AuthMode.account);
          break;
        case _AuthMode.account:
          break;
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _register() async {
    final password = _passwordController.text;
    if (password.length < 8 || password != _confirmPasswordController.text) {
      throw const FormatException(
        'Password minimal 8 karakter dan harus cocok.',
      );
    }
    await widget.repository.startEmailRegistration(
      email: _emailController.text,
      password: password,
    );
    if (mounted) setState(() => _mode = _AuthMode.verifyEmail);
  }

  Widget _panel(Widget child) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.grey.shade200),
    ),
    child: child,
  );
}
