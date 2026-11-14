import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/custom_numeric_keypad.dart';
import '../../../wallet/presentation/bloc/wallet_bloc.dart';
import '../../../wallet/presentation/bloc/wallet_state.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../bloc/transaction_state.dart';

class AddTransactionBottomSheet extends StatefulWidget {
  final double? initialAmount;

  const AddTransactionBottomSheet({super.key, this.initialAmount});

  @override
  State<AddTransactionBottomSheet> createState() => _AddTransactionBottomSheetState();
}

class _AddTransactionBottomSheetState extends State<AddTransactionBottomSheet> {
  final _notesController = TextEditingController();

  String _amountRaw = '0';
  String _type = 'expense'; // 'expense' or 'income'
  String? _selectedWalletId;
  String? _selectedCategoryId;
  final DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountRaw = widget.initialAmount!.toInt().toString();
    }
    context.read<TransactionBloc>().add(LoadCategoriesEvent(type: _type));
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _onTypeChanged(String newType) {
    setState(() {
      _type = newType;
      _selectedCategoryId = null;
    });
    context.read<TransactionBloc>().add(LoadCategoriesEvent(type: newType));
  }

  void _onDigitPressed(String digit) {
    setState(() {
      if (_amountRaw == '0' && digit != '000') {
        _amountRaw = digit;
      } else if (_amountRaw != '0') {
        if (_amountRaw.length < 11) {
          _amountRaw += digit;
        }
      }
    });
  }

  void _onBackspacePressed() {
    setState(() {
      if (_amountRaw.length > 1) {
        _amountRaw = _amountRaw.substring(0, _amountRaw.length - 1);
      } else {
        _amountRaw = '0';
      }
    });
  }

  void _submit() {
    if (_selectedWalletId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih dompet terlebih dahulu')),
      );
      return;
    }

    final amount = double.tryParse(_amountRaw) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal harus lebih dari 0')),
      );
      return;
    }

    context.read<TransactionBloc>().add(
          CreateTransactionEvent(
            walletId: _selectedWalletId!,
            categoryId: _selectedCategoryId,
            type: _type,
            amount: amount,
            notes: _notesController.text.trim(),
            transactionDate: _selectedDate,
          ),
        );

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final double currentAmount = double.tryParse(_amountRaw) ?? 0.0;
    final isExpense = _type == 'expense';
    final activeColor = isExpense ? AppColors.danger : AppColors.success;

    return BlocBuilder<WalletBloc, WalletState>(
      builder: (context, walletState) {
        if (_selectedWalletId == null && walletState.wallets.isNotEmpty) {
          _selectedWalletId = walletState.defaultWallet?.id ?? walletState.wallets.first.id;
        }

        return BlocBuilder<TransactionBloc, TransactionState>(
          builder: (context, txState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.92,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Catat Transaksi Manual',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),

                  // Scrollable form fields
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Income / Expense Switcher
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _onTypeChanged('expense'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      decoration: BoxDecoration(
                                        color: isExpense ? Colors.white : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: isExpense
                                            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)]
                                            : null,
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.arrow_upward_rounded,
                                            size: 16,
                                            color: isExpense ? AppColors.danger : Colors.grey,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Pengeluaran',
                                            style: TextStyle(
                                              fontWeight: isExpense ? FontWeight.bold : FontWeight.w600,
                                              color: isExpense ? AppColors.danger : Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _onTypeChanged('income'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      decoration: BoxDecoration(
                                        color: !isExpense ? Colors.white : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: !isExpense
                                            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)]
                                            : null,
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.arrow_downward_rounded,
                                            size: 16,
                                            color: !isExpense ? AppColors.success : Colors.grey,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Pemasukan',
                                            style: TextStyle(
                                              fontWeight: !isExpense ? FontWeight.bold : FontWeight.w600,
                                              color: !isExpense ? AppColors.success : Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Nominal Display Box (Custom Keypad Driven)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: activeColor.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: activeColor.withValues(alpha: 0.4), width: 1.5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Nominal (Rp)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: activeColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  CurrencyFormatter.format(currentAmount),
                                  style: TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: activeColor,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Wallet Selector
                          DropdownButtonFormField<String>(
                            initialValue: _selectedWalletId,
                            decoration: InputDecoration(
                              labelText: 'Pilih Sumber Dana (Dompet)',
                              prefixIcon: const Icon(Icons.account_balance_wallet_rounded),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            items: walletState.wallets.map((wallet) {
                              return DropdownMenuItem<String>(
                                value: wallet.id,
                                child: Text('${wallet.name} (${CurrencyFormatter.format(wallet.balance)})'),
                              );
                            }).toList(),
                            onChanged: (val) => setState(() => _selectedWalletId = val),
                          ),

                          const SizedBox(height: 12),

                          // Category Selector Chips
                          const Text(
                            'Pilih Kategori',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 38,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: txState.categories.length,
                              separatorBuilder: (context, index) => const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final cat = txState.categories[index];
                                final isSelected = _selectedCategoryId == cat.id;

                                return ChoiceChip(
                                  label: Text(cat.name),
                                  selected: isSelected,
                                  selectedColor: activeColor.withValues(alpha: 0.15),
                                  labelStyle: TextStyle(
                                    color: isSelected ? activeColor : AppColors.textPrimary,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 12,
                                  ),
                                  side: BorderSide(
                                    color: isSelected ? activeColor : AppColors.border,
                                  ),
                                  onSelected: (selected) {
                                    setState(() {
                                      _selectedCategoryId = selected ? cat.id : null;
                                    });
                                  },
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Notes Input
                          TextFormField(
                            controller: _notesController,
                            decoration: InputDecoration(
                              labelText: 'Catatan (Opsional)',
                              hintText: 'Cth: Makan siang pecel lele, bensin',
                              prefixIcon: const Icon(Icons.edit_note_rounded),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),

                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),

                  // In-App Custom Numeric Keypad
                  CustomNumericKeypad(
                    onKeyPressed: _onDigitPressed,
                    onBackspace: _onBackspacePressed,
                    onSubmit: _submit,
                    showSubmitButton: true,
                    submitText: isExpense ? 'Simpan Pengeluaran' : 'Simpan Pemasukan',
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
