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

class _AddWalletBottomSheetState extends State<AddWalletBottomSheet>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _scrollController = ScrollController();
  final _sheetBodyStackKey = GlobalKey();
  final _brandTriggerKey = GlobalKey();

  late final AnimationController _dropdownAnimController;
  late final Animation<double> _dropdownExpandAnim;
  late final Animation<Offset> _dropdownSlideAnim;

  FormFieldState<WalletBrand>? _brandFieldState;
  Rect? _dropdownAnchorRect;

  String _selectedType = 'cash';
  final Map<String, WalletBrand> _selectedBrands = {};
  bool _isBrandMenuOpen = false;
  bool _isDefault = false;
  String _balanceRaw = '0';
  String _targetRaw = '0';
  String? _activeKeypadField; // 'balance', 'target', or null

  bool get _usesBrandDropdown =>
      _selectedType == 'bank' || _selectedType == 'ewallet';
  bool get _usesAutoCashName => _selectedType == 'cash';
  WalletBrand? get _selectedBrand => _selectedBrands[_selectedType];
  set _selectedBrand(WalletBrand? brand) {
    if (brand == null) {
      _selectedBrands.remove(_selectedType);
    } else {
      _selectedBrands[_selectedType] = brand;
    }
  }

  final List<Map<String, dynamic>> _walletTypes = [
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

  @override
  void initState() {
    super.initState();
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
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onSheetScrolled);
    _scrollController.dispose();
    _dropdownAnimController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _onSheetScrolled() {
    if (_isBrandMenuOpen) {
      _refreshDropdownAnchor();
    }
  }

  Rect? _computeAnchorRect() {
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
    final next = _computeAnchorRect();
    if (next != null && next != _dropdownAnchorRect && mounted) {
      setState(() => _dropdownAnchorRect = next);
    }
  }

  void _openBrandMenu() {
    HapticFeedback.lightImpact();
    FocusScope.of(context).unfocus();
    final anchor = _computeAnchorRect();
    setState(() {
      _activeKeypadField = null;
      _dropdownAnchorRect = anchor ?? _dropdownAnchorRect;
      _isBrandMenuOpen = true;
    });
    _dropdownAnimController.forward(from: 0.0);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _refreshDropdownAnchor(),
    );
  }

  void _closeBrandMenu({bool immediate = false}) {
    if (!_isBrandMenuOpen) return;
    if (mounted) {
      setState(() => _isBrandMenuOpen = false);
    }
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

  void _toggleKeypad(String field) {
    FocusScope.of(context).unfocus();
    _closeBrandMenu();
    setState(() {
      _activeKeypadField = (_activeKeypadField == field) ? null : field;
    });
  }

  String _appendDigit(String raw, String digit) {
    if (raw == '0' && digit != '000') {
      return digit;
    } else if (raw != '0' && raw.length < 11) {
      return raw + digit;
    }
    return raw;
  }

  String _removeLastDigit(String raw) {
    return raw.length > 1 ? raw.substring(0, raw.length - 1) : '0';
  }

  void _onDigitPressed(String digit) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_activeKeypadField == 'target') {
        _targetRaw = _appendDigit(_targetRaw, digit);
      } else {
        _balanceRaw = _appendDigit(_balanceRaw, digit);
      }
    });
  }

  void _onBackspacePressed() {
    HapticFeedback.lightImpact();
    setState(() {
      if (_activeKeypadField == 'target') {
        _targetRaw = _removeLastDigit(_targetRaw);
      } else {
        _balanceRaw = _removeLastDigit(_balanceRaw);
      }
    });
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final String name;
      if (_usesAutoCashName) {
        name = 'Cash/Tunai';
      } else if (_usesBrandDropdown) {
        name = _selectedBrand?.displayName ?? '';
      } else {
        name = _nameController.text.trim();
      }

      final balance = double.tryParse(_balanceRaw) ?? 0.0;
      final parsedTarget = double.tryParse(_targetRaw) ?? 0.0;
      final targetAmount = (_selectedType == 'savings' && parsedTarget > 0)
          ? parsedTarget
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

      Navigator.of(context).maybePop();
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
      validator: (val) {
        if (val == null) {
          return isBank
              ? 'Pilih bank terlebih dahulu'
              : 'Pilih e-wallet terlebih dahulu';
        }
        return null;
      },
      builder: (fieldState) {
        _brandFieldState = fieldState;
        final hasError = fieldState.hasError;
        final borderColor = _isBrandMenuOpen
            ? AppColors.primary
            : (hasError
                  ? AppColors.danger
                  : AppColors.border.withValues(alpha: 0.6));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TapRegion(
              groupId: 'brand_dropdown',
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
                            child: _selectedBrand != null
                                ? Row(
                                    children: [
                                      _buildBrandLogoBox(_selectedBrand!),
                                      const SizedBox(width: 12),
                                      Flexible(
                                        child: Text(
                                          _selectedBrand!.displayName,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                          ),
                          AnimatedRotation(
                            turns: _isBrandMenuOpen ? 0.5 : 0.0,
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
            if (hasError && !_isBrandMenuOpen) ...[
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

  Widget _buildFloatingDropdownOverlay(BoxConstraints stackConstraints) {
    final brands = WalletBrandCatalog.forType(_selectedType);
    final double fallbackWidth = (stackConstraints.maxWidth - 40.0).clamp(
      0.0,
      stackConstraints.maxWidth,
    );
    final double left = _dropdownAnchorRect?.left ?? 20.0;
    final double width = _dropdownAnchorRect?.width ?? fallbackWidth;
    final double top = (_dropdownAnchorRect?.bottom ?? 126.0) - 1.5;

    return AnimatedBuilder(
      animation: _dropdownAnimController,
      builder: (context, child) {
        final bool isVisible =
            _isBrandMenuOpen || !_dropdownAnimController.isDismissed;
        if (!isVisible) return const SizedBox.shrink();

        return Positioned(
          left: left,
          top: top,
          width: width,
          child: IgnorePointer(
            ignoring: !_isBrandMenuOpen,
            child: TapRegion(
              groupId: 'brand_dropdown',
              onTapOutside: (_) {
                if (_isBrandMenuOpen) _closeBrandMenu();
              },
              child: FadeTransition(
                opacity: _dropdownExpandAnim,
                child: SizeTransition(
                  axisAlignment: -1.0,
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
                  for (int index = 0; index < brands.length; index++) ...[
                    if (index > 0)
                      Divider(
                        height: 1,
                        color: AppColors.border.withValues(alpha: 0.5),
                      ),
                    Builder(
                      builder: (context) {
                        final brand = brands[index];
                        final isSelected = _selectedBrand?.id == brand.id;
                        return Material(
                          color: isSelected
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
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (isSelected)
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

  Widget _buildAutoCashBadge() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.payments_rounded,
                  color: AppColors.primaryDark,
                  size: 15,
                ),
                SizedBox(width: 6),
                Text(
                  'Cash/Tunai',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Otomatis disimpan sebagai Cash/Tunai',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeypadAmountField({
    required String fieldKey,
    required String label,
    required String rawValue,
  }) {
    final isActive = _activeKeypadField == fieldKey;
    final amount = double.tryParse(rawValue) ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          key: ValueKey('keypad_field_$fieldKey'),
          onTap: () => _toggleKeypad(fieldKey),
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      CurrencyFormatter.format(amount),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      isActive
                          ? 'Ketuk untuk sembunyikan keypad'
                          : 'Ketuk untuk isi nominal via keypad',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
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

  @override
  Widget build(BuildContext context) {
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
              builder: (context, stackConstraints) {
                return Stack(
                  key: _sheetBodyStackKey,
                  clipBehavior: Clip.none,
                  children: [
                    SingleChildScrollView(
                      controller: _scrollController,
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
                                separatorBuilder: (context, index) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final item = _walletTypes[index];
                                  final isSelected =
                                      _selectedType == item['type'];

                                  return ChoiceChip(
                                    avatar: Icon(
                                      item['icon'] as IconData,
                                      size: 16,
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.primaryDark,
                                    ),
                                    label: Text(item['label'] as String),
                                    selected: isSelected,
                                    selectedColor: AppColors.primary,
                                    backgroundColor: AppColors.surfaceVariant,
                                    labelStyle: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                    side: BorderSide(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.border,
                                    ),
                                    onSelected: (selected) {
                                      if (selected) {
                                        FocusScope.of(context).unfocus();
                                        _closeBrandMenu(immediate: true);
                                        setState(() {
                                          _selectedType =
                                              item['type'] as String;
                                          _brandFieldState = null;
                                          _dropdownAnchorRect = null;
                                          _activeKeypadField = null;
                                        });
                                      }
                                    },
                                  );
                                },
                              ),
                            ),

                            const SizedBox(height: 18),

                            if (_usesAutoCashName)
                              _buildAutoCashBadge()
                            else if (_usesBrandDropdown)
                              _buildBrandPickerField()
                            else
                              TextFormField(
                                controller: _nameController,
                                onTap: () {
                                  if (_activeKeypadField != null) {
                                    setState(() => _activeKeypadField = null);
                                  }
                                },
                                decoration: _buildFieldDecoration(
                                  labelText: 'Nama Dompet / Akun',
                                  hintText:
                                      'Contoh: Dompet Harian, Tabungan Nikah',
                                  prefixIcon:
                                      Icons.account_balance_wallet_outlined,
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
                              _buildKeypadAmountField(
                                fieldKey: 'target',
                                label: 'Target Tabungan (Opsional)',
                                rawValue: _targetRaw,
                              ),
                            ],

                            const SizedBox(height: 18),

                            _buildKeypadAmountField(
                              fieldKey: 'balance',
                              label: 'Saldo Awal Saat Ini',
                              rawValue: _balanceRaw,
                            ),

                            const SizedBox(height: 16),

                            // Primary Default Switch
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.surfaceVariant,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: SwitchListTile(
                                title: const Text(
                                  'Jadikan Dompet Utama',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Otomatis terpilih saat mencatat transaksi',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                value: _isDefault,
                                activeThumbColor: AppColors.primary,
                                onChanged: (val) {
                                  setState(() => _isDefault = val);
                                },
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Submit Button
                            SizedBox(
                              width: double.infinity,
                              height: 54,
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
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                    if (_usesBrandDropdown)
                      _buildFloatingDropdownOverlay(stackConstraints),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
