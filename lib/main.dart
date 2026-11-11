import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/database/app_database.dart';
import 'features/wallet/data/repositories/wallet_repository_impl.dart';
import 'features/wallet/presentation/bloc/wallet_bloc.dart';
import 'features/wallet/presentation/bloc/wallet_event.dart';
import 'features/dashboard/presentation/screens/dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final database = AppDatabase();
  final walletRepository = WalletRepositoryImpl(database: database);

  runApp(UangMuApp(walletRepository: walletRepository));
}

class UangMuApp extends StatelessWidget {
  final WalletRepositoryImpl walletRepository;

  const UangMuApp({super.key, required this.walletRepository});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<WalletBloc>(
          create: (_) => WalletBloc(walletRepository: walletRepository)..add(const LoadWalletsEvent()),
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
