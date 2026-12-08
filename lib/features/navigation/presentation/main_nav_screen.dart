import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/core/utils/currency_formatter.dart';
import 'package:uangmu/core/utils/smooth_modal.dart';
import 'package:uangmu/features/account/presentation/screens/account_screen.dart';
import 'package:uangmu/features/auth/domain/repositories/auth_repository.dart';
import 'package:uangmu/features/auth/analytics/presentation/screens/statistics_screen.dart';
import 'package:uangmu/features/category/domain/models/category_model.dart';
import 'package:uangmu/features/category/domain/repositories/category_repository.dart';
import 'package:uangmu/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:uangmu/features/notification/presentation/screens/notification_screen.dart';
import 'package:uangmu/features/reminder/data/services/reminder_notification_service.dart';
import 'package:uangmu/features/settings/domain/repositories/settings_repository.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_bloc.dart';
import 'package:uangmu/features/transaction/presentation/bloc/transaction_state.dart';
import 'package:uangmu/features/transaction/presentation/widgets/add_transaction_bottom_sheet.dart';
import 'package:uangmu/features/voice/data/services/voice_chat_storage.dart';
import 'package:uangmu/features/voice/domain/models/voice_chat_message.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_bloc.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_event.dart';
import 'package:uangmu/features/voice/presentation/bloc/voice_state.dart';
import 'package:uangmu/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_state.dart';

class MainNavigationScreen extends StatefulWidget {
  final SettingsRepository settingsRepository;
  final AuthRepository? authRepository;

  const MainNavigationScreen({
    super.key,
    required this.settingsRepository,
    this.authRepository,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final ScrollController _dashboardScrollController = ScrollController();
  final PageController _tabPageController = PageController();
  final ValueNotifier<double> _homeHeaderProgress = ValueNotifier<double>(0.0);
  static final List<String> _assistantGreetingMessages = const [
    'Tanyakan sesuatu ke saya.',
    'Apa ada yang perlu dicatat?.',
    'Beritahu yang kamu butuhkan.',
    'Perlu saya bantu kelola pengeluaran?.',
  ];
  final VoiceChatStorage _voiceChatStorage = const VoiceChatStorage();
  final ReminderNotificationService _reminderNotificationService =
      const ReminderNotificationService();
  static const MethodChannel _widgetChannel = MethodChannel(
    'com.uangmu.uangmu/widget',
  );
  bool _isEvaluatingReminders = false;
  int _currentIndex = 0;
  bool _isBalanceHidden = false;
  Offset? _assistantOffset;
  bool _isVoiceSheetOpen = false;
  bool _showAssistantGreeting = true;
  OverlayEntry? _aiToastEntry;
  Timer? _aiToastTimer;

  static const List<int> _pageTabIndices = [0, 1, 3, 4];

  int _pageForTab(int tabIndex) => _pageTabIndices.indexOf(tabIndex);

  void _navigateToTab(int tabIndex) {
    if (tabIndex == 2) return;
    if (_currentIndex != tabIndex) {
      setState(() => _currentIndex = tabIndex);
    }
    final page = _pageForTab(tabIndex);
    if (page >= 0 && _tabPageController.hasClients) {
      _tabPageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _loadBalanceVisibility();
    _dashboardScrollController.addListener(_onDashboardScroll);
    _reminderNotificationService.initializeOnAppStart();
    _initWidgetBridge();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final walletBloc = context.read<WalletBloc>();
      _syncPrimaryWalletBalanceToWidget(walletBloc.state.wallets);
      walletBloc.stream.listen((state) {
        if (mounted) {
          _syncPrimaryWalletBalanceToWidget(state.wallets);
        }
      });
    });
  }

  void _syncPrimaryWalletBalanceToWidget(List<dynamic> wallets) {
    final balance = wallets.isNotEmpty
        ? (wallets.first.balance as num).toDouble()
        : 0.0;
    final formatted = CurrencyFormatter.format(
      balance,
    ).replaceFirst('Rp ', 'Rp. ');
    _widgetChannel
        .invokeMethod<void>('updateWidgetBalance', {'balance': formatted})
        .catchError((_) {});
  }

  Future<void> _initWidgetBridge() async {
    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && mounted && !_isVoiceSheetOpen) {
        final mode = (call.arguments as String?) ?? 'voice';
        _openVoiceAssistant(mode: mode, autoStartRecording: mode == 'voice');
      }
    });
    try {
      final initialAction = await _widgetChannel.invokeMethod<String>(
        'getInitialWidgetAction',
      );
      if (initialAction != null && mounted && !_isVoiceSheetOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isVoiceSheetOpen) {
            _openVoiceAssistant(
              mode: initialAction,
              autoStartRecording: initialAction == 'voice',
            );
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _evaluateSmartReminders() async {
    if (_isEvaluatingReminders || !mounted) return;
    _isEvaluatingReminders = true;
    try {
      final wallets = context.read<WalletBloc>().state.wallets;
      final txs = context.read<TransactionBloc>().state.transactions;
      List<CategoryRuleModel> categoryRules = const [];
      try {
        categoryRules = await context
            .read<CategoryRepository>()
            .getAllCategoryRules();
      } catch (_) {}
      if (wallets.isEmpty && txs.isEmpty) return;
      await _reminderNotificationService.evaluateAndNotify(
        wallets: wallets,
        transactions: txs,
        categoryRules: categoryRules,
      );
    } catch (_) {
    } finally {
      _isEvaluatingReminders = false;
    }
  }

  @override
  void dispose() {
    _aiToastTimer?.cancel();
    _aiToastEntry?.remove();
    _aiToastEntry = null;
    _dashboardScrollController.removeListener(_onDashboardScroll);
    _dashboardScrollController.dispose();
    _tabPageController.dispose();
    _homeHeaderProgress.dispose();
    super.dispose();
  }

  void _onDashboardScroll() {
    if (!_dashboardScrollController.hasClients) return;
    final next = (_dashboardScrollController.offset / 220.0).clamp(0.0, 1.0);
    if ((next - _homeHeaderProgress.value).abs() >= 0.05 ||
        next == 0.0 ||
        next == 1.0) {
      _homeHeaderProgress.value = next;
    }
  }

  Future<void> _loadBalanceVisibility() async {
    final prefs = await SharedPreferences.getInstance();
    bool hidden = prefs.getBool('is_balance_hidden') ?? false;
    try {
      final widgetHidden = await _widgetChannel.invokeMethod<bool>(
        'getWidgetBalanceHidden',
      );
      if (widgetHidden != null) {
        hidden = widgetHidden;
        await prefs.setBool('is_balance_hidden', hidden);
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isBalanceHidden = hidden;
      });
    }
  }

  Future<void> _toggleBalanceVisibility() async {
    HapticFeedback.lightImpact();
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isBalanceHidden = !_isBalanceHidden;
    });
    await prefs.setBool('is_balance_hidden', _isBalanceHidden);
    _widgetChannel
        .invokeMethod<void>('setWidgetBalanceHidden', {
          'hidden': _isBalanceHidden,
        })
        .catchError((_) {});
  }

  void _navigateToHome() {
    HapticFeedback.lightImpact();
    _navigateToTab(0);
    if (_dashboardScrollController.hasClients &&
        _dashboardScrollController.offset > 0) {
      _dashboardScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _openAddTransactionManual() {
    HapticFeedback.mediumImpact();
    SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddTransactionBottomSheet(),
    );
  }

  void _dismissAiToast() {
    _aiToastTimer?.cancel();
    _aiToastTimer = null;
    _aiToastEntry?.remove();
    _aiToastEntry = null;
  }

  void _showAiResultToast({
    required String title,
    required String message,
    bool isError = false,
  }) {
    if (!mounted) return;
    _dismissAiToast();

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayCtx) {
        final topInset = MediaQuery.of(overlayCtx).padding.top;
        return Positioned(
          top: topInset + 10,
          left: 14,
          right: 14,
          child: _AiTopToastBanner(
            key: const ValueKey('ai_background_result_toast'),
            title: title,
            message: message,
            isError: isError,
            onDismiss: _dismissAiToast,
            onTap: () {
              _dismissAiToast();
              _openVoiceAssistant(mode: 'text');
            },
          ),
        );
      },
    );

    _aiToastEntry = entry;
    overlay.insert(entry);
    _aiToastTimer = Timer(const Duration(seconds: 4), _dismissAiToast);
  }

  Future<void> _handleBackgroundVoiceState(
    BuildContext context,
    VoiceState state,
  ) async {
    if (_isVoiceSheetOpen) return;

    if (state is VoiceSuccess) {
      final voiceBloc = context.read<VoiceBloc>();
      final aiMsg = VoiceChatMessage.fromParsedVoiceResult(
        state.result,
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      );
      await _voiceChatStorage.appendBackgroundAiMessage(
        aiMessage: aiMsg,
        resolvedVoiceTranscript: state.result.rawTranscript,
      );
      voiceBloc.add(const ResetVoiceEvent());
      if (!mounted || _isVoiceSheetOpen) return;
      _showAiResultToast(title: 'Asisten AI siap', message: aiMsg.text);
    } else if (state is VoiceError) {
      final voiceBloc = context.read<VoiceBloc>();
      final errMsg = VoiceChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        role: state.isDailyPromptLimit ? VoiceChatRole.ai : VoiceChatRole.error,
        text: state.message,
        isKeyMissing: state.isKeyMissing,
      );
      await _voiceChatStorage.appendBackgroundAiMessage(aiMessage: errMsg);
      voiceBloc.add(const ResetVoiceEvent());
      if (!mounted || _isVoiceSheetOpen) return;
      _showAiResultToast(
        title: state.isDailyPromptLimit
            ? 'Kuota harian tercapai'
            : 'Gagal memproses AI',
        message: state.message,
        isError: !state.isDailyPromptLimit,
      );
    }
  }

  Future<void> _openVoiceAssistant({
    String mode = 'voice',
    bool autoStartRecording = false,
  }) async {
    HapticFeedback.lightImpact();
    _dismissAiToast();
    if (mounted) {
      setState(() {
        _isVoiceSheetOpen = true;
        _showAssistantGreeting = false;
      });
    } else {
      _isVoiceSheetOpen = true;
      _showAssistantGreeting = false;
    }

    await SmoothModal.showSmoothBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => VoiceAssistantBottomSheet(
        settingsRepository: widget.settingsRepository,
        initialMode: mode,
        autoStartRecording: autoStartRecording,
      ),
    );

    if (mounted) {
      setState(() => _isVoiceSheetOpen = false);
    } else {
      _isVoiceSheetOpen = false;
    }
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          _navigateToTab(index);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              size: 24,
              color: isSelected ? AppColors.primary : AppColors.textMuted,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountNavItem() {
    final isSelected = _currentIndex == 4;
    return Expanded(
      child: GestureDetector(
        key: const ValueKey('nav_account_tab'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          _navigateToTab(4);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.14)
                    : AppColors.surfaceVariant,
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                  width: isSelected ? 2.0 : 1.5,
                ),
              ),
              child: Icon(
                Icons.person_rounded,
                size: 15,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Akun',
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? AppColors.primary : AppColors.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildFloatingAssistantWidgets(BoxConstraints constraints) {
    const double buttonSize = 78.0;
    final mediaPadding = MediaQuery.of(context).padding;

    final double minX = 12.0;
    final double maxX = math.max(
      minX,
      constraints.maxWidth - buttonSize - 16.0,
    );
    final double minY = mediaPadding.top + 12.0;
    final double maxY = math.max(
      minY,
      constraints.maxHeight - mediaPadding.bottom - 96.0 - buttonSize,
    );

    final Offset currentOffset = _assistantOffset == null
        ? Offset(maxX, maxY)
        : Offset(
            _assistantOffset!.dx.clamp(minX, maxX),
            _assistantOffset!.dy.clamp(minY, maxY),
          );

    final bool showBubbleOnLeft =
        currentOffset.dx > (constraints.maxWidth * 0.42);
    final double maxBubbleWidth = showBubbleOnLeft
        ? math.max(120.0, currentOffset.dx - 20.0)
        : math.max(
            120.0,
            constraints.maxWidth - (currentOffset.dx + buttonSize) - 20.0,
          );

    return [
      if (_showAssistantGreeting)
        Positioned(
          top: currentOffset.dy + 10,
          right: showBubbleOnLeft
              ? (constraints.maxWidth - currentOffset.dx + 8)
              : null,
          left: showBubbleOnLeft ? null : (currentOffset.dx + buttonSize + 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(220.0, maxBubbleWidth),
            ),
            child: Material(
              key: const ValueKey('assistant_greeting_bubble'),
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(showBubbleOnLeft ? 16 : 4),
                    bottomRight: Radius.circular(showBubbleOnLeft ? 4 : 16),
                  ),
                  border: Border.all(color: AppColors.primaryLight),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: GestureDetector(
                        onTap: () => _openVoiceAssistant(mode: 'voice'),
                        child: Text(
                          _assistantGreetingMessages[DateTime.now()
                                  .microsecondsSinceEpoch %
                              _assistantGreetingMessages.length],
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      key: const ValueKey('assistant_greeting_close_button'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        setState(() => _showAssistantGreeting = false);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      Positioned(
        left: currentOffset.dx,
        top: currentOffset.dy,
        child: GestureDetector(
          key: const ValueKey('floating_ai_assistant_button'),
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            setState(() {
              final base = _assistantOffset ?? currentOffset;
              _assistantOffset = Offset(
                (base.dx + details.delta.dx).clamp(minX, maxX),
                (base.dy + details.delta.dy).clamp(minY, maxY),
              );
            });
          },
          onTap: () => _openVoiceAssistant(mode: 'voice'),
          child: SizedBox(
            width: buttonSize,
            height: buttonSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  right: 3,
                  bottom: 3,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                  ),
                ),
                Image.asset(
                  'assets/images/asisten.webp',
                  width: buttonSize,
                  height: buttonSize,
                  fit: BoxFit.contain,
                  cacheWidth: 234,
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  PreferredSizeWidget _buildPersistentHeader(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: Container(
        key: const ValueKey('persistent_header_container'),
        padding: EdgeInsets.only(top: topPadding),
        decoration: const BoxDecoration(color: AppColors.background),
        child: SizedBox(
          height: kToolbarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                GestureDetector(
                  key: const ValueKey('header_home_logo_button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _navigateToHome,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 34,
                      height: 34,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: BlocBuilder<WalletBloc, WalletState>(
                    builder: (context, walletState) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _isBalanceHidden
                                    ? 'Rp ••••••••'
                                    : CurrencyFormatter.format(
                                        walletState.totalBalance,
                                      ),
                                key: const ValueKey(
                                  'header_total_balance_text',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                  letterSpacing: -0.5,
                                  color: AppColors.textPrimary,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            key: const ValueKey(
                              'header_balance_visibility_button',
                            ),
                            onPressed: _toggleBalanceVisibility,
                            icon: Icon(
                              _isBalanceHidden
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                            tooltip: _isBalanceHidden
                                ? 'Tampilkan Saldo'
                                : 'Sembunyikan Saldo',
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isHome = _currentIndex == 0;
    final List<Widget> screens = [
      DashboardScreen(
        settingsRepository: widget.settingsRepository,
        onNavigateToStats: () => _navigateToTab(1),
        isBalanceHidden: _isBalanceHidden,
        onToggleBalanceVisibility: _toggleBalanceVisibility,
        scrollController: _dashboardScrollController,
      ),
      const StatisticsScreen(showAppBar: false),
      const SizedBox(), // Placeholder for Center (+)
      const NotificationScreen(showAppBar: false),
      AccountScreen(
        settingsRepository: widget.settingsRepository,
        authRepository: widget.authRepository,
        showAppBar: false,
      ),
    ];

    return MultiBlocListener(
      listeners: [
        BlocListener<VoiceBloc, VoiceState>(
          listener: _handleBackgroundVoiceState,
        ),
        BlocListener<TransactionBloc, TransactionState>(
          listener: (context, txState) {
            if (txState.status == TransactionStatus.loaded) {
              _evaluateSmartReminders();
            }
          },
        ),
        BlocListener<WalletBloc, WalletState>(
          listener: (context, walletState) {
            if (walletState.status == WalletStatus.loaded) {
              _evaluateSmartReminders();
            }
          },
        ),
      ],
      child: ValueListenableBuilder<double>(
        valueListenable: _homeHeaderProgress,
        builder: (context, progress, child) {
          final bool useLightStatusBar = isHome && progress < 0.85;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: useLightStatusBar
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: child!,
          );
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: isHome ? null : _buildPersistentHeader(context),
          body: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  PageView(
                    controller: _tabPageController,
                    onPageChanged: (page) {
                      final tabIndex = _pageTabIndices[page];
                      if (_currentIndex != tabIndex) {
                        setState(() => _currentIndex = tabIndex);
                      }
                    },
                    children: [
                      _KeepAlivePage(
                        key: const ValueKey('tab_home_page'),
                        child: screens[0],
                      ),
                      _KeepAlivePage(
                        key: const ValueKey('tab_statistics_page'),
                        child: screens[1],
                      ),
                      _KeepAlivePage(
                        key: const ValueKey('tab_notifications_page'),
                        child: screens[3],
                      ),
                      _KeepAlivePage(
                        key: const ValueKey('tab_account_page'),
                        child: screens[4],
                      ),
                    ],
                  ),

                  // Floating Curved Bottom Navigation Dock
                  SafeArea(
                    child: Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      height: 68,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(34),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          // Tab 0: Home
                          _buildNavItem(
                            index: 0,
                            icon: Icons.home_outlined,
                            activeIcon: Icons.home_rounded,
                            label: 'Home',
                          ),
                          // Tab 1: Statistik
                          _buildNavItem(
                            index: 1,
                            icon: Icons.donut_large_outlined,
                            activeIcon: Icons.donut_large_rounded,
                            label: 'Statistik',
                          ),

                          // Tab 2: Center (+) Action Button -> Direct Manual Entry
                          Expanded(
                            child: GestureDetector(
                              key: const ValueKey('nav_add_manual_button'),
                              onTap: _openAddTransactionManual,
                              child: Container(
                                height: 52,
                                width: 52,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.primary,
                                      AppColors.primaryDark,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.4,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.add_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),

                          // Tab 3: Notifikasi
                          _buildNavItem(
                            index: 3,
                            icon: Icons.notifications_outlined,
                            activeIcon: Icons.notifications_rounded,
                            label: 'Notifikasi',
                          ),
                          // Tab 4: Akun
                          _buildAccountNavItem(),
                        ],
                      ),
                    ),
                  ),

                  // Draggable Floating AI Assistant Button + Greeting Bubble
                  ..._buildFloatingAssistantWidgets(constraints),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({super.key, required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _AiTopToastBanner extends StatelessWidget {
  final String title;
  final String message;
  final bool isError;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const _AiTopToastBanner({
    super.key,
    required this.title,
    required this.message,
    required this.isError,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) {
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, -16 * (1 - t)),
              child: child,
            ),
          );
        },
        child: GestureDetector(
          onVerticalDragEnd: (details) {
            if ((details.velocity.pixelsPerSecond.dy) < -150) {
              onDismiss();
            }
          },
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: isError ? const Color(0xFFFEF2F2) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isError
                    ? const Color(0xFFFECACA)
                    : AppColors.primaryLight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isError
                        ? Colors.red.shade50
                        : const Color(0xFFE0F2FE),
                  ),
                  child: isError
                      ? const Icon(
                          Icons.error_outline_rounded,
                          color: Colors.redAccent,
                          size: 18,
                        )
                      : ClipOval(
                          child: Image.asset(
                            'assets/images/asisten-room.png',
                            width: 34,
                            height: 34,
                            fit: BoxFit.cover,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: isError
                              ? const Color(0xFFB91C1C)
                              : Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isError
                              ? const Color(0xFF991B1B)
                              : Colors.black54,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isError ? Colors.redAccent : AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Lihat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
