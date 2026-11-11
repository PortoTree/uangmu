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
import 'features/transaction/presentation/bloc/transaction_bloc.dart';
import 'features/transaction/presentation/bloc/transaction_event.dart';
import 'features/dashboard/presentation/screens/dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  final database = AppDatabase();
  final walletRepository = WalletRepositoryImpl(database: database);
  final categoryRepository = CategoryRepositoryImpl(database: database);
  final transactionRepository = TransactionRepositoryImpl(database: database);

  // Seed default categories if empty
  await categoryRepository.initDefaultCategories();

  runApp(UangMuApp(
    walletRepository: walletRepository,
    categoryRepository: categoryRepository,
    transactionRepository: transactionRepository,
  ));
}

class UangMuApp extends StatelessWidget {
  final WalletRepositoryImpl walletRepository;
  final CategoryRepositoryImpl categoryRepository;
  final TransactionRepositoryImpl transactionRepository;

  const UangMuApp({
    super.key,
    required this.walletRepository,
    required this.categoryRepository,
    required this.transactionRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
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
      ],
      child: MaterialApp(
        title: 'UangMu',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF10B981), // Emerald Green
            primary: const Color(0xFF10B981),
            secondary: const Color(0xFF0F766E),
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
        ),
        home: const DashboardScreen(),
      ),
    );
  }
}
