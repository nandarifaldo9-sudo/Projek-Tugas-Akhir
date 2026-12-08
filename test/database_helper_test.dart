import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:projek_tugas_akhir/data/database_helper.dart';
import 'package:projek_tugas_akhir/models/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseFactory factory;
  late String databasePath;

  setUpAll(() {
    sqfliteFfiInit();
    factory = databaseFactoryFfi;
  });

  setUp(() async {
    databasePath = path.join(
      await factory.getDatabasesPath(),
      'flowly_migration_${DateTime.now().microsecondsSinceEpoch}.db',
    );
  });

  tearDown(() async {
    await factory.deleteDatabase(databasePath);
  });

  test('upgrades a version 1 database and reads nullable categories', () async {
    final versionOne = await factory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE accounts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL UNIQUE,
              initial_balance INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE categories (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              type TEXT NOT NULL,
              UNIQUE (name, type)
            )
          ''');
          await db.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              type TEXT NOT NULL,
              amount INTEGER NOT NULL CHECK (amount > 0),
              account_id INTEGER NOT NULL REFERENCES accounts(id),
              to_account_id INTEGER REFERENCES accounts(id),
              category_id INTEGER REFERENCES categories(id),
              date TEXT NOT NULL,
              note TEXT NOT NULL DEFAULT ''
            )
          ''');
          await db.insert('accounts', {'id': 1, 'name': 'Tunai'});
          await db.insert('accounts', {'id': 2, 'name': 'Bank'});
          await db.insert('transactions', {
            'type': 'expense',
            'amount': 100,
            'account_id': 1,
            'category_id': null,
            'date': '2025-03-10',
          });
        },
      ),
    );
    await versionOne.close();

    final helper = DatabaseHelper(factory: factory, databasePath: databasePath);
    final transactions = await helper.getTransactions();
    final db = await helper.database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );

    expect(transactions.single.categoryId, isNull);
    expect(
      tables.map((row) => row['name']),
      containsAll(['goals', 'deposits']),
    );
    expect(await helper.isAccountUsed(2), isFalse);

    await db.insert('transactions', {
      'type': TxType.transfer.name,
      'amount': 25,
      'account_id': 1,
      'to_account_id': 2,
      'category_id': null,
      'date': '2025-03-11',
    });
    expect(await helper.isAccountUsed(2), isTrue);
  });

  test(
    'removes seeded demo data without deleting existing finance data',
    () async {
      final helper = DatabaseHelper(
        factory: factory,
        databasePath: databasePath,
      );
      final accounts = await helper.getAccounts();
      final categories = await helper.getCategories();
      final cash = accounts.firstWhere((account) => account.name == 'Tunai');
      final food = categories.firstWhere(
        (category) => category.name == 'Makanan',
      );
      final existing = AppTransaction(
        type: TxType.expense,
        amount: 42000,
        accountId: cash.id!,
        categoryId: food.id,
        date: DateTime(2026, 12, 8),
        note: 'Transaksi milik pengguna',
      );
      await helper.insertTransaction(existing);

      expect(
        await helper.seedDemoDataIfNeeded(now: DateTime(2026, 12, 8)),
        isTrue,
      );
      expect(
        await helper.seedDemoDataIfNeeded(now: DateTime(2026, 12, 8)),
        isFalse,
      );

      final transactions = await helper.getTransactions();
      final seededTransactions = transactions
          .where((transaction) => transaction.note.startsWith('Contoh:'))
          .toList();
      expect(transactions, hasLength(40));
      expect(seededTransactions, hasLength(39));
      expect(
        transactions.any(
          (transaction) => transaction.note == 'Transaksi milik pengguna',
        ),
        isTrue,
      );
      expect(
        (await helper.getAccounts()).map((account) => account.name),
        containsAll(['Demo Tunai', 'Demo Bank']),
      );
      expect(
        (await helper.getCategories()).map((category) => category.name),
        contains('Contoh Makanan'),
      );
      expect(await helper.getGoals(), hasLength(1));
      expect(await helper.getDeposits(), hasLength(2));
      expect(await helper.getBudgets(), hasLength(5));
      expect(await helper.getRecurringRules(), hasLength(1));

      expect(await helper.removeDemoDataIfSeeded(), isTrue);
      expect(await helper.removeDemoDataIfSeeded(), isFalse);
      expect(
        (await helper.getTransactions()).map((tx) => tx.note),
        ['Transaksi milik pengguna'],
      );
      expect(
        (await helper.getAccounts()).map((account) => account.name),
        ['Tunai', 'Bank'],
      );
      expect(
        (await helper.getCategories()).any(
          (category) => category.name.startsWith('Contoh '),
        ),
        isFalse,
      );
      expect(await helper.getGoals(), isEmpty);
      expect(await helper.getDeposits(), isEmpty);
      expect(await helper.getBudgets(), isEmpty);
      expect(await helper.getRecurringRules(), isEmpty);
    },
  );

  test(
    'version 4 enables daily recurrence and preserves transaction links',
    () async {
      final versionThree = await factory.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 3,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE accounts (
              id INTEGER PRIMARY KEY,
              name TEXT NOT NULL
            )
          ''');
            await db.execute('''
            CREATE TABLE categories (
              id INTEGER PRIMARY KEY,
              name TEXT NOT NULL
            )
          ''');
            await db.execute('''
            CREATE TABLE goals (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              target_amount INTEGER NOT NULL CHECK (target_amount > 0),
              target_date TEXT
            )
          ''');
            await db.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY,
              type TEXT NOT NULL,
              amount INTEGER NOT NULL,
              account_id INTEGER NOT NULL REFERENCES accounts(id),
              to_account_id INTEGER REFERENCES accounts(id),
              category_id INTEGER REFERENCES categories(id),
              date TEXT NOT NULL,
              note TEXT NOT NULL DEFAULT '',
              recurring_rule_id INTEGER
                REFERENCES recurring_rules(id) ON DELETE SET NULL,
              occurrence_date TEXT
            )
          ''');
            await db.execute('''
            CREATE TABLE recurring_rules (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              type TEXT NOT NULL,
              amount INTEGER NOT NULL CHECK (amount > 0),
              account_id INTEGER NOT NULL REFERENCES accounts(id),
              to_account_id INTEGER REFERENCES accounts(id),
              category_id INTEGER REFERENCES categories(id),
              frequency TEXT NOT NULL
                CHECK (frequency IN ('weekly', 'monthly')),
              start_date TEXT NOT NULL,
              next_date TEXT NOT NULL,
              day_of_month INTEGER NOT NULL
                CHECK (day_of_month BETWEEN 1 AND 31),
              note TEXT NOT NULL DEFAULT '',
              enabled INTEGER NOT NULL DEFAULT 1
            )
          ''');
            await db.insert('accounts', {'id': 1, 'name': 'Tunai'});
            await db.insert('categories', {'id': 1, 'name': 'Makanan'});
            await db.insert('recurring_rules', {
              'id': 7,
              'type': 'expense',
              'amount': 100,
              'account_id': 1,
              'category_id': 1,
              'frequency': 'weekly',
              'start_date': '2025-01-01',
              'next_date': '2025-01-08',
              'day_of_month': 1,
            });
            await db.insert('transactions', {
              'id': 9,
              'type': 'expense',
              'amount': 100,
              'account_id': 1,
              'category_id': 1,
              'date': '2025-01-01',
              'recurring_rule_id': 7,
              'occurrence_date': '2025-01-01',
            });
          },
        ),
      );
      await versionThree.close();

      final helper = DatabaseHelper(
        factory: factory,
        databasePath: databasePath,
      );
      final db = await helper.database;
      final rules = await helper.getRecurringRules();
      expect(rules.single.frequency, RecurrenceFrequency.weekly);

      final transactions = await db.query('transactions');
      expect(transactions.single['recurring_rule_id'], 7);

      await helper.saveRecurringRule(
        RecurringRule(
          type: TxType.expense,
          amount: 250,
          accountId: 1,
          categoryId: 1,
          frequency: RecurrenceFrequency.daily,
          startDate: DateTime(2025, 1, 1),
          nextDate: DateTime(2025, 1, 1),
          dayOfMonth: 1,
        ),
      );
      expect(
        (await helper.getRecurringRules()).map((rule) => rule.frequency),
        contains(RecurrenceFrequency.daily),
      );
    },
  );

  test('version 5 backfills goal backup keys without changing goal history', () async {
    final versionFour = await factory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 4,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE accounts (
              id INTEGER PRIMARY KEY,
              name TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE goals (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              target_amount INTEGER NOT NULL,
              target_date TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE deposits (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              goal_id INTEGER NOT NULL REFERENCES goals(id) ON DELETE CASCADE,
              account_id INTEGER NOT NULL REFERENCES accounts(id),
              amount INTEGER NOT NULL,
              date TEXT NOT NULL,
              note TEXT NOT NULL DEFAULT ''
            )
          ''');
          await db.execute('''
            CREATE TABLE goal_withdrawals (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              goal_id INTEGER NOT NULL REFERENCES goals(id) ON DELETE CASCADE,
              account_id INTEGER NOT NULL REFERENCES accounts(id),
              amount INTEGER NOT NULL,
              date TEXT NOT NULL,
              note TEXT NOT NULL DEFAULT ''
            )
          ''');
          await db.insert('accounts', {'id': 3, 'name': 'Tunai'});
          await db.insert('goals', {
            'id': 7,
            'name': 'Dana darurat',
            'target_amount': 5000,
            'target_date': '2027-01-01',
          });
          await db.insert('deposits', {
            'id': 11,
            'goal_id': 7,
            'account_id': 3,
            'amount': 250,
            'date': '2026-12-01',
            'note': 'Riwayat lama',
          });
          await db.insert('goal_withdrawals', {
            'id': 13,
            'goal_id': 7,
            'account_id': 3,
            'amount': 50,
            'date': '2026-12-02',
            'note': 'Penarikan lama',
          });
        },
      ),
    );
    await versionFour.close();

    final helper = DatabaseHelper(factory: factory, databasePath: databasePath);
    final goals = await helper.getGoals();
    final deposits = await helper.getDeposits();
    final withdrawals = await helper.getWithdrawals();

    expect(goals, hasLength(1));
    expect(goals.single.id, 7);
    expect(goals.single.name, 'Dana darurat');
    expect(goals.single.targetAmount, 5000);
    expect(goals.single.backupKey, isNotNull);
    expect(goals.single.backupKey, hasLength(32));
    expect(deposits, hasLength(1));
    expect(deposits.single.id, 11);
    expect(deposits.single.goalId, 7);
    expect(deposits.single.amount, 250);
    expect(withdrawals, hasLength(1));
    expect(withdrawals.single.id, 13);
    expect(withdrawals.single.goalId, 7);
    expect(withdrawals.single.amount, 50);
  });
}
