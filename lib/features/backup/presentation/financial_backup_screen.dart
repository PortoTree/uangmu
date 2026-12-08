import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/features/backup/data/financial_backup_codec.dart';
import 'package:uangmu/features/backup/data/financial_backup_service.dart';

class FinancialBackupScreen extends StatefulWidget {
  final FinancialBackupService backupService;

  const FinancialBackupScreen({
    super.key,
    required this.backupService,
  });

  @override
  State<FinancialBackupScreen> createState() => _FinancialBackupScreenState();
}

class _FinancialBackupScreenState extends State<FinancialBackupScreen> {
  bool _isBusy = false;

  Future<String?> _askPassword({required bool confirm}) async {
    final passwordController = TextEditingController();
    final confirmationController = TextEditingController();
    String? errorText;
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(confirm ? 'Buat password backup' : 'Password backup'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                if (confirm) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmationController,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Ulangi password'),
                  ),
                ],
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () {
                  final password = passwordController.text;
                  if (password.length < 8) {
                    setDialogState(() => errorText = 'Password minimal 8 karakter.');
                    return;
                  }
                  if (confirm && password != confirmationController.text) {
                    setDialogState(() => errorText = 'Password belum sama.');
                    return;
                  }
                  Navigator.pop(dialogContext, password);
                },
                child: const Text('Lanjut'),
              ),
            ],
          ),
        ),
      );
    } finally {
      passwordController.dispose();
      confirmationController.dispose();
    }
  }

  Future<void> _exportBackup() async {
    final password = await _askPassword(confirm: true);
    if (password == null || !mounted) return;
    setState(() => _isBusy = true);
    try {
      final bytes = await widget.backupService.createArchive(password: password);
      final date = DateTime.now();
      final fileName =
          'temansly-backup-${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}.tmbak';
      final savedUri = await FilePicker.saveFile(
        fileName: fileName,
        dialogTitle: 'Simpan backup Temansly',
        mimeType: 'application/vnd.temansly.backup',
        allowedExtensions: const ['tmbak'],
        bytes: bytes,
      );
      if (savedUri == null || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup terenkripsi berhasil disimpan.')),
      );
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importBackup() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Pilih backup Temansly',
      type: FileType.custom,
      allowedExtensions: const ['tmbak'],
    );
    if (picked == null || !mounted) return;
    if (picked.extension?.toLowerCase() != 'tmbak') {
      _showError(const BackupFormatException('Pilih file backup .tmbak.'));
      return;
    }
    final length = await picked.length();
    if (length == null || length > FinancialBackupCodec.maxArchiveBytes) {
      _showError(const BackupFormatException('Ukuran file backup tidak valid.'));
      return;
    }

    final password = await _askPassword(confirm: false);
    if (password == null || !mounted) return;
    try {
      final bytes = await picked.readAsBytes();
      final preview = await widget.backupService.previewArchive(
        bytes,
        password: password,
      );
      if (!mounted) return;
      final shouldRestore = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Pratinjau pemulihan'),
          content: Text(
            'Backup berisi ${preview.wallets} dompet, ${preview.categories} kategori, '
            '${preview.categoryRules} aturan kategori, ${preview.transactions} transaksi, '
            'dan ${preview.reminders} reminder. Data yang memiliki ID sama akan dilewati; '
            'data lokal tidak akan dihapus atau ditimpa.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Gabungkan backup'),
            ),
          ],
        ),
      );
      if (shouldRestore != true || !mounted) return;
      setState(() => _isBusy = true);
      final result = await widget.backupService.restoreArchive(
        bytes,
        password: password,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Backup dipulihkan'),
          content: Text(
            'Dompet ${result.walletsAdded}, kategori ${result.categoriesAdded}, '
            'aturan ${result.categoryRulesAdded}, transaksi ${result.transactionsAdded}, '
            'reminder ${result.remindersAdded} ditambahkan. '
            '${result.duplicatesSkipped} duplikat dilewati. '
            '${result.invalidReferencesSkipped} record dengan referensi tidak valid dilewati.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Selesai'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Backup Data'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.black87,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Data finansial', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 8),
                Text(
                  'File mencakup dompet dan saldo, transaksi, kategori, aturan kategori, serta reminder. Riwayat chat dan instruksi asisten tidak ikut diekspor.',
                  style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
                ),
                SizedBox(height: 8),
                Text(
                  'Simpan file dan password di tempat aman. Tanpa password, backup tidak dapat dipulihkan.',
                  style: TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF9A3412)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _isBusy ? null : _exportBackup,
            icon: _isBusy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.file_download_outlined),
            label: const Text('Ekspor backup terenkripsi'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _isBusy ? null : _importBackup,
            icon: const Icon(Icons.file_upload_outlined),
            label: const Text('Impor dan gabungkan backup'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          ),
        ],
      ),
    );
  }
}
