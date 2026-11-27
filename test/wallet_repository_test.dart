import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/wallet/data/repositories/wallet_repository_impl.dart';

void main() {
  late AppDatabase db;
  late WalletRepositoryImpl repository;

  setUp(() {
    // In-memory sqlite database for fast, isolated testing
    db = AppDatabase(NativeDatabase.memory());
    repository = WalletRepositoryImpl(database: db);
  });

  tearDown(() async {
    await db.close();
  });

  test('createWallet should insert wallet and first wallet should be default', () async {
    await repository.createWallet(
      name: 'Dompet Utama',
      type: 'cash',
      initialBalance: 50000,
    );

    final wallets = await repository.getWallets();
    expect(wallets.length, 1);
    expect(wallets.first.name, 'Dompet Utama');
    expect(wallets.first.balance, 50000);
    expect(wallets.first.isDefault, isTrue);
  });

  test('setting new default wallet unsets the previous default wallet', () async {
    await repository.createWallet(name: 'Dompet 1', type: 'cash', initialBalance: 10000);
    await repository.createWallet(name: 'Dompet 2', type: 'bank', initialBalance: 20000);

    var wallets = await repository.getWallets();
    expect(wallets.length, 2);

    final wallet2 = wallets.firstWhere((w) => w.name == 'Dompet 2');
    expect(wallet2.isDefault, isFalse);

    // Set Dompet 2 as default
    await repository.setDefaultWallet(wallet2.id);

    wallets = await repository.getWallets();
    final updatedWallet1 = wallets.firstWhere((w) => w.name == 'Dompet 1');
    final updatedWallet2 = wallets.firstWhere((w) => w.name == 'Dompet 2');

    expect(updatedWallet1.isDefault, isFalse);
    expect(updatedWallet2.isDefault, isTrue);
  });

  test('soft delete should exclude wallet from active wallets', () async {
    await repository.createWallet(name: 'Dompet Hapus', type: 'ewallet', initialBalance: 5000);
    var wallets = await repository.getWallets();
    expect(wallets.length, 1);

    await repository.deleteWallet(wallets.first.id);

    wallets = await repository.getWallets();
    expect(wallets.isEmpty, isTrue);
  });

  test('createWallet with savings type and targetAmount persists correctly', () async {
    await repository.createWallet(
      name: 'Tabungan Nikah',
      type: 'savings',
      initialBalance: 2500000,
      targetAmount: 10000000,
    );

    final wallets = await repository.getWallets();
    expect(wallets.length, 1);
    final wallet = wallets.first;
    expect(wallet.name, 'Tabungan Nikah');
    expect(wallet.type, 'savings');
    expect(wallet.isSavings, isTrue);
    expect(wallet.balance, 2500000);
    expect(wallet.targetAmount, 10000000);
    expect(wallet.savingsProgress, 0.25);
  });
}

