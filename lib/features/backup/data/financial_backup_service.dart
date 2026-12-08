import 'package:drift/drift.dart';
import 'package:uangmu/core/database/app_database.dart';
import 'package:uangmu/features/backup/data/financial_backup_codec.dart';
import 'package:uangmu/features/reminder/data/services/reminder_storage.dart';

class FinancialBackupRestoreResult {
  final int walletsAdded;
  final int categoriesAdded;
  final int categoryRulesAdded;
  final int transactionsAdded;
  final int remindersAdded;
  final int duplicatesSkipped;
  final int invalidReferencesSkipped;

  const FinancialBackupRestoreResult({
    this.walletsAdded = 0,
    this.categoriesAdded = 0,
    this.categoryRulesAdded = 0,
    this.transactionsAdded = 0,
    this.remindersAdded = 0,
    this.duplicatesSkipped = 0,
    this.invalidReferencesSkipped = 0,
  });
}

class FinancialBackupPreview {
  final int wallets;
  final int categories;
  final int categoryRules;
  final int transactions;
  final int reminders;

  const FinancialBackupPreview({
    required this.wallets,
    required this.categories,
    required this.categoryRules,
    required this.transactions,
    required this.reminders,
  });
}

class FinancialBackupService {
  final AppDatabase database;
  final ReminderStorage reminderStorage;
  final FinancialBackupCodec codec;

  const FinancialBackupService({
    required this.database,
    this.reminderStorage = const ReminderStorage(),
    this.codec = const FinancialBackupCodec(),
  });

  Future<Uint8List> createArchive({required String password}) async {
    final snapshot = await database.transaction(() async {
      final wallets = await database.select(database.wallets).get();
      final categories = await database.select(database.categories).get();
      final categoryRules = await database.select(database.categoryRules).get();
      final transactions = await database.select(database.transactions).get();

      return <String, dynamic>{
        'wallets': wallets
            .map(
              (row) => {
                'id': row.id,
                'name': row.name,
                'type': row.type,
                'balance': row.balance,
                'targetAmount': row.targetAmount,
                'isDefault': row.isDefault,
                'isActive': row.isActive,
                'sortOrder': row.sortOrder,
                'createdAt': row.createdAt.toIso8601String(),
                'updatedAt': row.updatedAt.toIso8601String(),
              },
            )
            .toList(),
        'categories': categories
            .map(
              (row) => {
                'id': row.id,
                'name': row.name,
                'type': row.type,
                'icon': row.icon,
                'isCustom': row.isCustom,
                'createdAt': row.createdAt.toIso8601String(),
              },
            )
            .toList(),
        'categoryRules': categoryRules
            .map(
              (row) => {
                'id': row.id,
                'parentCategoryId': row.parentCategoryId,
                'label': row.label,
                'nominal': row.nominal,
                'period': row.period,
                'type': row.type,
                'isActive': row.isActive,
                'createdAt': row.createdAt.toIso8601String(),
                'updatedAt': row.updatedAt.toIso8601String(),
              },
            )
            .toList(),
        'transactions': transactions
            .map(
              (row) => {
                'id': row.id,
                'walletId': row.walletId,
                'targetWalletId': row.targetWalletId,
                'categoryId': row.categoryId,
                'type': row.type,
                'amount': row.amount,
                'notes': row.notes,
                'transactionDate': row.transactionDate.toIso8601String(),
                'rawVoiceTranscript': row.rawVoiceTranscript,
                'createdAt': row.createdAt.toIso8601String(),
              },
            )
            .toList(),
      };
    });

    snapshot['reminders'] = (await reminderStorage.loadReminders())
        .map((reminder) => reminder.toJson())
        .toList();
    return codec.encrypt({
      'payloadVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      ...snapshot,
    }, password: password);
  }

  Future<FinancialBackupPreview> previewArchive(
    List<int> archive, {
    required String password,
  }) async {
    final payload = await codec.decrypt(archive, password: password);
    if (payload['payloadVersion'] != 1) {
      throw const BackupFormatException('Versi data backup tidak didukung.');
    }
    final wallets = _rows(payload, 'wallets');
    final categories = _rows(payload, 'categories');
    final categoryRules = _rows(payload, 'categoryRules');
    final transactions = _rows(payload, 'transactions');
    final reminders = _rows(payload, 'reminders');
    _validateRows(wallets, 'id', 'name');
    _validateRows(categories, 'id', 'name');
    _validateRows(categoryRules, 'id', 'label');
    _validateRows(transactions, 'id', 'walletId');
    _validateRows(reminders, 'id', 'title');
    for (final row in reminders) {
      ReminderItem.fromJson(row);
    }

    return FinancialBackupPreview(
      wallets: wallets.length,
      categories: categories.length,
      categoryRules: categoryRules.length,
      transactions: transactions.length,
      reminders: reminders.length,
    );
  }

  Future<FinancialBackupRestoreResult> restoreArchive(
    List<int> archive, {
    required String password,
  }) async {
    final payload = await codec.decrypt(archive, password: password);
    if (payload['payloadVersion'] != 1) {
      throw const BackupFormatException('Versi data backup tidak didukung.');
    }
    final wallets = _rows(payload, 'wallets');
    final categories = _rows(payload, 'categories');
    final categoryRules = _rows(payload, 'categoryRules');
    final transactions = _rows(payload, 'transactions');
    final reminders = _rows(payload, 'reminders');
    _validateRows(wallets, 'id', 'name');
    _validateRows(categories, 'id', 'name');
    _validateRows(categoryRules, 'id', 'label');
    _validateRows(transactions, 'id', 'walletId');
    _validateRows(reminders, 'id', 'title');
    final backupReminders = reminders.map(ReminderItem.fromJson).toList();

    var walletsAdded = 0;
    var categoriesAdded = 0;
    var categoryRulesAdded = 0;
    var transactionsAdded = 0;
    var duplicatesSkipped = 0;
    var invalidReferencesSkipped = 0;

    await database.transaction(() async {
      final currentWallets = await database.select(database.wallets).get();
      final walletIds = currentWallets.map((row) => row.id).toSet();
      var hasDefaultWallet = currentWallets.any(
        (row) => row.isDefault && row.isActive,
      );

      for (final row in wallets) {
        final id = _string(row, 'id');
        if (!walletIds.add(id)) {
          duplicatesSkipped++;
          continue;
        }
        final requestedDefault = _boolean(row, 'isDefault', fallback: false);
        final isDefault = requestedDefault && !hasDefaultWallet;
        if (isDefault) hasDefaultWallet = true;
        await database
            .into(database.wallets)
            .insert(
              WalletsCompanion(
                id: Value(id),
                name: Value(_string(row, 'name')),
                type: Value(_string(row, 'type', fallback: 'cash')),
                balance: Value(_number(row, 'balance', fallback: 0)),
                targetAmount: Value(_nullableNumber(row, 'targetAmount')),
                isDefault: Value(isDefault),
                isActive: Value(_boolean(row, 'isActive', fallback: true)),
                sortOrder: Value(_integer(row, 'sortOrder', fallback: 0)),
                syncStatus: const Value('synced'),
                createdAt: Value(_date(row, 'createdAt')),
                updatedAt: Value(_date(row, 'updatedAt')),
              ),
            );
        walletsAdded++;
      }

      final currentCategories = await database
          .select(database.categories)
          .get();
      final categoryIds = currentCategories.map((row) => row.id).toSet();
      for (final row in categories) {
        final id = _string(row, 'id');
        if (!categoryIds.add(id)) {
          duplicatesSkipped++;
          continue;
        }
        await database
            .into(database.categories)
            .insert(
              CategoriesCompanion(
                id: Value(id),
                name: Value(_string(row, 'name')),
                type: Value(_string(row, 'type')),
                icon: Value(_nullableString(row, 'icon')),
                isCustom: Value(_boolean(row, 'isCustom', fallback: true)),
                syncStatus: const Value('synced'),
                createdAt: Value(_date(row, 'createdAt')),
              ),
            );
        categoriesAdded++;
      }

      final currentRules = await database.select(database.categoryRules).get();
      final ruleIds = currentRules.map((row) => row.id).toSet();
      for (final row in categoryRules) {
        final id = _string(row, 'id');
        if (!ruleIds.add(id)) {
          duplicatesSkipped++;
          continue;
        }
        final parentId = _string(row, 'parentCategoryId');
        if (!categoryIds.contains(parentId)) {
          invalidReferencesSkipped++;
          continue;
        }
        await database
            .into(database.categoryRules)
            .insert(
              CategoryRulesCompanion(
                id: Value(id),
                parentCategoryId: Value(parentId),
                label: Value(_string(row, 'label')),
                nominal: Value(_number(row, 'nominal', fallback: 0)),
                period: Value(_string(row, 'period', fallback: 'monthly')),
                type: Value(_string(row, 'type')),
                isActive: Value(_boolean(row, 'isActive', fallback: true)),
                syncStatus: const Value('synced'),
                createdAt: Value(_date(row, 'createdAt')),
                updatedAt: Value(_date(row, 'updatedAt')),
              ),
            );
        categoryRulesAdded++;
      }

      final currentTransactions = await database
          .select(database.transactions)
          .get();
      final transactionIds = currentTransactions.map((row) => row.id).toSet();
      for (final row in transactions) {
        final id = _string(row, 'id');
        if (!transactionIds.add(id)) {
          duplicatesSkipped++;
          continue;
        }
        final walletId = _string(row, 'walletId');
        final targetWalletId = _nullableString(row, 'targetWalletId');
        final categoryId = _nullableString(row, 'categoryId');
        if (!walletIds.contains(walletId) ||
            (targetWalletId != null && !walletIds.contains(targetWalletId)) ||
            (categoryId != null && !categoryIds.contains(categoryId))) {
          invalidReferencesSkipped++;
          continue;
        }
        await database
            .into(database.transactions)
            .insert(
              TransactionsCompanion(
                id: Value(id),
                walletId: Value(walletId),
                targetWalletId: Value(targetWalletId),
                categoryId: Value(categoryId),
                type: Value(_string(row, 'type')),
                amount: Value(_number(row, 'amount')),
                notes: Value(_nullableString(row, 'notes')),
                transactionDate: Value(_date(row, 'transactionDate')),
                rawVoiceTranscript: Value(
                  _nullableString(row, 'rawVoiceTranscript'),
                ),
                syncStatus: const Value('synced'),
                createdAt: Value(_date(row, 'createdAt')),
              ),
            );
        transactionsAdded++;
      }
    });

    final currentReminders = await reminderStorage.loadReminders();
    final reminderIds = currentReminders.map((item) => item.id).toSet();
    final mergedReminders = List<ReminderItem>.from(currentReminders);
    var remindersAdded = 0;
    for (final reminder in backupReminders) {
      final id = reminder.id;
      if (!reminderIds.add(id)) {
        duplicatesSkipped++;
        continue;
      }
      mergedReminders.add(reminder);
      remindersAdded++;
    }
    if (remindersAdded > 0) {
      await reminderStorage.saveReminders(mergedReminders);
    }

    return FinancialBackupRestoreResult(
      walletsAdded: walletsAdded,
      categoriesAdded: categoriesAdded,
      categoryRulesAdded: categoryRulesAdded,
      transactionsAdded: transactionsAdded,
      remindersAdded: remindersAdded,
      duplicatesSkipped: duplicatesSkipped,
      invalidReferencesSkipped: invalidReferencesSkipped,
    );
  }

  List<Map<String, dynamic>> _rows(Map<String, dynamic> payload, String key) {
    final value = payload[key];
    if (value is! List || value.length > 100000) {
      throw BackupFormatException('Bagian "$key" pada backup tidak valid.');
    }
    return value
        .map((item) {
          if (item is! Map<String, dynamic>) {
            throw BackupFormatException('Record pada "$key" tidak valid.');
          }
          return item;
        })
        .toList(growable: false);
  }

  void _validateRows(
    List<Map<String, dynamic>> rows,
    String idKey,
    String requiredKey,
  ) {
    for (final row in rows) {
      if (_nullableString(row, idKey) == null ||
          _nullableString(row, requiredKey) == null) {
        throw const BackupFormatException(
          'Record backup kehilangan data wajib.',
        );
      }
    }
  }

  String _string(Map<String, dynamic> row, String key, {String? fallback}) {
    final value = row[key];
    if (value is String && value.trim().isNotEmpty) return value;
    if (fallback != null) return fallback;
    throw BackupFormatException('Kolom "$key" pada backup tidak valid.');
  }

  String? _nullableString(Map<String, dynamic> row, String key) {
    final value = row[key];
    if (value == null) return null;
    if (value is String) return value;
    throw BackupFormatException('Kolom "$key" pada backup tidak valid.');
  }

  double _number(Map<String, dynamic> row, String key, {double? fallback}) {
    final value = row[key];
    if (value is num && value.isFinite) return value.toDouble();
    if (fallback != null) return fallback;
    throw BackupFormatException('Kolom "$key" pada backup tidak valid.');
  }

  double? _nullableNumber(Map<String, dynamic> row, String key) {
    final value = row[key];
    if (value == null) return null;
    if (value is num && value.isFinite) return value.toDouble();
    throw BackupFormatException('Kolom "$key" pada backup tidak valid.');
  }

  int _integer(Map<String, dynamic> row, String key, {required int fallback}) {
    final value = row[key];
    if (value is int) return value;
    return fallback;
  }

  bool _boolean(
    Map<String, dynamic> row,
    String key, {
    required bool fallback,
  }) {
    final value = row[key];
    if (value is bool) return value;
    return fallback;
  }

  DateTime _date(Map<String, dynamic> row, String key) {
    final value = row[key];
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) return parsed;
    }
    throw BackupFormatException('Tanggal "$key" pada backup tidak valid.');
  }
}
