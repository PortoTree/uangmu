import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_state.dart';
import '../bloc/transaction_bloc.dart';
import '../bloc/transaction_event.dart';
import '../bloc/transaction_state.dart';

class AddTransactionBottomSheet extends StatefulWidget {
  const AddTransactionBottomSheet({super.key});

  @override
  State<AddTransactionBottomSheet> createState() => _AddTransactionBottomSheetState();
}

class _AddTransactionBottomSheetState extends State<AddTransactionBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();

  String _type = 'expense'; // 'expense' or 'income'
  String? _selectedWalletId;
  String? _selectedCategoryId;
  final DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Load categories for initial type
    context.read<TransactionBloc>().add(LoadCategoriesEvent(type: _type));
  }

  @override
  void dispose() {
    _amountController.dispose();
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

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      if (_selectedWalletId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Silakan pilih dompet terlebih dahulu')),
        );
        return;
      }

      final amountText = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final amount = double.tryParse(amountText) ?? 0.0;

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
  }

  @override
  Widget build(BuildContext context) {

    return BlocBuilder<WalletBloc, WalletState>(
      builder: (context, walletState) {
        // Auto-select default wallet if not selected
        if (_selectedWalletId == null && walletState.wallets.isNotEmpty) {
          _selectedWalletId = walletState.defaultWallet?.id ?? walletState.wallets.first.id;
        }

        return BlocBuilder<TransactionBloc, TransactionState>(
          builder: (context, txState) {
            final isExpense = _type == 'expense';
            final activeColor = isExpense ? const Color(0xFFEF4444) : const Color(0xFF10B981);

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header & Close
                      Row(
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
                      const SizedBox(height: 12),

                      // Income / Expense Segmented Buttons
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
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
                                      Icon(Icons.arrow_upward_rounded, size: 16, color: isExpense ? const Color(0xFFEF4444) : Colors.grey),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Pengeluaran',
                                        style: TextStyle(
                                          fontWeight: isExpense ? FontWeight.bold : FontWeight.w600,
                                          color: isExpense ? const Color(0xFFEF4444) : Colors.grey.shade600,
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
                                      Icon(Icons.arrow_downward_rounded, size: 16, color: !isExpense ? const Color(0xFF10B981) : Colors.grey),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Pemasukan',
                                        style: TextStyle(
                                          fontWeight: !isExpense ? FontWeight.bold : FontWeight.w600,
                                          color: !isExpense ? const Color(0xFF10B981) : Colors.grey.shade600,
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

                      const SizedBox(height: 18),

                      // Nominal Input
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        autofocus: true,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: activeColor,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Nominal',
                          prefixText: 'Rp ',
                          prefixStyle: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: activeColor,
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: activeColor, width: 2),
                          ),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Nominal wajib diisi';
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Wallet Selector
                      DropdownButtonFormField<String>(
                        initialValue: _selectedWalletId,
                        decoration: InputDecoration(
                          labelText: 'Pilih Sumber Dana (Dompet)',
                          prefixIcon: const Icon(Icons.account_balance_wallet_rounded),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        items: walletState.wallets.map((wallet) {
                          return DropdownMenuItem<String>(
                            value: wallet.id,
                            child: Row(
                              children: [
                                Text(wallet.name),
                                if (wallet.isDefault) ...[
                                  const SizedBox(width: 8),
                                  const Text('(Utama)', style: TextStyle(color: Colors.grey, fontSize: 11)),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedWalletId = val),
                      ),

                      const SizedBox(height: 16),

                      // Category Selector Chips
                      const Text(
                        'Pilih Kategori',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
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
                                color: isSelected ? activeColor : Colors.black87,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                              side: BorderSide(
                                color: isSelected ? activeColor : Colors.grey.shade300,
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

                      const SizedBox(height: 16),

                      // Notes Input
                      TextFormField(
                        controller: _notesController,
                        decoration: InputDecoration(
                          labelText: 'Catatan (Opsional)',
                          hintText: 'Cth: Makan siang pecel lele, bensin',
                          prefixIcon: const Icon(Icons.edit_note_rounded),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: activeColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            isExpense ? 'Simpan Pengeluaran' : 'Simpan Pemasukan',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
