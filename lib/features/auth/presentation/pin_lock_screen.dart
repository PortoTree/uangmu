import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../data/pin_lock_storage.dart';

class PinLockScreen extends StatefulWidget {
  final bool isSetupMode;
  final PinLockStorage storage;
  final VoidCallback onUnlocked;

  const PinLockScreen({
    super.key,
    required this.isSetupMode,
    required this.onUnlocked,
    this.storage = const PinLockStorage(),
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  static const _securityChannel = MethodChannel('com.uangmu.uangmu/security');

  String _enteredPin = '';
  String? _firstPin;
  bool _isConfirming = false;
  bool _isSettingQuestion = false;
  String? _errorMessage;

  final _questionController = TextEditingController(
    text: 'Apa nama hewan peliharaan pertama kamu?',
  );
  final _answerController = TextEditingController();

  @override
  void dispose() {
    _questionController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  void _onDigitTap(String digit) {
    if (_enteredPin.length >= 6) return;
    HapticFeedback.lightImpact();
    setState(() {
      _errorMessage = null;
      _enteredPin += digit;
    });

    if (_enteredPin.length == 6) {
      _handlePinComplete();
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _errorMessage = null;
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  Future<void> _handlePinComplete() async {
    if (widget.isSetupMode) {
      if (!_isConfirming) {
        setState(() {
          _firstPin = _enteredPin;
          _enteredPin = '';
          _isConfirming = true;
        });
      } else {
        if (_enteredPin == _firstPin) {
          setState(() {
            _isSettingQuestion = true;
          });
        } else {
          HapticFeedback.heavyImpact();
          setState(() {
            _enteredPin = '';
            _firstPin = null;
            _isConfirming = false;
            _errorMessage = 'PIN tidak cocok. Silakan ulangi dari awal.';
          });
        }
      }
      return;
    }

    final ok = await widget.storage.verifyPin(_enteredPin);
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _enteredPin = '';
        _errorMessage = 'PIN salah. Coba lagi.';
      });
    }
  }

  Future<void> _savePinAndFinish({bool skipQuestion = false}) async {
    final pin = _firstPin;
    if (pin == null || pin.length != 6) return;
    await widget.storage.savePin(
      pin,
      question: skipQuestion ? null : _questionController.text,
      answer: skipQuestion ? null : _answerController.text,
    );
    if (mounted) widget.onUnlocked();
  }

  Future<void> _authenticateWithDevice() async {
    try {
      final ok = await _securityChannel.invokeMethod<bool>('authenticateDevice');
      if (ok == true && mounted) {
        await widget.storage.clearPin();
        widget.onUnlocked();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kunci layar / biometrik perangkat tidak tersedia.'),
          ),
        );
      }
    }
  }

  Future<void> _showForgotPinSheet() async {
    final question = await widget.storage.getSecurityQuestion();
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Lupa PIN?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Pilih cara untuk memulihkan akses ke +UangMu:',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE0F2FE),
                  child: Icon(Icons.fingerprint_rounded, color: AppColors.primary),
                ),
                title: const Text('Verifikasi Sidik Jari / Kunci Layar HP'),
                subtitle: const Text('Reset PIN menggunakan keamanan perangkat'),
                onTap: () {
                  Navigator.pop(ctx);
                  _authenticateWithDevice();
                },
              ),
              if (question != null)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEDE9FE),
                    child: Icon(Icons.help_outline_rounded, color: Color(0xFF7C3AED)),
                  ),
                  title: const Text('Jawab Pertanyaan Keamanan'),
                  subtitle: Text(question, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showSecurityQuestionDialog(question);
                  },
                ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFEE2E2),
                  child: Icon(Icons.delete_forever_rounded, color: Color(0xFFEF4444)),
                ),
                title: const Text('Reset PIN'),
                subtitle: const Text('Hapus PIN saat ini dan buat baru'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await widget.storage.clearPin();
                  if (mounted) widget.onUnlocked();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSecurityQuestionDialog(String question) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pertanyaan Keamanan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'Masukkan jawaban kamu',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final valid =
                  await widget.storage.verifySecurityAnswer(controller.text);
              if (ctx.mounted) Navigator.pop(ctx, valid);
            },
            child: const Text('Verifikasi'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (ok == true && mounted) {
      await widget.storage.clearPin();
      widget.onUnlocked();
    } else if (ok == false && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jawaban keamanan salah.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isSettingQuestion) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _savePinAndFinish(skipQuestion: true),
                    child: const Text('Lewati'),
                  ),
                ),
                const SizedBox(height: 16),
                const Icon(
                  Icons.shield_outlined,
                  size: 48,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pertanyaan Keamanan',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Digunakan untuk memulihkan akses jika suatu saat kamu lupa PIN.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _questionController,
                  decoration: InputDecoration(
                    labelText: 'Pertanyaan',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _answerController,
                  decoration: InputDecoration(
                    labelText: 'Jawaban Rahasia',
                    hintText: 'Contoh: Milo',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: () => _savePinAndFinish(skipQuestion: false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Simpan PIN & Masuk',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final title = widget.isSetupMode
        ? (_isConfirming ? 'Konfirmasi PIN' : 'Buat PIN Keamanan')
        : 'Masukkan PIN';
    final subtitle = widget.isSetupMode
        ? (_isConfirming
            ? 'Masukkan ulang 6 digit PIN kamu'
            : 'Lindungi data keuanganmu dengan 6 digit PIN')
        : 'Masukkan 6 digit PIN untuk membuka +UangMu';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (widget.isSetupMode)
                    TextButton(
                      onPressed: widget.onUnlocked,
                      child: const Text(
                        'Lewati',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 40),
                ],
              ),
            ),
            const Spacer(flex: 1),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_rounded,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(6, (i) {
                final filled = i < _enteredPin.length;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: filled ? 16 : 14,
                  height: filled ? 16 : 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _errorMessage != null
                        ? const Color(0xFFEF4444)
                        : (filled ? AppColors.primary : const Color(0xFFE2E8F0)),
                  ),
                );
              }),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 20,
              child: _errorMessage != null
                  ? Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: Color(0xFFEF4444),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : null,
            ),
            const Spacer(flex: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Column(
                children: [
                  _buildKeyRow(['1', '2', '3']),
                  const SizedBox(height: 14),
                  _buildKeyRow(['4', '5', '6']),
                  const SizedBox(height: 14),
                  _buildKeyRow(['7', '8', '9']),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildActionKey(
                        icon: widget.isSetupMode
                            ? null
                            : Icons.fingerprint_rounded,
                        onTap: widget.isSetupMode ? null : _authenticateWithDevice,
                      ),
                      _buildDigitKey('0'),
                      _buildActionKey(
                        icon: Icons.backspace_outlined,
                        onTap: _onBackspace,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!widget.isSetupMode)
              TextButton(
                onPressed: _showForgotPinSheet,
                child: const Text(
                  'Lupa PIN?',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              )
            else
              const SizedBox(height: 40),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildKeyRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map(_buildDigitKey).toList(),
    );
  }

  Widget _buildDigitKey(String digit) {
    return Material(
      color: const Color(0xFFF8FAFC),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => _onDigitTap(digit),
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Text(
              digit,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionKey({IconData? icon, VoidCallback? onTap}) {
    if (icon == null) {
      return const SizedBox(width: 68, height: 68);
    }
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          height: 68,
          child: Center(
            child: Icon(
              icon,
              size: 26,
              color: const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
