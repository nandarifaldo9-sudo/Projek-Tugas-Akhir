import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:projek_tugas_akhir/data/database_helper.dart';
import 'package:projek_tugas_akhir/models/models.dart';
import 'package:projek_tugas_akhir/providers/finance_provider.dart';
import 'package:projek_tugas_akhir/services/backup_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseFactory factory;
  late String databasePath;
  late FinanceProvider finance;
  late DatabaseHelper helper;

  setUpAll(() {
    sqfliteFfiInit();
    factory = databaseFactoryFfi;
  });

  setUp(() async {
    databasePath = path.join(
      await factory.getDatabasesPath(),
      'flowly_features_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    helper = DatabaseHelper(factory: factory, databasePath: databasePath);
    finance = FinanceProvider(database: helper);
    await finance.load();
  });

  tearDown(() async {
    finance.dispose();
    await factory.deleteDatabase(databasePath);
  });

  test('recurring catch-up creates each missed date only once', () async {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day - 14);
    final category = finance.categories.firstWhere(
      (item) => item.type == TxType.expense,
    );
    final account = finance.accounts.first;
    final error = await finance.saveRecurringRule(
      RecurringRule(
        type: TxType.expense,
        amount: 125,
        accountId: account.id!,
        categoryId: category.id,
        frequency: RecurrenceFrequency.weekly,
        startDate: start,
        nextDate: start,
        dayOfMonth: start.day,
        note: 'Tagihan',
      ),
    );

    expect(error, isNull);
    final rule = finance.recurringRules.single;
    expect(
      finance.transactions
          .where((transaction) => transaction.recurringRuleId == rule.id)
          .length,
      3,
    );
    final database = await helper.database;
    expect(
      await DatabaseHelper(
        factory: factory,
        databasePath: databasePath,
      ).materializeDueRecurring(DateTime.now()),
      0,
    );
    expect(
      await database.rawQuery(
        'SELECT occurrence_date FROM transactions '
        'WHERE recurring_rule_id = ?',
        [rule.id],
      ),
      hasLength(3),
    );
  });

  test('daily recurring catch-up creates each missed day only once', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(const Duration(days: 3));
    final category = finance.categories.firstWhere(
      (item) => item.type == TxType.expense,
    );
    final account = finance.accounts.first;
    final error = await finance.saveRecurringRule(
      RecurringRule(
        type: TxType.expense,
        amount: 125,
        accountId: account.id!,
        categoryId: category.id,
        frequency: RecurrenceFrequency.daily,
        startDate: start,
        nextDate: start,
        dayOfMonth: start.day,
        note: 'Pengeluaran harian',
      ),
    );

    expect(error, isNull);
    final rule = finance.recurringRules.single;
    final occurrences = finance.transactions
        .where((transaction) => transaction.recurringRuleId == rule.id)
        .map((transaction) => dateKey(transaction.date));
    expect(
      occurrences,
      unorderedEquals([
        for (var day = 0; day <= 3; day++)
          dateKey(start.add(Duration(days: day))),
      ]),
    );
    expect(rule.nextDate, DateTime(today.year, today.month, today.day + 1));
    expect(await helper.materializeDueRecurring(today), 0);
  });

  test(
    'refreshing due rules updates transactions without restarting',
    () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final category = finance.categories.firstWhere(
        (item) => item.type == TxType.expense,
      );
      final account = finance.accounts.first;
      await helper.saveRecurringRule(
        RecurringRule(
          type: TxType.expense,
          amount: 125,
          accountId: account.id!,
          categoryId: category.id,
          frequency: RecurrenceFrequency.daily,
          startDate: today,
          nextDate: today,
          dayOfMonth: today.day,
        ),
      );

      await finance.processDueRecurring(throughDate: today);

      expect(finance.transactions, hasLength(1));
      expect(
        finance.recurringRules.single.nextDate,
        today.add(const Duration(days: 1)),
      );
    },
  );

  test(
    'recurring rule and due occurrences roll back together on failure',
    () async {
      final database = await helper.database;
      await database.execute('''
      CREATE TRIGGER reject_recurring_occurrences
      BEFORE INSERT ON transactions
      WHEN NEW.recurring_rule_id IS NOT NULL
      BEGIN
        SELECT RAISE(ABORT, 'simulated materialization failure');
      END
    ''');
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final category = finance.categories.firstWhere(
        (item) => item.type == TxType.expense,
      );
      final account = finance.accounts.first;

      final saveError = await finance.saveRecurringRule(
        RecurringRule(
          type: TxType.expense,
          amount: 125,
          accountId: account.id!,
          categoryId: category.id,
          frequency: RecurrenceFrequency.daily,
          startDate: today,
          nextDate: today,
          dayOfMonth: today.day,
        ),
      );

      expect(saveError, 'Gagal menyimpan transaksi berulang.');
      expect(
        await database.rawQuery('SELECT id FROM recurring_rules'),
        isEmpty,
      );
      expect(await database.rawQuery('SELECT id FROM transactions'), isEmpty);

      final disabledRule = RecurringRule(
        type: TxType.expense,
        amount: 125,
        accountId: account.id!,
        categoryId: category.id,
        frequency: RecurrenceFrequency.daily,
        startDate: today,
        nextDate: today,
        dayOfMonth: today.day,
        enabled: false,
      );
      expect(await finance.saveRecurringRule(disabledRule), isNull);
      final savedRule = finance.recurringRules.single;

      final toggleError = await finance.toggleRecurringRule(savedRule, true);

      expect(toggleError, 'Gagal mengubah status transaksi berulang.');
      final persistedRule = await database.query('recurring_rules');
      expect(persistedRule.single['enabled'], 0);
      expect(persistedRule.single['next_date'], dateKey(today));
      expect(await database.rawQuery('SELECT id FROM transactions'), isEmpty);
    },
  );

  test(
    'database errors processing recurring transactions are surfaced',
    () async {
      final failingPath = path.join(
        await factory.getDatabasesPath(),
        'flowly_failing_recurring_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final failingProvider = FinanceProvider(
        database: _FailingRecurringDatabase(
          factory: factory,
          databasePath: failingPath,
        ),
      );
      addTearDown(() async {
        failingProvider.dispose();
        await factory.deleteDatabase(failingPath);
      });

      await failingProvider.load();

      expect(failingProvider.loading, isFalse);
      expect(failingProvider.error, 'Gagal memproses transaksi berulang.');
      expect(failingProvider.accounts, isNotEmpty);
    },
  );

  test('budget warning is recorded once per category and month', () async {
    final category = finance.categories.firstWhere(
      (item) => item.type == TxType.expense,
    );
    final account = finance.accounts.first;
    expect(
      await finance.saveBudget(
        CategoryBudget(categoryId: category.id!, amount: 1000),
      ),
      isNull,
    );
    AppTransaction expense(int amount) => AppTransaction(
      type: TxType.expense,
      amount: amount,
      accountId: account.id!,
      categoryId: category.id,
      date: DateTime.now(),
    );

    expect(await finance.addTransaction(expense(800)), isNull);
    expect(finance.takeBudgetAlerts(), [category.id]);
    expect(await finance.addTransaction(expense(500)), isNull);
    expect(finance.takeBudgetAlerts(), isEmpty);
    expect(finance.spentForCategory(category.id!, DateTime.now()), 1300);
  });

  test('budget warning database failures are surfaced without escaping load', () async {
    final warningPath = path.join(
      await factory.getDatabasesPath(),
      'flowly_failing_budget_warning_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final warningDatabase = _FailingBudgetWarningDatabase(
      factory: factory,
      databasePath: warningPath,
    );
    final warningProvider = FinanceProvider(database: warningDatabase);
    addTearDown(() async {
      warningProvider.dispose();
      await factory.deleteDatabase(warningPath);
    });
    await warningProvider.load();

    final category = warningProvider.categories.firstWhere(
      (item) => item.type == TxType.expense,
    );
    final account = warningProvider.accounts.first;
    expect(
      await warningProvider.saveBudget(
        CategoryBudget(categoryId: category.id!, amount: 100),
      ),
      isNull,
    );
    expect(
      await warningProvider.addTransaction(
        AppTransaction(
          type: TxType.expense,
          amount: 80,
          accountId: account.id!,
          categoryId: category.id,
          date: DateTime.now(),
        ),
      ),
      isNull,
    );
    warningProvider.takeBudgetAlerts();
    warningDatabase.failOnCheck = true;

    await warningProvider.load();

    expect(warningProvider.loading, isFalse);
    expect(warningProvider.error, isNull);
    expect(
      warningProvider.takeBudgetWarningError(),
      'Gagal memeriksa peringatan anggaran.',
    );

    final database = await warningDatabase.database;
    await database.delete('budget_warnings');
    warningDatabase.failOnCheck = false;
    warningDatabase.failOnMark = true;

    await warningProvider.load();

    expect(
      warningProvider.takeBudgetWarningError(),
      'Gagal memeriksa peringatan anggaran.',
    );
  });

  test('withdrawals keep history and prevent negative goal savings', () async {
    final account = finance.accounts.first;
    final goal = Goal(name: 'Dana darurat', targetAmount: 1000);
    expect(await finance.saveGoal(goal), isNull);
    final savedGoal = finance.goals.single;
    final today = DateTime.now();
    final deposit = GoalDeposit(
      goalId: savedGoal.id!,
      accountId: account.id!,
      amount: 500,
      date: today,
    );
    expect(await finance.addDeposit(deposit), isNull);
    final savedDeposit = finance.deposits.single;
    final withdrawal = GoalWithdrawal(
      goalId: savedGoal.id!,
      accountId: account.id!,
      amount: 300,
      date: today,
    );

    expect(await finance.addWithdrawal(withdrawal), isNull);
    final savedWithdrawal = finance.withdrawals.single;
    expect(finance.savedFor(savedGoal.id!), 200);
    expect(finance.balanceOf(account), -200);
    expect(
      await finance.updateDeposit(
        GoalDeposit(
          id: savedDeposit.id,
          goalId: savedGoal.id!,
          accountId: account.id!,
          amount: 200,
          date: today,
        ),
      ),
      contains('riwayat penarikan'),
    );
    expect(
      await finance.updateWithdrawal(
        GoalWithdrawal(
          id: savedWithdrawal.id,
          goalId: savedGoal.id!,
          accountId: account.id!,
          amount: 501,
          date: today,
        ),
      ),
      contains('melebihi saldo target'),
    );
    expect(await finance.deleteWithdrawal(savedWithdrawal.id!), isNull);
    expect(finance.savedFor(savedGoal.id!), 500);
    expect(finance.balanceOf(account), -500);
  });

  test('transaction balance includes goal withdrawals', () async {
    final account = finance.accounts.first;
    final incomeCategory = finance.categories.firstWhere(
      (item) => item.type == TxType.income,
    );
    final expenseCategory = finance.categories.firstWhere(
      (item) => item.type == TxType.expense,
    );
    final today = DateTime.now();
    expect(
      await finance.addTransaction(
        AppTransaction(
          type: TxType.income,
          amount: 1000,
          accountId: account.id!,
          categoryId: incomeCategory.id,
          date: today,
        ),
      ),
      isNull,
    );
    expect(
      await finance.saveGoal(Goal(name: 'Dana darurat', targetAmount: 1000)),
      isNull,
    );
    final goal = finance.goals.single;
    expect(
      await finance.addDeposit(
        GoalDeposit(
          goalId: goal.id!,
          accountId: account.id!,
          amount: 500,
          date: today,
        ),
      ),
      isNull,
    );
    expect(
      await finance.addWithdrawal(
        GoalWithdrawal(
          goalId: goal.id!,
          accountId: account.id!,
          amount: 300,
          date: today,
        ),
      ),
      isNull,
    );
    expect(finance.balanceOf(account), 800);
    expect(finance.balanceBeforeTransaction(account, null), 800);
    expect(
      await finance.addTransaction(
        AppTransaction(
          type: TxType.expense,
          amount: 100,
          accountId: account.id!,
          categoryId: expenseCategory.id,
          date: today,
        ),
      ),
      isNull,
    );
    expect(
      finance.balanceBeforeTransaction(account, finance.transactions.first.id),
      800,
    );
  });

  test('past goal target dates do not show a monthly contribution', () async {
    final today = DateTime.now();
    final goal = Goal(
      id: 1,
      name: 'Target lewat',
      targetAmount: 1000,
      targetDate: DateTime(today.year, today.month, today.day - 1),
    );
    expect(finance.monthlyGoalContribution(goal, from: today), 0);
  });

  test(
    'malformed recurring backup rows are skipped instead of aborting',
    () async {
      const backup =
          'Tanggal,Jenis,Kategori,Akun,Nominal,Catatan\n'
          ',_berulang,,,,'
          '"{""type"":""invalid""}"';

      final result = await BackupService.importCsv(finance, backup);

      expect(result.imported, 0);
      expect(result.skipped, 1);
    },
  );

  test(
    'version 2 backup preserves duplicate goal identities and transfer names',
    () async {
      expect(
        await finance.saveAccount(Account(name: 'Dompet → utama')),
        isNull,
      );
      final sourceAccount = finance.accounts.firstWhere(
        (account) => account.name == 'Dompet → utama',
      );
      final destination = finance.accounts.firstWhere(
        (account) => account.name == 'Bank',
      );
      final category = finance.categories.firstWhere(
        (item) => item.type == TxType.expense,
      );
      expect(
        await finance.saveGoal(Goal(name: 'Dana', targetAmount: 1000)),
        isNull,
      );
      expect(
        await finance.saveGoal(Goal(name: 'Dana', targetAmount: 2000)),
        isNull,
      );
      final firstGoal = finance.goals.firstWhere(
        (goal) => goal.targetAmount == 1000,
      );
      final secondGoal = finance.goals.firstWhere(
        (goal) => goal.targetAmount == 2000,
      );
      expect(
        await finance.addDeposit(
          GoalDeposit(
            goalId: firstGoal.id!,
            accountId: sourceAccount.id!,
            amount: 100,
            date: DateTime.now(),
          ),
        ),
        isNull,
      );
      expect(
        await finance.addDeposit(
          GoalDeposit(
            goalId: secondGoal.id!,
            accountId: sourceAccount.id!,
            amount: 200,
            date: DateTime.now(),
          ),
        ),
        isNull,
      );
      expect(
        await finance.addTransaction(
          AppTransaction(
            type: TxType.transfer,
            amount: 50,
            accountId: sourceAccount.id!,
            toAccountId: destination.id,
            categoryId: null,
            date: DateTime.now(),
          ),
        ),
        isNull,
      );
      final recurring = RecurringRule(
        type: TxType.expense,
        amount: 300,
        accountId: sourceAccount.id!,
        categoryId: category.id,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.now().add(const Duration(days: 1)),
        nextDate: DateTime.now().add(const Duration(days: 1)),
        dayOfMonth: DateTime.now().add(const Duration(days: 1)).day,
        note: 'Tagihan identik',
      );
      expect(await finance.saveRecurringRule(recurring), isNull);
      expect(
        await finance.saveRecurringRule(
          RecurringRule(
            type: recurring.type,
            amount: recurring.amount,
            accountId: recurring.accountId,
            categoryId: recurring.categoryId,
            frequency: recurring.frequency,
            startDate: recurring.startDate,
            nextDate: recurring.nextDate,
            dayOfMonth: recurring.dayOfMonth,
            note: recurring.note,
            enabled: false,
          ),
        ),
        isNull,
      );

      final csv = BackupService.buildCsv(finance);
      expect(csv.split('\r\n').first, endsWith(',_flowly_v2'));
      final targetPath = path.join(
        await factory.getDatabasesPath(),
        'flowly_v2_restore_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final target = FinanceProvider(
        database: DatabaseHelper(factory: factory, databasePath: targetPath),
      );
      addTearDown(() async {
        target.dispose();
        await factory.deleteDatabase(targetPath);
      });
      await target.load();

      final result = await BackupService.importCsv(target, csv);

      expect(result.unresolvedGoalHistory, 0);
      expect(target.goals.where((goal) => goal.name == 'Dana'), hasLength(2));
      expect(
        target.savedFor(
          target.goals.firstWhere((goal) => goal.targetAmount == 1000).id!,
        ),
        100,
      );
      expect(
        target.savedFor(
          target.goals.firstWhere((goal) => goal.targetAmount == 2000).id!,
        ),
        200,
      );
      final restoredTransfer = target.transactions.single;
      expect(restoredTransfer.type, TxType.transfer);
      expect(target.accountName(restoredTransfer.accountId), 'Dompet → utama');
      expect(target.accountName(restoredTransfer.toAccountId), 'Bank');
      expect(target.recurringRules, hasLength(2));
      expect(target.recurringRules.map((rule) => rule.enabled).toSet(), {
        false,
        true,
      });

      final repeated = await BackupService.importCsv(target, csv);
      expect(repeated.imported, 0);
      expect(target.goals.where((goal) => goal.name == 'Dana'), hasLength(2));
      expect(target.deposits, hasLength(2));
      expect(target.transactions, hasLength(1));
      expect(target.recurringRules, hasLength(2));
    },
  );

  test(
    'legacy backup skips histories for duplicate goal names with warning',
    () async {
      final today = dateKey(DateTime.now());
      final targetPath = path.join(
        await factory.getDatabasesPath(),
        'flowly_v1_ambiguous_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final target = FinanceProvider(
        database: DatabaseHelper(factory: factory, databasePath: targetPath),
      );
      addTearDown(() async {
        target.dispose();
        await factory.deleteDatabase(targetPath);
      });
      await target.load();

      final result = await BackupService.importCsv(
        target,
        'Tanggal,Jenis,Kategori,Akun,Nominal,Catatan\n'
        ',_target,Dana,,1000,\n'
        ',_target,Dana,,2000,\n'
        '$today,Setoran target,Dana,Tunai,100,Setoran lama\n',
      );

      expect(result.imported, 2);
      expect(result.skipped, 1);
      expect(result.unresolvedGoalHistory, 1);
      expect(target.goals.where((goal) => goal.name == 'Dana'), hasLength(2));
      expect(target.deposits, isEmpty);
    },
  );

  test(
    'legacy backup still restores history for a uniquely named goal',
    () async {
      final today = dateKey(DateTime.now());
      final targetPath = path.join(
        await factory.getDatabasesPath(),
        'flowly_v1_unique_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final target = FinanceProvider(
        database: DatabaseHelper(factory: factory, databasePath: targetPath),
      );
      addTearDown(() async {
        target.dispose();
        await factory.deleteDatabase(targetPath);
      });
      await target.load();

      final result = await BackupService.importCsv(
        target,
        'Tanggal,Jenis,Kategori,Akun,Nominal,Catatan\n'
        ',_target,Dana darurat,,1000,\n'
        '$today,Setoran target,Dana darurat,Tunai,125,Setoran lama\n',
      );

      expect(result.imported, 2);
      expect(result.skipped, 0);
      expect(result.unresolvedGoalHistory, 0);
      expect(target.savedFor(target.goals.single.id!), 125);
    },
  );

  test(
    'backup CSV restores data and repeated import does not duplicate it',
    () async {
      final sourceAccount = Account(name: 'Dompet');
      expect(await finance.saveAccount(sourceAccount), isNull);
      final account = finance.accounts.firstWhere(
        (item) => item.name == 'Dompet',
      );
      final category = Category(name: 'Kopi', type: TxType.expense);
      expect(await finance.saveCategory(category), isNull);
      final savedCategory = finance.categories.firstWhere(
        (item) => item.name == 'Kopi',
      );
      expect(
        await finance.saveGoal(Goal(name: 'Sepeda', targetAmount: 200000)),
        isNull,
      );
      final goal = finance.goals.single;
      expect(
        await finance.saveBudget(
          CategoryBudget(categoryId: savedCategory.id!, amount: 50000),
        ),
        isNull,
      );
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      expect(
        await finance.saveRecurringRule(
          RecurringRule(
            type: TxType.expense,
            amount: 1000,
            accountId: account.id!,
            categoryId: savedCategory.id,
            frequency: RecurrenceFrequency.monthly,
            startDate: tomorrow,
            nextDate: tomorrow,
            dayOfMonth: tomorrow.day,
            note: 'Kopi langganan',
          ),
        ),
        isNull,
      );
      expect(
        await finance.addTransaction(
          AppTransaction(
            type: TxType.expense,
            amount: 25000,
            accountId: account.id!,
            categoryId: savedCategory.id,
            date: DateTime.now(),
            note: 'Kopi, pagi',
          ),
        ),
        isNull,
      );
      expect(
        await finance.addDeposit(
          GoalDeposit(
            goalId: goal.id!,
            accountId: account.id!,
            amount: 5000,
            date: DateTime.now(),
          ),
        ),
        isNull,
      );

      final csv = BackupService.buildCsv(finance);
      final targetPath = path.join(
        await factory.getDatabasesPath(),
        'flowly_restore_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final target = FinanceProvider(
        database: DatabaseHelper(factory: factory, databasePath: targetPath),
      );
      addTearDown(() async {
        target.dispose();
        await factory.deleteDatabase(targetPath);
      });
      await target.load();

      final firstImport = await BackupService.importCsv(target, csv);
      expect(firstImport.imported, greaterThanOrEqualTo(6));
      expect(target.transactions, hasLength(1));
      expect(target.deposits, hasLength(1));
      expect(target.recurringRules, hasLength(1));
      final restoredCategory = target.categories.firstWhere(
        (item) => item.name == 'Kopi',
      );
      expect(target.budgetFor(restoredCategory.id!), 50000);

      final secondImport = await BackupService.importCsv(target, csv);
      expect(secondImport.imported, 0);
      expect(target.transactions, hasLength(1));
      expect(target.deposits, hasLength(1));
    },
  );

  test(
    'backup restores the opening balance of an unused default account',
    () async {
      final sourceAccount = finance.accounts.firstWhere(
        (account) => account.name == 'Tunai',
      );
      expect(
        await finance.saveAccount(
          Account(
            id: sourceAccount.id,
            name: sourceAccount.name,
            initialBalance: 500000,
          ),
        ),
        isNull,
      );
      final csv = BackupService.buildCsv(finance);
      final targetPath = path.join(
        await factory.getDatabasesPath(),
        'flowly_balance_restore_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      final target = FinanceProvider(
        database: DatabaseHelper(factory: factory, databasePath: targetPath),
      );
      addTearDown(() async {
        target.dispose();
        await factory.deleteDatabase(targetPath);
      });
      await target.load();

      await BackupService.importCsv(target, csv);
      expect(
        target.accounts.firstWhere((a) => a.name == 'Tunai').initialBalance,
        500000,
      );
      expect(target.totalBalance, 500000);

      final repeated = await BackupService.importCsv(target, csv);
      expect(repeated.imported, 0);
      expect(target.totalBalance, 500000);
    },
  );
}

class _FailingRecurringDatabase extends DatabaseHelper {
  _FailingRecurringDatabase({
    required super.factory,
    required super.databasePath,
  });

  @override
  Future<int> materializeDueRecurring(DateTime throughDate) async {
    throw _TestDatabaseException('test failure');
  }
}

class _FailingBudgetWarningDatabase extends DatabaseHelper {
  _FailingBudgetWarningDatabase({
    required super.factory,
    required super.databasePath,
  });

  bool failOnCheck = false;
  bool failOnMark = false;

  @override
  Future<bool> hasBudgetWarning(int categoryId, String month) async {
    if (failOnCheck) {
      throw _TestDatabaseException('simulated warning lookup failure');
    }
    return super.hasBudgetWarning(categoryId, month);
  }

  @override
  Future<void> markBudgetWarning(int categoryId, String month) async {
    if (failOnMark) {
      throw _TestDatabaseException('simulated warning write failure');
    }
    await super.markBudgetWarning(categoryId, month);
  }
}

class _TestDatabaseException extends DatabaseException {
  _TestDatabaseException(super.message);

  @override
  int? getResultCode() => null;

  @override
  Object? get result => null;
}
