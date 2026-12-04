import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uangmu/core/theme/app_colors.dart';
import 'package:uangmu/features/market/presentation/bloc/market_bloc.dart';
import 'package:uangmu/features/market/presentation/bloc/market_event.dart';
import 'package:uangmu/features/market/presentation/screens/market_monitor_screen.dart';

class InvestmentScreen extends StatelessWidget {
  final int initialTabIndex;

  const InvestmentScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Pasar',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
            onPressed: () {
              context.read<MarketBloc>().add(const RefreshMarketEvent());
            },
          ),
        ],
      ),
      body: const MarketMonitorScreen(isEmbedded: true),
    );
  }
}
