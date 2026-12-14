import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'package:csv/csv.dart';

import '../models/models.dart';
import '../providers/finance_provider.dart';
import '../providers/app_settings.dart';

class BackupImportResult {
  const BackupImportResult({
    required this.imported,
    required this.skipped,
    this.unresolvedGoalHistory = 0,
  });

  final int imported;
  final int skipped;
  final int unresolvedGoalHistory;
}

class BackupService {
  BackupService._();

  static const _headers = [
    'Tanggal',
    'Jenis',
    'Kategori',
    'Akun',
    'Nominal',
    'Catatan',
    '_flowly_v2',
  ];

  static String buildCsv(
    FinanceProvider finance, {
    AppSettings? settings,
    List<int>? profilePhotoBytes,
  }) {
    if (settings?.profilePhotoPath != null && profilePhotoBytes == null) {
      throw StateError('Foto profil tidak dapat dicadangkan.');
    }
    final rows = <List<String>>[
      _headers,
      for (final account in finance.accounts)
        [
          '',
          '_akun',
          '',
          _safe(account.name),
          '${account.initialBalance}',
          '',
          '',
        ],
      for (final category in finance.categories)
        [
          '',
          category.type == TxType.income
              ? '_kategori_masuk'
              : '_kategori_keluar',
          _safe(category.name),
          '',
          '',
          '',
          _metadata({
            'iconKey': category.iconKey,
            'colorValue': category.colorValue,
          }),
        ],
      for (final goal in finance.goals)
        [
          goal.targetDate == null ? '' : dateKey(goal.targetDate!),
          '_target',
          _safe(goal.name),
          '',
          '${goal.targetAmount}',
          '',
          _metadata({
            'goalKey': goal.backupKey,
            'iconKey': goal.iconKey,
            'colorValue': goal.colorValue,
          }),
        ],
      for (final budget in finance.budgets)
        [
          '',
          '_anggaran',
          _safe(finance.categoryName(budget.categoryId)),
          '',
          '${budget.amount}',
          '',
          '',
        ],
      for (final rule in finance.recurringRules)
        [
          '',
          '_berulang',
          '',
          '',
          '',
          jsonEncode({
            'type': rule.type.name,
            'amount': rule.amount,
            'account': finance.accountName(rule.accountId),
            'toAccount': finance.accountName(rule.toAccountId),
            'category': finance.categoryName(rule.categoryId),
            'frequency': rule.frequency.name,
            'startDate': dateKey(rule.startDate),
            'nextDate': dateKey(rule.nextDate),
            'dayOfMonth': rule.dayOfMonth,
            'note': rule.note,
            'enabled': rule.enabled,
          }),
          _metadata({'ruleId': rule.id}),
        ],
      for (final transaction in finance.transactions)
        [
          dateKey(transaction.date),
          transaction.type == TxType.income
              ? 'Masuk'
              : transaction.type == TxType.transfer
              ? 'Transfer'
              : 'Keluar',
          _safe(
            transaction.type == TxType.transfer
                ? ''
                : finance.categoryName(transaction.categoryId),
          ),
          _safe(
            transaction.type == TxType.transfer
                ? '${finance.accountName(transaction.accountId)} → '
                      '${finance.accountName(transaction.toAccountId)}'
                : finance.accountName(transaction.accountId),
          ),
          '${transaction.amount}',
          _safe(transaction.note),
          _metadata({
            if (transaction.type == TxType.transfer)
              'fromAccount': finance.accountName(transaction.accountId),
            if (transaction.type == TxType.transfer)
              'toAccount': finance.accountName(transaction.toAccountId),
            if (transaction.recurringRuleId != null)
              'recurringRuleId': transaction.recurringRuleId,
            if (transaction.occurrenceDate != null)
              'occurrenceDate': dateKey(transaction.occurrenceDate!),
          }),
        ],
      for (final deposit in finance.deposits)
        [
          dateKey(deposit.date),
          'Setoran target',
          _safe(finance.goalName(deposit.goalId)),
          _safe(finance.accountName(deposit.accountId)),
          '${deposit.amount}',
          _safe(deposit.note),
          _metadata({'goalKey': finance.goalById(deposit.goalId)?.backupKey}),
        ],
      for (final withdrawal in finance.withdrawals)
        [
          dateKey(withdrawal.date),
          'Penarikan target',
          _safe(finance.goalName(withdrawal.goalId)),
          _safe(finance.accountName(withdrawal.accountId)),
          '${withdrawal.amount}',
          _safe(withdrawal.note),
          _metadata({
            'goalKey': finance.goalById(withdrawal.goalId)?.backupKey,
          }),
        ],
      if (settings != null)
        [
          '',
          '_profil',
          '',
          '',
          '',
          jsonEncode({
            'schema': 3,
            'name': settings.profileName,
            'photoExtension': settings.profilePhotoPath == null
                ? null
                : path.extension(settings.profilePhotoPath!).toLowerCase(),
            'photoBase64': profilePhotoBytes == null
                ? null
                : base64Encode(profilePhotoBytes),
          }),
          '',
        ],
    ];
    return csv.encode(rows);
  }

  static Future<BackupImportResult> importCsv(
    FinanceProvider finance,
    String contents, {
    AppSettings? settings,
    Directory? profileDirectory,
  }) async {
    final rows = csv.decode(contents);
    final header = rows.isEmpty
        ? const <String>[]
        : rows.first.map((cell) => cell.toString()).toList();
    final isVersion2 =
        header.length == _headers.length && header.last == _headers.last;
    if (rows.isEmpty ||
        rows.first.length < 6 ||
        header.take(6).join('|') !=
            'Tanggal|Jenis|Kategori|Akun|Nominal|Catatan') {
      throw const FormatException('Format CSV Flowly tidak dikenali.');
    }
    if (header.length != 6 && !isVersion2) {
      throw const FormatException('Versi metadata CSV Flowly tidak dikenali.');
    }

    // Check the complete file before the first database write. A damaged
    // trailing row must not leave earlier rows imported.
    for (var index = 1; index < rows.length; index++) {
      final row = rows[index].map((cell) => cell.toString()).toList();
      if (row.length != header.length) {
        throw FormatException('Baris backup ${index + 1} tidak lengkap.');
      }
      final type = row[1];
      if (!const {
        '_akun',
        '_kategori_masuk',
        '_kategori_keluar',
        '_target',
        '_anggaran',
        '_berulang',
        '_profil',
        'Masuk',
        'Keluar',
        'Transfer',
        'Setoran target',
        'Penarikan target',
      }.contains(type)) {
        throw FormatException(
          'Jenis data backup tidak dikenal pada baris ${index + 1}.',
        );
      }
      if (isVersion2 && row[6].isNotEmpty && _decodeMetadata(row) == null) {
        throw FormatException('Metadata backup rusak pada baris ${index + 1}.');
      }
      if (const {'_berulang', '_profil'}.contains(type)) {
        try {
          if (jsonDecode(row[5]) is! Map<String, dynamic>) {
            throw const FormatException('Data JSON bukan objek.');
          }
        } on FormatException {
          throw FormatException('Data backup rusak pada baris ${index + 1}.');
        }
      }
      if (const {
        '_akun',
        '_target',
        '_anggaran',
        'Masuk',
        'Keluar',
        'Transfer',
        'Setoran target',
        'Penarikan target',
      }.contains(type)) {
        final amount = int.tryParse(row[4]);
        if (amount == null || (type != '_akun' && amount <= 0)) {
          throw FormatException(
            'Nominal backup tidak valid pada baris ${index + 1}.',
          );
        }
      }
      if (const {
            'Masuk',
            'Keluar',
            'Transfer',
            'Setoran target',
            'Penarikan target',
          }.contains(type) &&
          DateTime.tryParse(row[0]) == null) {
        throw FormatException(
          'Tanggal backup tidak valid pada baris ${index + 1}.',
        );
      }
      if (type == '_target' &&
          row[0].isNotEmpty &&
          DateTime.tryParse(row[0]) == null) {
        throw FormatException(
          'Tanggal target tidak valid pada baris ${index + 1}.',
        );
      }
    }

    var imported = 0;
    var skipped = 0;
    var unresolvedGoalHistory = 0;
    final seenRecords = <String, int>{};
    final existingRecords = <String, int>{};
    final goalIdsByKey = <String, int>{};
    final invalidGoalKeys = <String>{};
    final legacyGoalIdsByName = <String, int>{};
    final legacyGoalNameCounts = <String, int>{};
    final seenLegacyGoalRecords = <String, int>{};
    final recurringIdsBySource = <int, int>{};
    if (!isVersion2) {
      for (final rawRow in rows.skip(1)) {
        if (rawRow.length < 6 || rawRow[1].toString() != '_target') continue;
        final name = _unescape(rawRow[2].toString());
        if (name.isNotEmpty) _count(legacyGoalNameCounts, name);
      }
    }
    for (final transaction in finance.transactions) {
      _count(existingRecords, _transactionKey(transaction));
    }
    for (final deposit in finance.deposits) {
      _count(existingRecords, _depositKey(deposit));
    }
    for (final withdrawal in finance.withdrawals) {
      _count(existingRecords, _withdrawalKey(withdrawal));
    }

    for (var index = 1; index < rows.length; index++) {
      final row = rows[index].map((cell) => cell.toString()).toList();
      if (row.length < 6) {
        skipped++;
        continue;
      }
      final date = row[0];
      final type = row[1];
      final categoryName = _unescape(row[2]);
      final accountField = _unescape(row[3]);
      final amount = int.tryParse(row[4]);
      final note = _unescape(row[5]);
      final metadata = isVersion2 ? _decodeMetadata(row) : null;

      switch (type) {
        case '_akun':
          final initialBalance = int.tryParse(row[4]);
          if (accountField.isEmpty || initialBalance == null) {
            skipped++;
          } else if (finance.accounts.any((a) => a.name == accountField)) {
            final account = finance.accounts.firstWhere(
              (a) => a.name == accountField,
            );
            if (await finance.adoptBackupInitialBalance(
              account,
              initialBalance,
            )) {
              imported++;
            } else {
              skipped++;
            }
          } else {
            final error = await finance.saveAccount(
              Account(name: accountField, initialBalance: initialBalance),
            );
            error == null ? imported++ : skipped++;
          }
          break;
        case '_kategori_masuk':
        case '_kategori_keluar':
          final categoryType = type == '_kategori_masuk'
              ? TxType.income
              : TxType.expense;
          if (categoryName.isEmpty) {
            skipped++;
            break;
          }
          final iconKey = _optionalString(metadata?['iconKey']);
          final colorValue = _optionalInt(metadata?['colorValue']);
          final existingCategory = finance.categories
              .where((c) => c.name == categoryName && c.type == categoryType)
              .firstOrNull;
          if (existingCategory != null) {
            final newIcon = existingCategory.iconKey ?? iconKey;
            final newColor = existingCategory.colorValue ?? colorValue;
            if (newIcon == existingCategory.iconKey &&
                newColor == existingCategory.colorValue) {
              skipped++;
            } else {
              final error = await finance.saveCategory(
                Category(
                  id: existingCategory.id,
                  name: categoryName,
                  type: categoryType,
                  iconKey: newIcon,
                  colorValue: newColor,
                ),
              );
              error == null ? imported++ : skipped++;
            }
          } else {
            final error = await finance.saveCategory(
              Category(
                name: categoryName,
                type: categoryType,
                iconKey: iconKey,
                colorValue: colorValue,
              ),
            );
            error == null ? imported++ : skipped++;
          }
          break;
        case '_target':
          if (categoryName.isEmpty || amount == null) {
            skipped++;
          } else {
            final targetDate = date.isEmpty ? null : DateTime.tryParse(date);
            if (date.isNotEmpty && targetDate == null) {
              skipped++;
              break;
            }
            if (isVersion2) {
              final key = metadata?['goalKey'];
              if (key is! String || key.isEmpty) {
                skipped++;
                break;
              }
              final existing = finance.goals.where(
                (goal) => goal.backupKey == key,
              );
              if (existing.isNotEmpty) {
                final goal = existing.first;
                if (!_sameGoal(goal, categoryName, amount, targetDate)) {
                  invalidGoalKeys.add(key);
                  skipped++;
                  break;
                }
                goalIdsByKey[key] = goal.id!;
                final newIcon =
                    goal.iconKey ?? _optionalString(metadata?['iconKey']);
                final newColor =
                    goal.colorValue ?? _optionalInt(metadata?['colorValue']);
                if (newIcon == goal.iconKey && newColor == goal.colorValue) {
                  skipped++;
                } else {
                  final error = await finance.saveGoal(
                    Goal(
                      id: goal.id,
                      name: goal.name,
                      targetAmount: goal.targetAmount,
                      targetDate: goal.targetDate,
                      backupKey: goal.backupKey,
                      iconKey: newIcon,
                      colorValue: newColor,
                    ),
                  );
                  error == null ? imported++ : skipped++;
                }
                break;
              }
              final error = await finance.saveGoal(
                Goal(
                  name: categoryName,
                  targetAmount: amount,
                  targetDate: targetDate,
                  backupKey: key,
                  iconKey: _optionalString(metadata?['iconKey']),
                  colorValue: _optionalInt(metadata?['colorValue']),
                ),
              );
              if (error != null) {
                skipped++;
                break;
              }
              final saved = finance.goals.firstWhere(
                (goal) => goal.backupKey == key,
              );
              goalIdsByKey[key] = saved.id!;
              imported++;
            } else {
              final goal = Goal(
                name: categoryName,
                targetAmount: amount,
                targetDate: targetDate,
              );
              final key = _goalContentKey(goal);
              final occurrence = (seenLegacyGoalRecords[key] ?? 0) + 1;
              seenLegacyGoalRecords[key] = occurrence;
              final matches = finance.goals
                  .where((existing) => _goalContentKey(existing) == key)
                  .toList();
              if (occurrence <= matches.length) {
                skipped++;
                if ((legacyGoalNameCounts[categoryName] ?? 0) == 1 &&
                    matches.length == 1) {
                  legacyGoalIdsByName[categoryName] = matches.single.id!;
                }
                break;
              }
              final error = await finance.saveGoal(goal);
              if (error != null) {
                skipped++;
                break;
              }
              final saved = finance.goals.firstWhere(
                (existing) =>
                    existing.backupKey != null &&
                    _goalContentKey(existing) == key,
              );
              imported++;
              if ((legacyGoalNameCounts[categoryName] ?? 0) == 1) {
                legacyGoalIdsByName[categoryName] = saved.id!;
              }
            }
          }
          break;
        case '_anggaran':
          final category = _expenseCategory(finance, categoryName);
          if (category == null ||
              amount == null ||
              finance.budgetFor(category.id!) > 0) {
            skipped++;
          } else {
            final error = await finance.saveBudget(
              CategoryBudget(categoryId: category.id!, amount: amount),
            );
            error == null ? imported++ : skipped++;
          }
          break;
        case '_berulang':
          final importedRule = await _importRecurringRule(finance, note);
          final sourceRuleId = metadata?['ruleId'];
          if (sourceRuleId is int && importedRule.id != null) {
            recurringIdsBySource[sourceRuleId] = importedRule.id!;
          }
          importedRule.created ? imported++ : skipped++;
          break;
        case 'Masuk':
        case 'Keluar':
        case 'Transfer':
          if (amount == null || date.isEmpty) {
            skipped++;
            break;
          }
          final transactionDate = DateTime.tryParse(date);
          if (transactionDate == null) {
            skipped++;
            break;
          }
          Account? account;
          Account? toAccount;
          if (type == 'Transfer' && isVersion2) {
            final fromName = metadata?['fromAccount'];
            final toName = metadata?['toAccount'];
            if (fromName is String && toName is String) {
              account = _accountByName(finance, fromName);
              toAccount = _accountByName(finance, toName);
            }
          } else if (type == 'Transfer') {
            final transferAccounts = accountField.split(' → ');
            account = _accountByName(finance, transferAccounts.first);
            if (transferAccounts.length == 2) {
              toAccount = _accountByName(finance, transferAccounts.last);
            }
          } else {
            account = _accountByName(finance, accountField);
          }
          final category = type == 'Transfer'
              ? null
              : _categoryByName(
                  finance,
                  categoryName,
                  type == 'Masuk' ? TxType.income : TxType.expense,
                );
          if (account == null ||
              (type == 'Transfer' && toAccount == null) ||
              (type != 'Transfer' && category == null)) {
            skipped++;
            break;
          }
          final sourceRuleId = metadata?['recurringRuleId'];
          final ruleId = sourceRuleId is int
              ? recurringIdsBySource[sourceRuleId]
              : null;
          final occurrence = metadata?['occurrenceDate'];
          final occurrenceDate = ruleId != null && occurrence is String
              ? DateTime.tryParse(occurrence)
              : null;
          final transaction = AppTransaction(
            type: type == 'Transfer'
                ? TxType.transfer
                : type == 'Masuk'
                ? TxType.income
                : TxType.expense,
            amount: amount,
            accountId: account.id!,
            toAccountId: toAccount?.id,
            categoryId: category?.id,
            recurringRuleId: ruleId,
            occurrenceDate: occurrenceDate,
            date: transactionDate,
            note: note,
          );
          final key = _transactionKey(transaction);
          if (!_shouldInsert(key, seenRecords, existingRecords)) {
            skipped++;
            break;
          }
          final error = await finance.addTransaction(transaction);
          error == null ? imported++ : skipped++;
          break;
        case 'Setoran target':
        case 'Penarikan target':
          if (amount == null || date.isEmpty) {
            skipped++;
            break;
          }
          final transactionDate = DateTime.tryParse(date);
          int? goalId;
          if (isVersion2) {
            final key = metadata?['goalKey'];
            if (key is String && !invalidGoalKeys.contains(key)) {
              goalId =
                  goalIdsByKey[key] ??
                  finance.goals
                      .where((goal) => goal.backupKey == key)
                      .firstOrNull
                      ?.id;
            }
          } else {
            goalId = legacyGoalIdsByName[categoryName];
            if (goalId == null &&
                (legacyGoalNameCounts[categoryName] ?? 0) == 0) {
              final matching = finance.goals
                  .where((goal) => goal.name == categoryName)
                  .toList();
              if (matching.length == 1) goalId = matching.single.id;
            }
          }
          final account = _accountByName(finance, accountField);
          if (transactionDate == null || goalId == null || account == null) {
            skipped++;
            if (transactionDate != null &&
                account != null &&
                (isVersion2 ||
                    (legacyGoalNameCounts[categoryName] ?? 0) > 1 ||
                    finance.goals
                            .where((goal) => goal.name == categoryName)
                            .length >
                        1)) {
              unresolvedGoalHistory++;
            }
            break;
          }
          if (type == 'Setoran target') {
            final deposit = GoalDeposit(
              goalId: goalId,
              accountId: account.id!,
              amount: amount,
              date: transactionDate,
              note: note,
            );
            final key = _depositKey(deposit);
            if (!_shouldInsert(key, seenRecords, existingRecords)) {
              skipped++;
              break;
            }
            final error = await finance.addDeposit(deposit);
            error == null ? imported++ : skipped++;
          } else {
            final withdrawal = GoalWithdrawal(
              goalId: goalId,
              accountId: account.id!,
              amount: amount,
              date: transactionDate,
              note: note,
            );
            final key = _withdrawalKey(withdrawal);
            if (!_shouldInsert(key, seenRecords, existingRecords)) {
              skipped++;
              break;
            }
            final error = await finance.addWithdrawal(withdrawal);
            error == null ? imported++ : skipped++;
          }
          break;
        case '_profil':
          if (settings == null || !isVersion2) {
            skipped++;
          } else if (await _restoreProfile(
            settings,
            note,
            profileDirectory: profileDirectory,
          )) {
            imported++;
          } else {
            skipped++;
          }
          break;
        default:
          skipped++;
      }
    }
    return BackupImportResult(
      imported: imported,
      skipped: skipped,
      unresolvedGoalHistory: unresolvedGoalHistory,
    );
  }

  static Future<({bool created, int? id})> _importRecurringRule(
    FinanceProvider finance,
    String json,
  ) async {
    try {
      final data = jsonDecode(json) as Map<String, dynamic>;
      final type = TxType.values.byName(data['type'] as String);
      final account = _accountByName(finance, data['account'] as String);
      final toAccountName = data['toAccount'] as String?;
      final toAccount = toAccountName == null
          ? null
          : _accountByName(finance, toAccountName);
      final category = type == TxType.transfer
          ? null
          : _categoryByName(finance, data['category'] as String, type);
      if (account == null ||
          (type == TxType.transfer &&
              (toAccount == null || toAccount.id == account.id)) ||
          (type != TxType.transfer && category == null)) {
        return (created: false, id: null);
      }
      final frequency = RecurrenceFrequency.values.byName(
        data['frequency'] as String,
      );
      final rule = RecurringRule(
        type: type,
        amount: data['amount'] as int,
        accountId: account.id!,
        toAccountId: toAccount?.id,
        categoryId: category?.id,
        frequency: frequency,
        startDate: DateTime.parse(data['startDate'] as String),
        nextDate: DateTime.parse(data['nextDate'] as String),
        dayOfMonth: data['dayOfMonth'] as int,
        note: data['note'] as String,
        enabled: data['enabled'] as bool,
      );
      final duplicate = finance.recurringRules.where(
        (existing) =>
            existing.type == rule.type &&
            existing.amount == rule.amount &&
            existing.accountId == rule.accountId &&
            existing.toAccountId == rule.toAccountId &&
            existing.categoryId == rule.categoryId &&
            existing.frequency == rule.frequency &&
            existing.startDate == rule.startDate &&
            existing.nextDate == rule.nextDate &&
            existing.dayOfMonth == rule.dayOfMonth &&
            existing.note == rule.note &&
            existing.enabled == rule.enabled,
      );
      final existing = duplicate.firstOrNull;
      if (existing != null) return (created: false, id: existing.id);
      final before = finance.recurringRules.map((item) => item.id).toSet();
      if (await finance.saveRecurringRule(rule) != null) {
        return (created: false, id: null);
      }
      final added = finance.recurringRules
          .where((item) => !before.contains(item.id))
          .firstOrNull;
      return (created: true, id: added?.id);
    } on FormatException {
      return (created: false, id: null);
    } on ArgumentError {
      return (created: false, id: null);
    } on TypeError {
      return (created: false, id: null);
    }
  }

  static String? _optionalString(Object? value) =>
      value is String ? value : null;

  static int? _optionalInt(Object? value) => value is int ? value : null;

  /// Import profile only; application settings stay on this device.
  static Future<bool> _restoreProfile(
    AppSettings settings,
    String json, {
    Directory? profileDirectory,
  }) async {
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return false;
      data = decoded;
    } on FormatException {
      return false;
    }
    final name = data['name'];
    if (data['schema'] != 3 || name is! String) return false;
    final photoString = data['photoBase64'];
    final extension = data['photoExtension'];
    if (photoString != null &&
        (photoString is! String ||
            photoString.length > 16000000 ||
            !const {'.jpg', '.jpeg', '.png', '.webp'}.contains(extension))) {
      return false;
    }
    List<int>? photoBytes;
    if (photoString is String) {
      try {
        photoBytes = base64Decode(photoString);
      } on FormatException {
        return false;
      }
      if (photoBytes.isEmpty) return false;
    }
    var changed = false;
    if (settings.profileName.isEmpty && name.isNotEmpty) {
      if (!await settings.setProfileName(name)) return false;
      changed = true;
    }
    if (photoBytes == null || settings.profilePhotoPath != null) return changed;
    final directory =
        profileDirectory ?? await getApplicationSupportDirectory();
    final photo = File(
      path.join(
        directory.path,
        'profile_restore_${DateTime.now().microsecondsSinceEpoch}$extension',
      ),
    );
    await photo.writeAsBytes(photoBytes, flush: true);
    if (await settings.setProfilePhotoPath(photo.path)) return true;
    await photo.delete();
    return false;
  }

  static bool _shouldInsert(
    String key,
    Map<String, int> seen,
    Map<String, int> existing,
  ) {
    _count(seen, key);
    return (existing[key] ?? 0) < seen[key]!;
  }

  static void _count(Map<String, int> counts, String key) {
    counts[key] = (counts[key] ?? 0) + 1;
  }

  static String _metadata(Map<String, Object?> values) => jsonEncode(values);

  static Map<String, dynamic>? _decodeMetadata(List<String> row) {
    if (row.length < 7 || row[6].isEmpty) return null;
    try {
      final decoded = jsonDecode(row[6]);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static bool _sameGoal(
    Goal goal,
    String name,
    int amount,
    DateTime? targetDate,
  ) =>
      goal.name == name &&
      goal.targetAmount == amount &&
      (goal.targetDate == null ? null : dateKey(goal.targetDate!)) ==
          (targetDate == null ? null : dateKey(targetDate));

  static String _goalContentKey(Goal goal) => jsonEncode([
    goal.name,
    goal.targetAmount,
    goal.targetDate == null ? null : dateKey(goal.targetDate!),
  ]);

  static String _transactionKey(AppTransaction t) => jsonEncode([
    t.type.name,
    t.amount,
    t.accountId,
    t.toAccountId,
    t.categoryId,
    dateKey(t.date),
    t.note,
  ]);

  static String _depositKey(GoalDeposit d) =>
      jsonEncode([d.goalId, d.accountId, d.amount, dateKey(d.date), d.note]);

  static String _withdrawalKey(GoalWithdrawal w) =>
      jsonEncode([w.goalId, w.accountId, w.amount, dateKey(w.date), w.note]);

  static Account? _accountByName(FinanceProvider finance, String name) {
    for (final account in finance.accounts) {
      if (account.name == name) return account;
    }
    return null;
  }

  static Category? _categoryByName(
    FinanceProvider finance,
    String name,
    TxType type,
  ) {
    for (final category in finance.categories) {
      if (category.name == name && category.type == type) return category;
    }
    return null;
  }

  static Category? _expenseCategory(FinanceProvider finance, String name) =>
      _categoryByName(finance, name, TxType.expense);

  static String _unescape(String value) {
    if (value.startsWith("'") &&
        RegExp(r"^[\u0000-\u0020]*[=+\-@]").hasMatch(value.substring(1))) {
      return value.substring(1);
    }
    return value;
  }

  static String _safe(String value) {
    if (RegExp(r'^[\u0000-\u0020]*[=+\-@]').hasMatch(value) ||
        value.startsWith('\t') ||
        value.startsWith('\r')) {
      return "'$value";
    }
    return value;
  }
}
