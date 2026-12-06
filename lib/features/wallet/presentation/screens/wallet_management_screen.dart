import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/smooth_modal.dart';
import '../../domain/models/wallet_model.dart';
import '../bloc/wallet_bloc.dart';
import '../bloc/wallet_state.dart';
import '../widgets/add_wallet_bottom_sheet.dart';
import '../widgets/edit_wallet_bottom_sheet.dart';
import '../widgets/wallet_card_face.dart';
import '../bloc/wallet_event.dart';

class WalletManagementScreen extends StatelessWidget {
  const WalletManagementScreen({super.key});

  void _showAddWalletSheet(BuildContext context) {
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const AddWalletBottomSheet(),
    );
  }

  Future<void> _showWalletReorderSheet(
    BuildContext context,
    List<WalletModel> wallets,
  ) async {
    await SmoothModal.showSmoothBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _WalletReorderSheet(wallets: wallets),
    );
  }

  void _showEditWalletSheet(BuildContext context, WalletModel wallet) {
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => EditWalletBottomSheet(wallet: wallet),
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
          'Kelola Dompet',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: BlocBuilder<WalletBloc, WalletState>(
        builder: (context, state) {
          if (state.wallets.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 64,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Belum ada dompet terdaftar',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tambahkan dompet untuk mulai melacak keuangan',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () => _showAddWalletSheet(context),
                      icon: const Icon(Icons.add, color: Colors.white),
                      label: const Text(
                        'Tambah Dompet Pertama',
                        style: TextStyle(color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            itemCount: state.wallets.length,
            separatorBuilder: (context, index) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final wallet = state.wallets[index];

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _showEditWalletSheet(context, wallet);
                      },
                      child: SizedBox(
                        height: 185,
                        child: WalletCardFace(
                          wallet: wallet,
                          index: index,
                          showActiveCardShadow: true,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: const CircleBorder(),
                      child: IconButton(
                        key: ValueKey('move_wallet_${wallet.id}'),
                        tooltip: 'Atur urutan dompet',
                        onPressed: () =>
                            _showWalletReorderSheet(context, state.wallets),
                        icon: const Icon(
                          Icons.move_down_rounded,
                          color: AppColors.primaryDark,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddWalletSheet(context),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text(
          'Tambah Dompet',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _WalletReorderSheet extends StatefulWidget {
  final List<WalletModel> wallets;

  const _WalletReorderSheet({required this.wallets});

  @override
  State<_WalletReorderSheet> createState() => _WalletReorderSheetState();
}

class _WalletReorderSheetState extends State<_WalletReorderSheet> {
  late List<WalletModel> _items;
  final GlobalKey<AnimatedListState> _animatedListKey =
      GlobalKey<AnimatedListState>();

  @override
  void initState() {
    super.initState();
    final primary = widget.wallets.where((wallet) => wallet.isDefault).toList();
    final others = widget.wallets.where((wallet) => !wallet.isDefault).toList();
    _items = [...primary, ...others];
  }

  void _move(int index, int delta) {
    if (index == 0 && _items[index].isDefault) return;
    final next = index + delta;
    if (next <= 0 && _items[index].isDefault) return;
    if (next < 0 || next >= _items.length) return;
    if (_items[next].isDefault) return;
    final item = _items.removeAt(index);
    _animatedListKey.currentState?.removeItem(
      index,
      (context, animation) => _buildAnimatedWalletItem(item, animation),
      duration: const Duration(milliseconds: 260),
    );
    _items.insert(next, item);
    _animatedListKey.currentState?.insertItem(
      next,
      duration: const Duration(milliseconds: 260),
    );
    setState(() {});
  }

  Widget _buildWalletRow(WalletModel wallet, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              wallet.name,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (wallet.isDefault)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text(
                'UTAMA',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Naikkan',
            onPressed: wallet.isDefault ? null : () => _move(index, -1),
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
          ),
          IconButton(
            tooltip: 'Turunkan',
            onPressed: wallet.isDefault ? null : () => _move(index, 1),
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedWalletItem(WalletModel wallet, Animation<double> animation) {
    return SizeTransition(
      sizeFactor: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      child: FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
              .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: _buildWalletRow(wallet, _items.indexOf(wallet)),
        ),
      ),
    );
  }

  void _save() {
    final bloc = context.read<WalletBloc>();
    bloc.add(ReorderWalletsEvent(_items.map((wallet) => wallet.id).toList()));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Atur Urutan Dompet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AnimatedList(
                  key: _animatedListKey,
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
                  initialItemCount: _items.length,
                  itemBuilder: (context, index, animation) {
                    final wallet = _items[index];
                    return SizeTransition(
                      sizeFactor: CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                      child: FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position:
                              Tween<Offset>(
                                begin: const Offset(0, 0.08),
                                end: Offset.zero,
                              ).animate(CurvedAnimation(
                                parent: animation,
                                curve: Curves.easeOutCubic,
                              )),
                          child: _buildWalletRow(wallet, index),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Simpan Urutan',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
