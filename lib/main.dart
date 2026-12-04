import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/database/app_database.dart';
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

  final voiceParsingService = VoiceParsingService();
  final geminiVoiceService = GeminiVoiceService(
    settingsRepository: settingsRepository,
    parsingService: voiceParsingService,
  );
  final audioRecordingService = AudioRecordingServiceImpl();
  final marketRemoteDataSource = MarketRemoteDataSourceImpl();
  final marketRepository = MarketRepositoryImpl(remoteDataSource: marketRemoteDataSource);

  // Seed default categories if empty
  await categoryRepository.initDefaultCategories();

  runApp(UangMuApp(
    walletRepository: walletRepository,
    categoryRepository: categoryRepository,
    transactionRepository: transactionRepository,
    settingsRepository: settingsRepository,
    geminiVoiceService: geminiVoiceService,
    audioRecordingService: audioRecordingService,
    marketRepository: marketRepository,
    enablePinLock: true,
  ));
}

class UangMuApp extends StatelessWidget {
  final WalletRepositoryImpl walletRepository;
  final CategoryRepositoryImpl categoryRepository;
  final TransactionRepositoryImpl transactionRepository;
  final SettingsRepository settingsRepository;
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
    required this.geminiVoiceService,
    required this.audioRecordingService,
    this.marketRepository,
    this.enablePinLock = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeMarketRepo = marketRepository ??
        MarketRepositoryImpl(
          remoteDataSource: MarketRemoteDataSourceImpl(),
        );

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<SettingsRepository>.value(value: settingsRepository),
        RepositoryProvider<CategoryRepository>.value(value: categoryRepository),
        RepositoryProvider<TransactionRepository>.value(value: transactionRepository),
        RepositoryProvider<GeminiVoiceService>.value(value: geminiVoiceService),
        RepositoryProvider<AudioRecordingService>.value(value: audioRecordingService),
        RepositoryProvider<MarketRepository>.value(value: activeMarketRepo),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<WalletBloc>(
            create: (_) => WalletBloc(walletRepository: walletRepository)..add(const LoadWalletsEvent()),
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
            create: (_) => MarketBloc(
              repository: activeMarketRepo,
            )..add(const LoadMarketEvent()),
          ),
        ],
        child: MaterialApp(
          title: '+UangMu',
          debugShowCheckedModeBanner: false,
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
          color: WidgetsBinding.instance.platformDispatcher.defaultRouteName == '/widget-voice'
              ? Colors.transparent
              : null,
          routes: {
            '/widget-voice': (_) => const WidgetVoiceOverlayScreen(),
          },
          home: WidgetsBinding.instance.platformDispatcher.defaultRouteName == '/widget-voice'
              ? const WidgetVoiceOverlayScreen()
              : (enablePinLock
                  ? _PinGateWrapper(settingsRepository: settingsRepository)
                  : MainNavigationScreen(settingsRepository: settingsRepository)),
        ),
      ),
    );
  }
}

class _PinGateWrapper extends StatefulWidget {
  final SettingsRepository settingsRepository;

  const _PinGateWrapper({required this.settingsRepository});

  @override
  State<_PinGateWrapper> createState() => _PinGateWrapperState();
}

class _PinGateWrapperState extends State<_PinGateWrapper>
    with SingleTickerProviderStateMixin {
  final _storage = const PinLockStorage();
  bool? _hasPin;
  bool _unlocked = false;
  bool _splashDone = false;
  late final AnimationController _splashController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;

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
    _initGate();
  }

  @override
  void dispose() {
    _splashController.dispose();
    super.dispose();
  }

  Future<void> _initGate() async {
    final results = await Future.wait([
      _storage.hasPin(),
      Future.delayed(const Duration(milliseconds: 1300)),
    ]);
    if (mounted) {
      setState(() {
        _hasPin = results[0] as bool;
        _splashDone = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) {
      return MainNavigationScreen(settingsRepository: widget.settingsRepository);
    }
    if (!_splashDone || _hasPin == null) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0EA5E9),
                Color(0xFF0284C7),
                Color(0xFF0F172A),
              ],
            ),
          ),
          child: Center(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: ScaleTransition(
                scale: _scaleAnim,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white,
                        size: 44,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      '+UangMu',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Asisten Keuangan Cerdas',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
}
