import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/core/widgets/custom_numeric_keypad.dart';
import '../../domain/models/wallet_brand.dart';
import '../../domain/models/wallet_model.dart';
import '../bloc/wallet_bloc.dart';
import '../bloc/wallet_event.dart';

class EditWalletBottomSheet extends StatefulWidget {
  final WalletModel wallet;

  const EditWalletBottomSheet({super.key, required this.wallet});

  @override
  State<EditWalletBottomSheet> createState() => _EditWalletBottomSheetState();
}

class _EditWalletBottomSheetState extends State<EditWalletBottomSheet>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _nameController;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _sheetBodyStackKey = GlobalKey();
  final GlobalKey _brandTriggerKey = GlobalKey();
  late final AnimationController _dropdownAnimController;
  late final Animation<double> _dropdownExpandAnim;
  late final Animation<Offset> _dropdownSlideAnim;
  FormFieldState<WalletBrand>? _brandFieldState;
  Rect? _dropdownAnchorRect;
  late String _selectedType;
  final Map<String, WalletBrand> _selectedBrands = {};
  late bool _isDefault;
  late String _balanceRaw;
  String? _activeKeypadField;
  bool _isBrandMenuOpen = false;

  final List<Map<String, dynamic>> _walletTypes = const [
    {
      'type': 'cash',
      'label': 'Tunai',
      'icon': Icons.account_balance_wallet_rounded,
    },
    {'type': 'bank', 'label': 'Bank', 'icon': Icons.account_balance_rounded},
    {
      'type': 'ewallet',
      'label': 'E-Wallet',
      'icon': Icons.phone_android_rounded,
    },
    {'type': 'savings', 'label': 'Tabungan', 'icon': Icons.savings_rounded},
  ];

  bool get _usesAutoCashName => _selectedType == 'cash';
  bool get _usesBrandDropdown =>
      _selectedType == 'bank' || _selectedType == 'ewallet';
  WalletBrand? get _selectedBrand => _selectedBrands[_selectedType];
  set _selectedBrand(WalletBrand? brand) {
    if (brand == null) {
      _selectedBrands.remove(_selectedType);
    } else {
      _selectedBrands[_selectedType] = brand;
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.wallet.name);
    _dropdownAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _dropdownExpandAnim = CurvedAnimation(
      parent: _dropdownAnimController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _dropdownSlideAnim = Tween<Offset>(
      begin: const Offset(0, -0.06),
      end: Offset.zero,
    ).animate(_dropdownExpandAnim);
    _scrollController.addListener(_onSheetScrolled);
    _selectedType = widget.wallet.type;
    final brand = WalletBrandCatalog.matchWallet(widget.wallet);
    if (brand != null) _selectedBrands[_selectedType] = brand;
    _isDefault = widget.wallet.isDefault;
    final balanceInt = widget.wallet.balance.round();
    _balanceRaw = balanceInt.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _scrollController.removeListener(_onSheetScrolled);
    _scrollController.dispose();
    _dropdownAnimController.dispose();
    super.dispose();
  }

  void _onSheetScrolled() {
    if (_isBrandMenuOpen) _refreshDropdownAnchor();
  }

  Rect? _computeBrandAnchorRect() {
    final triggerBox =
        _brandTriggerKey.currentContext?.findRenderObject() as RenderBox?;
    final stackBox =
        _sheetBodyStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (triggerBox == null ||
        stackBox == null ||
        !triggerBox.hasSize ||
        !stackBox.hasSize) {
      return null;
    }
    final topLeft = stackBox.globalToLocal(
      triggerBox.localToGlobal(Offset.zero),
    );
    return topLeft & triggerBox.size;
  }

  void _refreshDropdownAnchor() {
    final next = _computeBrandAnchorRect();
    if (next != null && next != _dropdownAnchorRect && mounted) {
      setState(() => _dropdownAnchorRect = next);
    }
  }

  void _openBrandMenu() {
    HapticFeedback.lightImpact();
    FocusScope.of(context).unfocus();
    final anchor = _computeBrandAnchorRect();
    setState(() {
      _activeKeypadField = null;
      _dropdownAnchorRect = anchor ?? _dropdownAnchorRect;
      _isBrandMenuOpen = true;
    });
    _dropdownAnimController.forward(from: 0);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _refreshDropdownAnchor(),
    );
  }

  void _closeBrandMenu({bool immediate = false}) {
    if (!_isBrandMenuOpen) return;
    setState(() => _isBrandMenuOpen = false);
    if (immediate) {
      _dropdownAnimController.reset();
    } else {
      _dropdownAnimController.reverse();
    }
  }

  void _toggleBrandMenu() {
    if (_isBrandMenuOpen) {
      HapticFeedback.lightImpact();
      _closeBrandMenu();
    } else {
      _openBrandMenu();
    }
  }

  double get _balanceValue {
    final digits = _balanceRaw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return double.tryParse(digits) ?? 0;
  }

  Future<void> _save() async {
    final name = _usesAutoCashName
        ? 'Cash/Tunai'
        : (_usesBrandDropdown
              ? _selectedBrand?.displayName ?? ''
              : _nameController.text.trim());
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _usesBrandDropdown
                ? 'Pilih ${_selectedType == 'bank' ? 'bank' : 'e-wallet'} terlebih dahulu'
                : 'Nama dompet tidak boleh kosong',
          ),
        ),
      );
      return;
    }

    final walletBloc = context.read<WalletBloc>();
    walletBloc.add(
      UpdateWalletEvent(
        walletId: widget.wallet.id,
        name: name,
        type: _selectedType,
        balance: _balanceValue,
        targetAmount: widget.wallet.targetAmount,
      ),
    );
    if (_isDefault != widget.wallet.isDefault) {
      if (_isDefault) {
        walletBloc.add(SetDefaultWalletEvent(widget.wallet.id));
      } else {
        final alternatives = walletBloc.state.wallets.where(
          (wallet) => wallet.id != widget.wallet.id,
        );
        if (alternatives.isNotEmpty) {
          walletBloc.add(SetDefaultWalletEvent(alternatives.first.id));
        }
      }
    }

    HapticFeedback.mediumImpact();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDelete() async {
    final confirmed = await SmoothModal.showSmoothDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Dompet?'),
        content: Text(
          'Dompet "${widget.wallet.name}" akan dihapus permanen dan tidak bisa dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      context.read<WalletBloc>().add(DeleteWalletEvent(widget.wallet.id));
      HapticFeedback.heavyImpact();
      Navigator.of(context).pop();
    }
  }

  void _toggleKeypad() {
    FocusScope.of(context).unfocus();
    _closeBrandMenu();
    setState(() {
      _activeKeypadField = _activeKeypadField == 'balance' ? null : 'balance';
    });
  }

  String _appendDigit(String raw, String digit) {
    if (raw == '0' && digit != '000') return digit;
    if (raw != '0' && raw.length < 11) return raw + digit;
    return raw;
  }

  String _removeLastDigit(String raw) =>
      raw.length > 1 ? raw.substring(0, raw.length - 1) : '0';

  void _onDigitPressed(String digit) {
    HapticFeedback.lightImpact();
    setState(() => _balanceRaw = _appendDigit(_balanceRaw, digit));
  }

  void _onBackspacePressed() {
    HapticFeedback.lightImpact();
    setState(() => _balanceRaw = _removeLastDigit(_balanceRaw));
  }

  Widget _buildBalanceField() {
    final isActive = _activeKeypadField == 'balance';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Saldo Awal Saat Ini',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          key: const ValueKey('keypad_field_balance'),
          onTap: _toggleKeypad,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isActive
                  ? AppColors.primaryLight.withValues(alpha: 0.5)
                  : AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isActive ? AppColors.primary : AppColors.border,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        CurrencyFormatter.format(_balanceValue),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        isActive
                            ? 'Ketuk untuk sembunyikan keypad'
                            : 'Ketuk untuk isi nominal via keypad',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  isActive
                      ? Icons.keyboard_hide_rounded
                      : Icons.dialpad_rounded,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
        if (isActive) ...[
          const SizedBox(height: 12),
          CustomNumericKeypad(
            onKeyPressed: _onDigitPressed,
            onBackspace: _onBackspacePressed,
            showSubmitButton: false,
          ),
        ],
      ],
    );
  }

  Widget _buildTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = _walletTypes[index];
              final type = item['type'] as String;
              final selected = _selectedType == type;
              return ChoiceChip(
                avatar: Icon(
                  item['icon'] as IconData,
                  size: 16,
                  color: selected ? Colors.white : AppColors.primaryDark,
                ),
                label: Text(item['label'] as String),
                selected: selected,
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surfaceVariant,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 13,
                ),
                side: BorderSide(
                  color: selected ? AppColors.primary : AppColors.border,
                ),
                onSelected: (value) {
                  if (!value) return;
                  FocusScope.of(context).unfocus();
                  _closeBrandMenu(immediate: true);
                  setState(() {
                    if (type == 'savings' && _selectedType != 'savings') {
                      _nameController.clear();
                    }
                    _selectedType = type;
                    _brandFieldState = null;
                    _dropdownAnchorRect = null;
                    _activeKeypadField = null;
                  });
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWalletNameOrBrandField() {
    if (_usesAutoCashName) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: [
            Icon(Icons.payments_rounded, color: AppColors.primary),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Cash/Tunai',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              'Otomatis',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      );
    }

    if (_usesBrandDropdown) {
      return _buildBrandPickerField();
    }

    return TextField(
      controller: _nameController,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: 'Nama Dompet',
        hintText: 'Contoh: Tabungan Liburan',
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
      ),
      onTap: () {
        if (_activeKeypadField != null) {
          setState(() => _activeKeypadField = null);
        }
      },
    );
  }

  Widget _buildBrandLogoBox(WalletBrand brand) {
    return Container(
      width: 48,
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Image.asset(brand.logoAsset, fit: BoxFit.contain, cacheWidth: 160),
    );
  }

  Widget _buildBrandPickerField() {
    final isBank = _selectedType == 'bank';
    final label = isBank ? 'Pilih Bank' : 'Pilih E-Wallet';

    return FormField<WalletBrand>(
      key: ValueKey('brand_picker_$_selectedType'),
      initialValue: _selectedBrand,
      validator: (brand) {
        if (brand == null) {
          return isBank
              ? 'Pilih bank terlebih dahulu'
              : 'Pilih e-wallet terlebih dahulu';
        }
        return null;
      },
      builder: (fieldState) {
        _brandFieldState = fieldState;
        final borderColor = _isBrandMenuOpen
            ? AppColors.primary
            : (fieldState.hasError
                  ? AppColors.danger
                  : AppColors.border.withValues(alpha: 0.6));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TapRegion(
              groupId: 'edit_brand_dropdown',
              child: Container(
                key: _brandTriggerKey,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: _isBrandMenuOpen
                      ? Colors.white
                      : AppColors.surfaceVariant,
                  borderRadius: _isBrandMenuOpen
                      ? const BorderRadius.vertical(top: Radius.circular(16))
                      : BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 1.5),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: ValueKey('brand_picker_trigger_$_selectedType'),
                    borderRadius: _isBrandMenuOpen
                        ? const BorderRadius.vertical(top: Radius.circular(16))
                        : BorderRadius.circular(16),
                    onTap: _toggleBrandMenu,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isBank
                                ? Icons.account_balance_rounded
                                : Icons.phone_android_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _selectedBrand == null
                                ? Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  )
                                : Row(
                                    children: [
                                      _buildBrandLogoBox(_selectedBrand!),
                                      const SizedBox(width: 12),
                                      Flexible(
                                        child: Text(
                                          _selectedBrand!.displayName,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          AnimatedRotation(
                            turns: _isBrandMenuOpen ? 0.5 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (fieldState.hasError && !_isBrandMenuOpen) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  fieldState.errorText!,
                  style: const TextStyle(fontSize: 12, color: AppColors.danger),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildFloatingDropdownOverlay(BoxConstraints constraints) {
    final brands = WalletBrandCatalog.forType(_selectedType);
    final widthFallback = (constraints.maxWidth - 40).clamp(
      0.0,
      constraints.maxWidth,
    );
    final left = _dropdownAnchorRect?.left ?? 20;
    final width = _dropdownAnchorRect?.width ?? widthFallback;
    final top = (_dropdownAnchorRect?.bottom ?? 126) - 1.5;

    return AnimatedBuilder(
      animation: _dropdownAnimController,
      builder: (context, child) {
        final isVisible =
            _isBrandMenuOpen || !_dropdownAnimController.isDismissed;
        if (!isVisible) return const SizedBox.shrink();
        return Positioned(
          left: left,
          top: top,
          width: width,
          child: IgnorePointer(
            ignoring: !_isBrandMenuOpen,
            child: TapRegion(
              groupId: 'edit_brand_dropdown',
              onTapOutside: (_) => _closeBrandMenu(),
              child: FadeTransition(
                opacity: _dropdownExpandAnim,
                child: SizeTransition(
                  axisAlignment: -1,
                  sizeFactor: _dropdownExpandAnim,
                  child: SlideTransition(
                    position: _dropdownSlideAnim,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: Material(
        color: Colors.white,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: 0.16),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
        child: Container(
          key: ValueKey('brand_dropdown_list_$_selectedType'),
          constraints: const BoxConstraints(maxHeight: 240),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(16),
            ),
            border: Border.all(color: AppColors.primary, width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(14.5),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var index = 0; index < brands.length; index++) ...[
                    if (index > 0)
                      Divider(
                        height: 1,
                        color: AppColors.border.withValues(alpha: 0.5),
                      ),
                    Builder(
                      builder: (context) {
                        final brand = brands[index];
                        final selected = _selectedBrand?.id == brand.id;
                        return Material(
                          color: selected
                              ? AppColors.primaryLight.withValues(alpha: 0.45)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(() => _selectedBrand = brand);
                              _brandFieldState?.didChange(brand);
                              _closeBrandMenu();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  _buildBrandLogoBox(brand),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      brand.displayName,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: selected
                                            ? FontWeight.bold
                                            : FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (selected)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: AppColors.primary,
                                      size: 18,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final canChangePrimary =
        !widget.wallet.isDefault ||
        context.read<WalletBloc>().state.wallets.length > 1;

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
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Edit Dompet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  key: _sheetBodyStackKey,
                  clipBehavior: Clip.none,
                  children: [
                    SingleChildScrollView(
                      controller: _scrollController,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        10,
                        20,
                        bottomInset + 20,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTypeSelector(),
                          const SizedBox(height: 18),
                          _buildWalletNameOrBrandField(),
                          const SizedBox(height: 18),
                          _buildBalanceField(),
                          const SizedBox(height: 16),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: SwitchListTile(
                              key: const ValueKey('edit_wallet_default_switch'),
                              title: const Text(
                                'Jadikan Dompet Utama',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                canChangePrimary
                                    ? 'Otomatis terpilih saat mencatat transaksi'
                                    : 'Harus ada satu dompet utama',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              value: _isDefault,
                              activeThumbColor: AppColors.primary,
                              onChanged: canChangePrimary
                                  ? (value) =>
                                        setState(() => _isDefault = value)
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: _save,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text(
                                'Simpan Perubahan',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _confirmDelete,
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                color: Colors.redAccent,
                              ),
                              label: const Text(
                                'Hapus Dompet Permanen',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: Color(0xFFFECACA),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    if (_usesBrandDropdown)
                      _buildFloatingDropdownOverlay(constraints),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
