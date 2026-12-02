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
}
