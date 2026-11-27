import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_event.dart';
import 'package:uangmu/features/wallet/presentation/bloc/wallet_state.dart';

void main() {
  late AppDatabase db;
  late WalletRepositoryImpl repository;
  late WalletBloc bloc;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = WalletRepositoryImpl(database: db);
    bloc = WalletBloc(walletRepository: repository);
  });

  tearDown(() async {
    await bloc.close();
    await db.close();
  });

  test('initial state is correct', () {
    expect(bloc.state.status, WalletStatus.initial);
    expect(bloc.state.wallets, isEmpty);
    expect(bloc.state.totalBalance, 0.0);
  });

  test('create wallet emits updated state via stream subscription', () async {
    bloc.add(const CreateWalletEvent(
      name: 'BCA Main',
      type: 'bank',
      initialBalance: 250000,
    ));

    // Wait for stream to deliver update
    await expectLater(
      bloc.stream,
      emitsThrough(
        predicate<WalletState>((state) =>
            state.status == WalletStatus.loaded &&
            state.wallets.length == 1 &&
            state.wallets.first.name == 'BCA Main' &&
            state.totalBalance == 250000),
      ),
    );
  });

  test('create savings wallet with targetAmount emits loaded state with savings wallet', () async {
    bloc.add(const CreateWalletEvent(
      name: 'Tabungan Rumah',
      type: 'savings',
      initialBalance: 5000000,
      targetAmount: 50000000,
    ));

    await expectLater(
      bloc.stream,
      emitsThrough(
        predicate<WalletState>((state) =>
            state.status == WalletStatus.loaded &&
            state.wallets.any((w) =>
                w.name == 'Tabungan Rumah' &&
                w.isSavings &&
                w.targetAmount == 50000000 &&
                w.balance == 5000000)),
      ),
    );
  });
}

