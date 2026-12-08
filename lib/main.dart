import 'dart:ui' as ui;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/database/app_database.dart';
import 'core/config/backend_config.dart';
import 'features/auth/data/repositories/supabase_auth_repository.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/backup/data/financial_backup_service.dart';
import 'features/reminder/data/services/reminder_storage.dart';
import 'features/wallet/data/repositories/wallet_repository_impl.dart';
import 'features/wallet/presentation/bloc/wallet_bloc.dart';
import 'features/wallet/presentation/bloc/wallet_event.dart';
import 'features/category/data/repositories/category_repository_impl.dart';
import 'features/transaction/data/repositories/transaction_repository_impl.dart';
import 'features/transaction/domain/repositories/transaction_repository.dart';
import 'features/transaction/presentation/bloc/transaction_bloc.dart';
import 'features/transaction/presentation/bloc/transaction_event.dart';
import 'features/settings/domain/repositories/settings_repository.dart';
import 'features/settings/data/repositories/settings_repository_impl.dart';
import 'features/category/domain/repositories/category_repository.dart';
import 'features/market/data/datasources/market_remote_data_source.dart';
import 'features/market/data/repositories/market_repository_impl.dart';
import 'features/market/domain/repositories/market_repository.dart';
import 'features/market/presentation/bloc/market_bloc.dart';
import 'features/market/presentation/bloc/market_event.dart';
import 'features/voice/domain/services/voice_parsing_service.dart';
import 'features/voice/data/services/gemini_voice_service.dart';
import 'features/voice/data/services/gemini_proxy_client.dart';
import 'features/voice/data/services/audio_recording_service.dart';
import 'features/voice/presentation/bloc/voice_bloc.dart';
import 'core/theme/app_colors.dart';
import 'features/auth/data/pin_lock_storage.dart';
import 'features/auth/presentation/pin_lock_screen.dart';
import 'features/navigation/presentation/main_nav_screen.dart';
import 'features/voice/presentation/widgets/widget_voice_overlay_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  final database = AppDatabase();
  final walletRepository = WalletRepositoryImpl(database: database);
  final categoryRepository = CategoryRepositoryImpl(database: database);
  final transactionRepository = TransactionRepositoryImpl(database: database);
  final settingsRepository = SettingsRepositoryImpl();
  await settingsRepository.clearLegacyGeminiSettings();

  if (BackendConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: BackendConfig.supabaseUrl,
      publishableKey: BackendConfig.publishableKey,
    );
  }
  final authRepository = SupabaseAuthRepository(
    client: BackendConfig.isSupabaseConfigured
        ? Supabase.instance.client
        : null,
  );
  final proxyClient = GeminiProxyClient(
    endpoint: BackendConfig.geminiProxyEndpoint,
    publishableKey: BackendConfig.publishableKey,
    accessTokenProvider: authRepository.getAccessToken,
  );
  final backupService = FinancialBackupService(
    database: database,
    reminderStorage: const ReminderStorage(),
  );

  final voiceParsingService = VoiceParsingService();
  final geminiVoiceService = GeminiVoiceService(
    parsingService: voiceParsingService,
    proxyClient: proxyClient,
  );
  final audioRecordingService = AudioRecordingServiceImpl();
  final marketRemoteDataSource = MarketRemoteDataSourceImpl();
  final marketRepository = MarketRepositoryImpl(
    remoteDataSource: marketRemoteDataSource,
  );

  // Seed default categories if empty
  await categoryRepository.initDefaultCategories();

  runApp(
    UangMuApp(
      walletRepository: walletRepository,
      categoryRepository: categoryRepository,
      transactionRepository: transactionRepository,
      settingsRepository: settingsRepository,
      authRepository: authRepository,
      backupService: backupService,
      geminiVoiceService: geminiVoiceService,
      audioRecordingService: audioRecordingService,
      marketRepository: marketRepository,
      enablePinLock: true,
    ),
  );
}

class UangMuApp extends StatelessWidget {
  final WalletRepositoryImpl walletRepository;
  final CategoryRepositoryImpl categoryRepository;
  final TransactionRepositoryImpl transactionRepository;
  final SettingsRepository settingsRepository;
  final AuthRepository? authRepository;
  final FinancialBackupService? backupService;
  final GeminiVoiceService geminiVoiceService;
  final AudioRecordingService audioRecordingService;
  final MarketRepository? marketRepository;
  final bool enablePinLock;

  const UangMuApp({
    super.key,
    required this.walletRepository,
    required this.categoryRepository,
    required this.transactionRepository,
    required this.settingsRepository,
    this.authRepository,
    this.backupService,
    required this.geminiVoiceService,
    required this.audioRecordingService,
    this.marketRepository,
    this.enablePinLock = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeMarketRepo =
        marketRepository ??
        MarketRepositoryImpl(remoteDataSource: MarketRemoteDataSourceImpl());

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<SettingsRepository>.value(value: settingsRepository),
        if (authRepository != null)
          RepositoryProvider<AuthRepository>.value(value: authRepository!),
        if (backupService != null)
          RepositoryProvider<FinancialBackupService>.value(
            value: backupService!,
          ),
        RepositoryProvider<CategoryRepository>.value(value: categoryRepository),
        RepositoryProvider<TransactionRepository>.value(
          value: transactionRepository,
        ),
        RepositoryProvider<GeminiVoiceService>.value(value: geminiVoiceService),
        RepositoryProvider<AudioRecordingService>.value(
          value: audioRecordingService,
        ),
        RepositoryProvider<MarketRepository>.value(value: activeMarketRepo),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<WalletBloc>(
            create: (_) =>
                WalletBloc(walletRepository: walletRepository)
                  ..add(const LoadWalletsEvent()),
          ),
          BlocProvider<TransactionBloc>(
            create: (_) => TransactionBloc(
              transactionRepository: transactionRepository,
              categoryRepository: categoryRepository,
            )..add(const LoadTransactionsEvent()),
          ),
          BlocProvider<VoiceBloc>(
            create: (_) => VoiceBloc(
              recordingService: audioRecordingService,
              geminiVoiceService: geminiVoiceService,
              transactionRepository: transactionRepository,
            ),
          ),
          BlocProvider<MarketBloc>(
            create: (_) =>
                MarketBloc(repository: activeMarketRepo)
                  ..add(const LoadMarketEvent()),
          ),
        ],
        child: MaterialApp(
          title: 'Temansly',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              primary: AppColors.primary,
              secondary: AppColors.primaryDark,
              surface: Colors.white,
            ),
            textTheme: GoogleFonts.plusJakartaSansTextTheme(
              Theme.of(context).textTheme,
            ),
            appBarTheme: const AppBarTheme(
              centerTitle: false,
              elevation: 0,
              scrolledUnderElevation: 0,
            ),
            bottomSheetTheme: const BottomSheetThemeData(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
            ),
          ),
          color:
              WidgetsBinding.instance.platformDispatcher.defaultRouteName ==
                  '/widget-voice'
              ? Colors.transparent
              : null,
          routes: {'/widget-voice': (_) => const WidgetVoiceOverlayScreen()},
          home:
              WidgetsBinding.instance.platformDispatcher.defaultRouteName ==
                  '/widget-voice'
              ? const WidgetVoiceOverlayScreen()
              : (enablePinLock
                    ? _PinGateWrapper(
                        settingsRepository: settingsRepository,
                        authRepository: authRepository,
                      )
                    : MainNavigationScreen(
                        settingsRepository: settingsRepository,
                        authRepository: authRepository,
                      )),
        ),
      ),
    );
  }
}

class _PinGateWrapper extends StatefulWidget {
  final SettingsRepository settingsRepository;
  final AuthRepository? authRepository;

  const _PinGateWrapper({
    required this.settingsRepository,
    this.authRepository,
  });

  @override
  State<_PinGateWrapper> createState() => _PinGateWrapperState();
}

class _PinGateWrapperState extends State<_PinGateWrapper>
    with TickerProviderStateMixin {
  static const _assistantGreeting =
      'Hai, aku asisten keuanganmu, cukup bilang saja, aku yang mencatatnya';

  final _storage = const PinLockStorage();
  bool? _hasPin;
  bool _unlocked = false;
  bool _enteredApp = false;
  late final AnimationController _splashController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  late final AnimationController _buttonController;
  late final Animation<Offset> _buttonSlideAnim;
  late final Animation<double> _buttonFadeAnim;
  late final AnimationController _typingController;
  final GlobalKey<TooltipState> _indonesiaFlagTooltipKey =
      GlobalKey<TooltipState>();
  int _typedCharacters = 0;

  @override
  void initState() {
    super.initState();
    _splashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(
      parent: _splashController,
      curve: Curves.easeOut,
    );
    _scaleAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _splashController, curve: Curves.easeOutBack),
    );
    _splashController.forward();

    _buttonController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _buttonSlideAnim =
        Tween<Offset>(begin: const Offset(0, 0.8), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _buttonController,
            curve: Curves.easeOutCubic,
          ),
        );
    _buttonFadeAnim = CurvedAnimation(
      parent: _buttonController,
      curve: Curves.easeOut,
    );

    _typingController =
        AnimationController(
          vsync: this,
          duration: Duration(milliseconds: _assistantGreeting.length * 42),
        )..addListener(() {
          final nextCharacterCount =
              (_typingController.value * _assistantGreeting.length).floor();
          if (nextCharacterCount != _typedCharacters) {
            setState(() => _typedCharacters = nextCharacterCount);
          }
        });
    _typingController.forward();
    _initGate();
  }

  @override
  void dispose() {
    _typingController.dispose();
    _splashController.dispose();
    _buttonController.dispose();
    super.dispose();
  }

  Future<void> _initGate() async {
    final hasPin = await _storage.hasPin();
    if (mounted) {
      setState(() {
        _hasPin = hasPin;
      });
    }
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      _buttonController.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) {
      return MainNavigationScreen(
        settingsRepository: widget.settingsRepository,
        authRepository: widget.authRepository,
      );
    }
    if (!_enteredApp || _hasPin == null) {
      return Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF38BDF8), Color(0xFF1689D4), Color(0xFF174E9B)],
              stops: [0, 0.58, 1],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 44, sigmaY: 44),
                  child: Stack(
                    children: [
                      Positioned(
                        top: -110,
                        right: -85,
                        child: _splashGlow(330, const [
                          Color(0xFF361064),
                          Color(0x00361064),
                        ]),
                      ),
                      Positioned(
                        top: 210,
                        left: -145,
                        child: _splashGlow(360, const [
                          Color(0xFFFFFFFF),
                          Color(0x00FFFFFF),
                        ]),
                      ),
                      Positioned(
                        right: -120,
                        bottom: 60,
                        child: _splashGlow(340, const [
                          Color(0xFF471586),
                          Color(0x00471586),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final logoWidth = (constraints.maxWidth * 0.38).clamp(
                      124.0,
                      178.0,
                    );
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FadeTransition(
                                      opacity: _fadeAnim,
                                      child: ScaleTransition(
                                        scale: _scaleAnim,
                                        alignment: Alignment.centerLeft,
                                        child: Image.asset(
                                          'assets/images/logo-horizontal.png',
                                          key: const ValueKey(
                                            'startup_horizontal_logo',
                                          ),
                                          width: logoWidth,
                                          fit: BoxFit.contain,
                                          alignment: Alignment.centerLeft,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Tooltip(
                                  key: _indonesiaFlagTooltipKey,
                                  message:
                                      'Maaf saat ini hanya tersedia bahasa indonesia',
                                  triggerMode: TooltipTriggerMode.manual,
                                  preferBelow: false,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'RP',
                                        style: GoogleFonts.plusJakartaSans(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        key: const ValueKey(
                                          'startup_indonesia_flag',
                                        ),
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          _indonesiaFlagTooltipKey.currentState
                                              ?.ensureTooltipVisible();
                                        },
                                        child: Image.asset(
                                          'assets/images/id.png',
                                          width: 34,
                                          height: 24,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(flex: 2),
                          FadeTransition(
                            opacity: _fadeAnim,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Image.asset(
                                  'assets/images/asisten-room.webp',
                                  key: const ValueKey(
                                    'startup_assistant_avatar',
                                  ),
                                  width: 76,
                                  height: 108,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Transform.translate(
                                    offset: const Offset(0, -30),
                                    child: Container(
                                      constraints: const BoxConstraints(
                                        maxWidth: 260,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 14,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.only(
                                          topLeft: Radius.circular(18),
                                          topRight: Radius.circular(18),
                                          bottomLeft: Radius.circular(4),
                                          bottomRight: Radius.circular(18),
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Flexible(
                                            child: Text.rich(
                                              TextSpan(
                                                text: _assistantGreeting
                                                    .substring(
                                                      0,
                                                      _typedCharacters,
                                                    ),
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                      color: const Color(
                                                        0xFF17365F,
                                                      ),
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      height: 1.4,
                                                    ),
                                                children:
                                                    _typedCharacters >=
                                                        _assistantGreeting
                                                            .length
                                                    ? const [
                                                        TextSpan(text: ' 👌'),
                                                      ]
                                                    : const [],
                                              ),
                                              key: const ValueKey(
                                                'startup_assistant_message',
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
                          ),
                          const Spacer(flex: 2),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 28),
                            child: SlideTransition(
                              position: _buttonSlideAnim,
                              child: FadeTransition(
                                opacity: _buttonFadeAnim,
                                child: SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    key: const ValueKey(
                                      'startup_open_app_button',
                                    ),
                                    onPressed: _hasPin == null
                                        ? null
                                        : () {
                                            if (mounted) {
                                              setState(
                                                () => _enteredApp = true,
                                              );
                                            }
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF174E9B),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      elevation: 0,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          'Buka aplikasi',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }
    return PinLockScreen(
      isSetupMode: !_hasPin!,
      storage: _storage,
      onUnlocked: () {
        if (mounted) setState(() => _unlocked = true);
      },
    );
  }

  Widget _splashGlow(double size, List<Color> colors) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: colors),
      ),
    );
  }
}
