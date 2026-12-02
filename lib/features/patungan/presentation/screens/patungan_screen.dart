import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../../transaction/presentation/widgets/add_transaction_bottom_sheet.dart';

class _PatunganMember {
  String name;
  bool isSelf;
  bool isPaid;

  _PatunganMember({
    required this.name,
    this.isSelf = false,
    this.isPaid = false,
  });
}

class PatunganScreen extends StatefulWidget {
  const PatunganScreen({super.key});

  @override
  State<PatunganScreen> createState() => _PatunganScreenState();
}

class _PatunganScreenState extends State<PatunganScreen> {
  final _titleController = TextEditingController();
  final _billController = TextEditingController();
  final _extraFeeController = TextEditingController();

  final List<_PatunganMember> _members = [
    _PatunganMember(name: 'Kamu', isSelf: true, isPaid: true),
    _PatunganMember(name: 'Teman 1', isPaid: false),
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _billController.dispose();
    _extraFeeController.dispose();
    super.dispose();
  }

  double get _baseBill =>
      double.tryParse(_billController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0.0;

  double get _extraFee =>
      double.tryParse(_extraFeeController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0.0;

  double get _grandTotal => _baseBill + _extraFee;

  double get _perPerson =>
      _members.isEmpty ? 0.0 : (_grandTotal / _members.length);

  int get _paidCount => _members.where((m) => m.isPaid).length;

  void _addMember() {
    if (_members.length >= 20) return;
    HapticFeedback.lightImpact();
    setState(() {
      _members.add(_PatunganMember(name: 'Teman ${_members.length}'));
    });
  }

  void _removeMember(int index) {
    if (_members.length <= 2 || _members[index].isSelf) return;
    HapticFeedback.lightImpact();
    setState(() {
      _members.removeAt(index);
    });
  }

  void _togglePaid(int index) {
    HapticFeedback.lightImpact();
    setState(() {
      _members[index].isPaid = !_members[index].isPaid;
    });
  }

  void _renameMember(int index) {
    final nameCtrl = TextEditingController(text: _members[index].name);
    SmoothModal.showSmoothDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Ubah Nama Anggota',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: 'Masukkan nama...',
            filled: true,
            fillColor: AppColors.surfaceVariant,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Batal', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final nextName = nameCtrl.text.trim();
              if (nextName.isNotEmpty) {
                setState(() => _members[index].name = nextName);
              }
              Navigator.of(dialogCtx).pop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _copySummary() async {
    if (_grandTotal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan nominal tagihan terlebih dahulu')),
      );
      return;
    }

    final title = _titleController.text.trim().isEmpty
        ? 'Patungan +UangMu'
        : _titleController.text.trim();
    final buffer = StringBuffer()
      ..writeln('*$title*')
      ..writeln('Total Tagihan: ${CurrencyFormatter.format(_grandTotal)}')
      ..writeln('Dibagi ${_members.length} orang: ${CurrencyFormatter.format(_perPerson)}/orang')
      ..writeln('')
      ..writeln('Daftar Patungan:');
    for (final m in _members) {
      final status = m.isPaid ? 'Lunas' : 'Belum Bayar';
      buffer.writeln('- ${m.name}: ${CurrencyFormatter.format(_perPerson)} ($status)');
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    if (!mounted) return;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ringkasan patungan disalin ke clipboard!'),
        backgroundColor: AppColors.success,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _recordMyShare() {
    if (_perPerson <= 0) return;
    HapticFeedback.mediumImpact();
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTransactionBottomSheet(
        initialAmount: _perPerson.roundToDouble(),
      ),
    );
  }

  Widget _buildAmountInput({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    ValueKey<String>? fieldKey,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: 'Rp ',
            prefixStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
            prefixIcon: Icon(icon, size: 20, color: AppColors.primary),
            filled: true,
            fillColor: AppColors.surfaceVariant,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Patungan / Split Bill',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Summary Hero Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.28),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Patungan per Orang',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.88),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$_paidCount/${_members.length} Lunas',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            CurrencyFormatter.format(_perPerson),
                            key: const ValueKey('patungan_per_person_text'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Total ${CurrencyFormatter.format(_grandTotal)} dibagi ${_members.length} orang',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Bill Input Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.025),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Detail Tagihan',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: 'Judul (mis. Makan Siang Bareng)',
                            prefixIcon: const Icon(Icons.receipt_long_rounded, size: 20, color: AppColors.primary),
                            filled: true,
                            fillColor: AppColors.surfaceVariant,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildAmountInput(
                          fieldKey: const ValueKey('patungan_bill_input'),
                          controller: _billController,
                          label: 'Total Tagihan',
                          hint: '100000',
                          icon: Icons.payments_outlined,
                        ),
                        const SizedBox(height: 12),
                        _buildAmountInput(
                          fieldKey: const ValueKey('patungan_extra_input'),
                          controller: _extraFeeController,
                          label: 'Pajak / Ongkir / Biaya Lain (Opsional)',
                          hint: '0',
                          icon: Icons.local_shipping_outlined,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Member List Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Anggota Patungan (${_members.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('patungan_add_member_button'),
                        onPressed: _addMember,
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                        label: const Text('Tambah Orang', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Member List Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < _members.length; i++) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 19,
                                  backgroundColor: _members[i].isSelf
                                      ? AppColors.primaryLight
                                      : AppColors.surfaceVariant,
                                  child: Icon(
                                    Icons.person_rounded,
                                    size: 20,
                                    color: _members[i].isSelf
                                        ? AppColors.primaryDark
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _renameMember(i),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                _members[i].name,
                                                style: const TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textPrimary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.edit_outlined,
                                              size: 13,
                                              color: AppColors.textMuted,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          CurrencyFormatter.format(_perPerson),
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _togglePaid(i),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _members[i].isPaid
                                          ? AppColors.successLight
                                          : AppColors.warningLight,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _members[i].isPaid ? 'Lunas' : 'Belum',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: _members[i].isPaid
                                            ? AppColors.success
                                            : const Color(0xFFB45309),
                                      ),
                                    ),
                                  ),
                                ),
                                if (!_members[i].isSelf && _members.length > 2) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    onPressed: () => _removeMember(i),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.textMuted,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (i < _members.length - 1)
                            Divider(
                              height: 1,
                              indent: 64,
                              endIndent: 14,
                              color: AppColors.border.withValues(alpha: 0.6),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Action Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(context).padding.bottom + 14,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
              ),
            ),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _copySummary,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Salin', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _perPerson > 0 ? _recordMyShare : null,
                    icon: const Icon(Icons.add_task_rounded, size: 20),
                    label: const Text(
                      'Catat Bagian Saya',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
