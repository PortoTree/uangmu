import 'package:flutter/material.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsScreen extends StatefulWidget {
  final SettingsRepository settingsRepository;

  const SettingsScreen({
    super.key,
    required this.settingsRepository,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyController = TextEditingController();
  bool _isByokEnabled = true;
  bool _isLoading = true;
  bool _isObscured = true;
  bool _hasSavedKey = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final apiKey = await widget.settingsRepository.getGeminiApiKey();
    final byok = await widget.settingsRepository.isByokEnabled();

    if (mounted) {
      setState(() {
        _isByokEnabled = byok;
        if (apiKey != null && apiKey.isNotEmpty) {
          _keyController.text = apiKey;
          _hasSavedKey = true;
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _saveKey() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('API Key tidak boleh kosong')),
      );
      return;
    }

    await widget.settingsRepository.saveGeminiApiKey(key);
    await widget.settingsRepository.setByokEnabled(_isByokEnabled);

    if (mounted) {
      setState(() => _hasSavedKey = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gemini API Key berhasil disimpan dengan aman!'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
    }
  }

  Future<void> _clearKey() async {
    await widget.settingsRepository.clearGeminiApiKey();
    if (mounted) {
      setState(() {
        _keyController.clear();
        _hasSavedKey = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gemini API Key telah dihapus')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Pengaturan Voice AI'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black87,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // BYOK Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.key_rounded,
                                color: theme.colorScheme.primary,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Gemini API Key (BYOK)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Gunakan kunci API sendiri (Gratis)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _isByokEnabled,
                              activeThumbColor: theme.colorScheme.primary,
                              onChanged: (val) {
                                setState(() => _isByokEnabled = val);
                                widget.settingsRepository.setByokEnabled(val);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1),
                        const SizedBox(height: 16),
                        const Text(
                          'Masukkan Gemini API Key pribadi kamu dari Google AI Studio. Kunci disimpan terenkripsi di perangkat kamu (Secure Storage).',
                          style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.4),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _keyController,
                          obscureText: _isObscured,
                          decoration: InputDecoration(
                            hintText: 'AIzaSy...',
                            filled: true,
                            fillColor: const Color(0xFFF3F4F6),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            prefixIcon: const Icon(Icons.vpn_key_outlined, size: 20),
                            suffixIcon: IconButton(
                              icon: Icon(_isObscured ? Icons.visibility_off : Icons.visibility, size: 20),
                              onPressed: () => setState(() => _isObscured = !_isObscured),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _saveKey,
                                icon: const Icon(Icons.save_rounded, size: 18),
                                label: const Text('Simpan Kunci AI'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.colorScheme.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            if (_hasSavedKey) ...[
                              const SizedBox(width: 10),
                              IconButton(
                                onPressed: _clearKey,
                                icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                                tooltip: 'Hapus Kunci',
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Info Cara Mendapatkan API Key
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: Color(0xFF2563EB), size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Cara Mendapatkan Kunci Gemini Gratis:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E40AF),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '1. Buka aistudio.google.com di browser laptop/HP kamu.\n'
                          '2. Login dengan akun Google kamu.\n'
                          '3. Klik tombol "Get API key" -> "Create API key".\n'
                          '4. Salin kunci dan tempelkan pada kolom di atas.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF1E3A8A), height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
