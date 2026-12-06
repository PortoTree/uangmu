import 'package:drift/drift.dart';

@DataClassName('WalletEntry')
class Wallets extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  TextColumn get type => text().withDefault(
    const Constant('cash'),
  )(); // cash, bank, ewallet, other, savings
  RealColumn get balance => real().withDefault(const Constant(0.0))();
  RealColumn get targetAmount =>
      real().nullable()(); // Target tabungan opsional
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get syncStatus => text().withDefault(
    const Constant('synced'),
  )(); // synced, pending_sync, pending_delete
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CategoryEntry')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  TextColumn get type => text()(); // income, expense
  TextColumn get icon => text().nullable()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CategoryRuleEntry')
class CategoryRules extends Table {
  TextColumn get id => text()();
  TextColumn get parentCategoryId => text().references(Categories, #id)();
  TextColumn get label => text().withLength(min: 1, max: 100)();
  RealColumn get nominal => real().withDefault(const Constant(0.0))();
  TextColumn get period =>
      text().withDefault(const Constant('monthly'))(); // daily, weekly, monthly
  TextColumn get type => text()(); // income, expense
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TransactionEntry')
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get walletId => text().references(Wallets, #id)();
  TextColumn get targetWalletId => text().nullable().references(Wallets, #id)();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get type => text()(); // income, expense, transfer (Swap/Pindah)
  RealColumn get amount => real()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get transactionDate => dateTime()();
  TextColumn get rawVoiceTranscript => text().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('OfflineVoiceQueueEntry')
class OfflineVoiceQueues extends Table {
  TextColumn get id => text()();
  TextColumn get localAudioPath => text()();
  DateTimeColumn get recordedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get status => text().withDefault(
    const Constant('pending'),
  )(); // pending, processing, failed

  @override
  Set<Column> get primaryKey => {id};
}
