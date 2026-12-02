import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/core/widgets/custom_numeric_keypad.dart';
import '../../domain/models/wallet_brand.dart';
import '../bloc/wallet_bloc.dart';
import '../bloc/wallet_event.dart';

class AddWalletBottomSheet extends StatefulWidget {
  const AddWalletBottomSheet({super.key});

  @override
  State<AddWalletBottomSheet> createState() => _AddWalletBottomSheetState();
}

class _AddWalletBottomSheetState extends State<AddWalletBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _targetController = TextEditingController();

  String _selectedType = 'cash';
  WalletBrand? _selectedBrand;
  bool _isDefault = false;
  String _balanceRaw = '0';
  bool _showKeypad = false;

  bool get _usesBrandDropdown =>
      _selectedType == 'bank' || _selectedType == 'ewallet';

  final List<Map<String, dynamic>> _walletTypes = [
    {'type': 'cash', 'label': 'Tunai', 'icon': Icons.account_balance_wallet_rounded},
    {'type': 'bank', 'label': 'Bank', 'icon': Icons.account_balance_rounded},
    {'type': 'ewallet', 'label': 'E-Wallet', 'icon': Icons.phone_android_rounded},
    {'type': 'savings', 'label': 'Tabungan', 'icon': Icons.savings_rounded},
    {'type': 'investment', 'label': 'Investasi', 'icon': Icons.trending_up_rounded},
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  void _onDigitPressed(String digit) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_balanceRaw == '0' && digit != '000') {
        _balanceRaw = digit;
      } else if (_balanceRaw != '0') {
        if (_balanceRaw.length < 11) {
          _balanceRaw += digit;
        }
      }
    });
  }

  void _onBackspacePressed() {
    HapticFeedback.lightImpact();
    setState(() {
      if (_balanceRaw.length > 1) {
        _balanceRaw = _balanceRaw.substring(0, _balanceRaw.length - 1);
      } else {
        _balanceRaw = '0';
      }
    });
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final name = _usesBrandDropdown
          ? (_selectedBrand?.displayName ?? '')
          : _nameController.text.trim();
      final balance = double.tryParse(_balanceRaw) ?? 0.0;
      final cleanTargetText = _targetController.text
          .replaceAll('.', '')
          .replaceAll(',', '.')
          .trim();
      final targetAmount = _selectedType == 'savings'
          ? double.tryParse(cleanTargetText)
          : null;

      context.read<WalletBloc>().add(
            CreateWalletEvent(
              name: name,
              type: _selectedType,
              initialBalance: balance,
              targetAmount: targetAmount,
              isDefault: _isDefault,
            ),
          );

      Navigator.of(context).pop();
    }
  }

  InputDecoration _buildFieldDecoration({
    required String labelText,
    String? hintText,
    required IconData prefixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      filled: true,
      fillColor: AppColors.surfaceVariant,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      prefixIcon: Icon(prefixIcon, color: AppColors.primary),
    );
  }

  Widget _buildBrandDropdown() {
    final brands = WalletBrandCatalog.forType(_selectedType);
    final isBank = _selectedType == 'bank';
    final label = isBank ? 'Pilih Bank' : 'Pilih E-Wallet';

    return DropdownButtonFormField<WalletBrand>(
      key: ValueKey('brand_dropdown_$_selectedType'),
      initialValue: _selectedBrand,
      isExpanded: true,
      decoration: _buildFieldDecoration(
        labelText: label,
        prefixIcon: isBank ? Icons.account_balance_rounded : Icons.phone_android_rounded,
      ),
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textSecondary),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(16),
      items: brands.map((brand) {
        return DropdownMenuItem<WalletBrand>(
          value: brand,
          child: Row(
            children: [
              Container(
                width: 48,
                height: 26,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border),
                ),
                child: Image.asset(
                  brand.logoAsset,
                  fit: BoxFit.contain,
                  cacheWidth: 160,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                brand.displayName,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
      onChanged: (brand) {
        setState(() => _selectedBrand = brand);
      },
      validator: (val) {
        if (val == null) {
          return isBank ? 'Pilih bank terlebih dahulu' : 'Pilih e-wallet terlebih dahulu';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final double currentBalance = double.tryParse(_balanceRaw) ?? 0.0;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle bar
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Tambah Dompet / E-Wallet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tipe Dompet Selector
                    const Text(
                      'Tipe Dompet',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 42,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _walletTypes.length,
                        separatorBuilder: (context, index) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final item = _walletTypes[index];
                          final isSelected = _selectedType == item['type'];

                          return ChoiceChip(
                            avatar: Icon(
                              item['icon'] as IconData,
                              size: 16,
                              color: isSelected ? Colors.white : AppColors.primaryDark,
                            ),
                            label: Text(item['label'] as String),
                            selected: isSelected,
                            selectedColor: AppColors.primary,
                            backgroundColor: AppColors.surfaceVariant,
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : AppColors.textPrimary,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 13,
                            ),
                            side: BorderSide(
                              color: isSelected ? AppColors.primary : AppColors.border,
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _selectedType = item['type'] as String;
                                  _selectedBrand = null;
                                });
                              }
                            },
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Brand Dropdown for Bank & E-Wallet, or Text Field for other types
                    if (_usesBrandDropdown)
                      _buildBrandDropdown()
                    else
                      TextFormField(
                        controller: _nameController,
                        decoration: _buildFieldDecoration(
                          labelText: 'Nama Dompet / Akun',
                          hintText: 'Contoh: Dompet Harian, Tabungan Nikah',
                          prefixIcon: Icons.account_balance_wallet_outlined,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Nama dompet wajib diisi';
                          }
                          return null;
                        },
                      ),

                    if (_selectedType == 'savings') ...[
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _targetController,
                        keyboardType: TextInputType.number,
                        decoration: _buildFieldDecoration(
                          labelText: 'Target Tabungan (Opsional)',
                          hintText: 'Contoh: 10.000.000',
                          prefixIcon: Icons.track_changes_rounded,
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Saldo Awal Display (Interactive Custom Keypad)
                    const Text(
                      'Saldo Awal (Opsional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        setState(() => _showKeypad = !_showKeypad);
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: _showKeypad
                              ? AppColors.primaryLight.withValues(alpha: 0.5)
                              : AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _showKeypad ? AppColors.primary : AppColors.border,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  CurrencyFormatter.format(currentBalance),
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  _showKeypad ? 'Ketuk untuk sembunyikan keypad' : 'Ketuk untuk isi saldo via keypad',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                            Icon(
                              _showKeypad ? Icons.keyboard_hide_rounded : Icons.dialpad_rounded,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // In-App Keypad for Saldo Awal
                    if (_showKeypad) ...[
                      const SizedBox(height: 12),
                      CustomNumericKeypad(
                        onKeyPressed: _onDigitPressed,
                        onBackspace: _onBackspacePressed,
                        showSubmitButton: false,
                      ),
                    ],

                    const SizedBox(height: 14),

                    // Switch Dompet Utama
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: SwitchListTile.adaptive(
                        activeTrackColor: AppColors.primary,
                        activeThumbColor: Colors.white,
                        title: const Text(
                          'Jadikan sebagai Dompet Utama',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        subtitle: const Text(
                          'Transaksi default otomatis memakai dompet ini',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                        value: _isDefault,
                        onChanged: (val) => setState(() => _isDefault = val),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Simpan Dompet',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
