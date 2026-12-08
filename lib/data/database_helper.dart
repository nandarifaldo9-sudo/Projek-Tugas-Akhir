import 'dart:math';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

class DatabaseHelper {
  static final Random _secureRandom = Random.secure();

  DatabaseHelper({this.factory, this.databasePath});

  static final DatabaseHelper instance = DatabaseHelper._();

  DatabaseHelper._() : factory = null, databasePath = null;

  final DatabaseFactory? factory;
  final String? databasePath;
  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final databaseFactoryInstance = factory ?? databaseFactory;
    final path =
        databasePath ??
        join(await databaseFactoryInstance.getDatabasesPath(), 'flowly.db');
    return databaseFactoryInstance.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS goals (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          target_amount INTEGER NOT NULL CHECK (target_amount > 0),
          target_date TEXT
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS deposits (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          goal_id INTEGER NOT NULL REFERENCES goals(id) ON DELETE CASCADE,
          account_id INTEGER NOT NULL REFERENCES accounts(id),
          amount INTEGER NOT NULL CHECK (amount > 0),
          date TEXT NOT NULL,
          note TEXT NOT NULL DEFAULT ''
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('''
        ALTER TABLE transactions ADD COLUMN recurring_rule_id INTEGER
          REFERENCES recurring_rules(id) ON DELETE SET NULL
      ''');
      await db.execute('''
        ALTER TABLE transactions ADD COLUMN occurrence_date TEXT
      ''');
      await _createFeatureTables(db);
    }
    if (oldVersion < 4) {
      await _migrateRecurringFrequencies(db);
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE goals ADD COLUMN backup_key TEXT');
      final goals = await db.query('goals', columns: ['id']);
      for (final goal in goals) {
        await db.update(
          'goals',
          {'backup_key': _newBackupKey()},
          where: 'id = ?',
          whereArgs: [goal['id']],
        );
      }
      await db.execute(
        'CREATE UNIQUE INDEX goals_backup_key_unique '
        'ON goals(backup_key)',
      );
    }
    if (oldVersion < 6) {
      await _addColumnIfMissing(db, 'categories', 'icon_key', 'TEXT');
      await _addColumnIfMissing(db, 'categories', 'color_value', 'INTEGER');
      await _addColumnIfMissing(db, 'goals', 'icon_key', 'TEXT');
      await _addColumnIfMissing(db, 'goals', 'color_value', 'INTEGER');
    }
    if (oldVersion < 7) {
      await _createAppMetadataTable(db);
    }
  }

  Future<void> _addColumnIfMissing(
    DatabaseExecutor db,
    String table,
    String column,
    String definition,
  ) async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      [table],
    );
    if (tables.isEmpty) return;
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final exists = info.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  static String _newBackupKey() => List.generate(
    16,
    (_) => _secureRandom.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  Future<void> _migrateRecurringFrequencies(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TEMP TABLE recurring_transaction_backup AS
      SELECT id, recurring_rule_id FROM transactions
      WHERE recurring_rule_id IS NOT NULL
    ''');
    await db.execute('''
      CREATE TABLE recurring_rules_new (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        amount INTEGER NOT NULL CHECK (amount > 0),
        account_id INTEGER NOT NULL REFERENCES accounts(id),
        to_account_id INTEGER REFERENCES accounts(id),
        category_id INTEGER REFERENCES categories(id),
        frequency TEXT NOT NULL CHECK (
          frequency IN ('daily', 'weekly', 'monthly')
        ),
        start_date TEXT NOT NULL,
        next_date TEXT NOT NULL,
        day_of_month INTEGER NOT NULL CHECK (day_of_month BETWEEN 1 AND 31),
        note TEXT NOT NULL DEFAULT '',
        enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      INSERT INTO recurring_rules_new (
        id, type, amount, account_id, to_account_id, category_id, frequency,
        start_date, next_date, day_of_month, note, enabled
      )
      SELECT
        id, type, amount, account_id, to_account_id, category_id, frequency,
        start_date, next_date, day_of_month, note, enabled
      FROM recurring_rules
    ''');
    await db.execute('DROP TABLE recurring_rules');
    await db.execute(
      'ALTER TABLE recurring_rules_new RENAME TO recurring_rules',
    );
    await db.execute('''
      UPDATE transactions
      SET recurring_rule_id = (
        SELECT recurring_rule_id FROM recurring_transaction_backup
        WHERE recurring_transaction_backup.id = transactions.id
      )
      WHERE id IN (SELECT id FROM recurring_transaction_backup)
    ''');
    await db.execute('DROP TABLE recurring_transaction_backup');
  }

  Future<void> _onCreate(Database db, int version) async {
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
        icon_key TEXT,
        color_value INTEGER,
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
        note TEXT NOT NULL DEFAULT '',
        recurring_rule_id INTEGER REFERENCES recurring_rules(id) ON DELETE SET NULL,
        occurrence_date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        target_amount INTEGER NOT NULL CHECK (target_amount > 0),
        target_date TEXT,
        backup_key TEXT NOT NULL UNIQUE,
        icon_key TEXT,
        color_value INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE deposits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goal_id INTEGER NOT NULL REFERENCES goals(id) ON DELETE CASCADE,
        account_id INTEGER NOT NULL REFERENCES accounts(id),
        amount INTEGER NOT NULL CHECK (amount > 0),
        date TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT ''
      )
    ''');

    await _createFeatureTables(db);
    await _createAppMetadataTable(db);
    await _seedDefaults(db);
  }

  Future<void> _createAppMetadataTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _seedDefaults(DatabaseExecutor db) async {
    // Data awal: akun Tunai dan Bank, serta kategori bawaan.
    final batch = db.batch();
    for (final name in ['Tunai', 'Bank']) {
      batch.insert('accounts', {'name': name, 'initial_balance': 0});
    }
    const expense = [
      'Makanan',
      'Transport',
      'Belanja',
      'Tagihan',
      'Hiburan',
      'Kesehatan',
      'Pendidikan',
      'Lainnya',
    ];
    const income = ['Gaji', 'Bonus', 'Lainnya'];
    for (final n in expense) {
      batch.insert('categories', {'name': n, 'type': TxType.expense.name});
    }
    for (final n in income) {
      batch.insert('categories', {'name': n, 'type': TxType.income.name});
    }
    await batch.commit(noResult: true);
  }

  Future<bool> seedDemoDataIfNeeded({DateTime? now}) async {
    final database = await this.database;
    final currentDate = now ?? DateTime.now();
    return database.transaction((txn) async {
      final seeded = await txn.query(
        'app_metadata',
        columns: ['key'],
        where: 'key = ?',
        whereArgs: ['demo_data_v1'],
        limit: 1,
      );
      if (seeded.isNotEmpty) return false;

      Future<int> createDemoAccount(String baseName, int initialBalance) async {
        var name = baseName;
        var suffix = 2;
        while ((await txn.query(
          'accounts',
          columns: ['id'],
          where: 'name = ?',
          whereArgs: [name],
          limit: 1,
        )).isNotEmpty) {
          name = '$baseName $suffix';
          suffix++;
        }
        return txn.insert('accounts', {
          'name': name,
          'initial_balance': initialBalance,
        });
      }

      final cashAccountId = await createDemoAccount('Demo Tunai', 3000000);
      final bankAccountId = await createDemoAccount('Demo Bank', 1000000);
      final foodCategoryId = await _createDemoCategory(
        txn,
        'Contoh Makanan',
        TxType.expense,
        'food',
        0xFFEA7B2D,
      );
      final transportCategoryId = await _createDemoCategory(
        txn,
        'Contoh Transport',
        TxType.expense,
        'transport',
        0xFF2F6FED,
      );
      final billsCategoryId = await _createDemoCategory(
        txn,
        'Contoh Tagihan',
        TxType.expense,
        'bills',
        0xFFD99B16,
      );
      final entertainmentCategoryId = await _createDemoCategory(
        txn,
        'Contoh Hiburan',
        TxType.expense,
        'entertainment',
        0xFFE45B64,
      );
      final shoppingCategoryId = await _createDemoCategory(
        txn,
        'Contoh Belanja',
        TxType.expense,
        'shopping',
        0xFF7C5DFA,
      );
      final salaryCategoryId = await _createDemoCategory(
        txn,
        'Contoh Gaji',
        TxType.income,
        'salary',
        0xFF16A36A,
      );

      for (var monthIndex = 0; monthIndex < 6; monthIndex++) {
        final month = DateTime(
          currentDate.year,
          currentDate.month - 5 + monthIndex,
          1,
        );
        final incomeDate = _sampleDate(currentDate, month, 1);
        await _insertDemoTransaction(
          txn,
          type: TxType.income,
          amount: 6000000 + monthIndex * 100000,
          accountId: bankAccountId,
          categoryId: salaryCategoryId,
          date: incomeDate,
          note: 'Contoh: Gaji bulanan',
        );

        final expenses = <(int, int, int, String)>[
          (foodCategoryId, 180000 + monthIndex * 30000, 4, 'Makan'),
          (transportCategoryId, 120000 + monthIndex * 20000, 7, 'Transportasi'),
          (billsCategoryId, 650000 + monthIndex * 70000, 10, 'Tagihan'),
          (entertainmentCategoryId, 80000 + monthIndex * 25000, 14, 'Hiburan'),
          (shoppingCategoryId, 140000 + monthIndex * 50000, 18, 'Belanja'),
        ];
        for (final (categoryId, amount, day, label) in expenses) {
          await _insertDemoTransaction(
            txn,
            type: TxType.expense,
            amount: amount,
            accountId: bankAccountId,
            categoryId: categoryId,
            date: _sampleDate(currentDate, month, day),
            note: 'Contoh: $label',
          );
        }
      }

      final currentMonth = DateTime(currentDate.year, currentDate.month);
      await _insertDemoTransaction(
        txn,
        type: TxType.expense,
        amount: 50000,
        accountId: bankAccountId,
        categoryId: foodCategoryId,
        date: _sampleDate(currentDate, currentMonth, currentDate.day),
        note: 'Contoh: Kopi dan sarapan',
      );
      await _insertDemoTransaction(
        txn,
        type: TxType.expense,
        amount: 120000,
        accountId: bankAccountId,
        categoryId: shoppingCategoryId,
        date: _sampleDate(currentDate, currentMonth, currentDate.day - 1),
        note: 'Contoh: Belanja mingguan',
      );
      await _insertDemoTransaction(
        txn,
        type: TxType.transfer,
        amount: 500000,
        accountId: bankAccountId,
        toAccountId: cashAccountId,
        date: _sampleDate(currentDate, currentMonth, currentDate.day - 2),
        note: 'Contoh: Isi saldo tunai',
      );

      for (final (categoryId, amount) in [
        (foodCategoryId, 500000),
        (transportCategoryId, 300000),
        (billsCategoryId, 1400000),
        (entertainmentCategoryId, 300000),
        (shoppingCategoryId, 700000),
      ]) {
        await txn.insert('category_budgets', {
          'category_id': categoryId,
          'amount': amount,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      final goalId = await txn.insert('goals', {
        'name': 'Demo - Dana Darurat',
        'target_amount': 12000000,
        'target_date': dateKey(
          DateTime(currentDate.year + 1, currentDate.month, currentDate.day),
        ),
        'backup_key': _newBackupKey(),
        'icon_key': 'emergency',
        'color_value': 0xFFE45B64,
      });
      await txn.insert('deposits', {
        'goal_id': goalId,
        'account_id': cashAccountId,
        'amount': 2500000,
        'date': dateKey(_sampleDate(currentDate, currentMonth, 2)),
        'note': 'Contoh: Setoran awal',
      });
      await txn.insert('deposits', {
        'goal_id': goalId,
        'account_id': cashAccountId,
        'amount': 600000,
        'date': dateKey(
          _sampleDate(
            currentDate,
            DateTime(currentDate.year, currentDate.month - 1),
            20,
          ),
        ),
        'note': 'Contoh: Setoran rutin',
      });

      await txn.insert('recurring_rules', {
        'type': TxType.expense.name,
        'amount': 150000,
        'account_id': bankAccountId,
        'category_id': billsCategoryId,
        'frequency': RecurrenceFrequency.monthly.name,
        'start_date': dateKey(currentMonth),
        'next_date': dateKey(DateTime(currentDate.year, currentDate.month + 1)),
        'day_of_month': 1,
        'note': 'Contoh: Tagihan bulanan',
        'enabled': 1,
      });
      await txn.insert('app_metadata', {
        'key': 'demo_data_v1',
        'value': dateKey(currentDate),
      });
      return true;
    });
  }

  Future<int> _createDemoCategory(
    DatabaseExecutor db,
    String name,
    TxType type,
    String iconKey,
    int colorValue,
  ) async {
    final matches = await db.query(
      'categories',
      columns: ['id'],
      where: 'name = ? AND type = ?',
      whereArgs: [name, type.name],
      limit: 1,
    );
    if (matches.isNotEmpty) return matches.first['id'] as int;
    return db.insert('categories', {
      'name': name,
      'type': type.name,
      'icon_key': iconKey,
      'color_value': colorValue,
    });
  }

  Future<bool> removeDemoDataIfSeeded() async {
    final db = await database;
    return db.transaction((txn) async {
      final marker = await txn.query(
        'app_metadata',
        columns: ['key'],
        where: 'key = ?',
        whereArgs: ['demo_data_v1'],
        limit: 1,
      );
      if (marker.isEmpty) return false;

      const demoCategories = <String, (String, int, int)>{
        'Contoh Makanan': ('food', 0xFFEA7B2D, 500000),
        'Contoh Transport': ('transport', 0xFF2F6FED, 300000),
        'Contoh Tagihan': ('bills', 0xFFD99B16, 1400000),
        'Contoh Hiburan': ('entertainment', 0xFFE45B64, 300000),
        'Contoh Belanja': ('shopping', 0xFF7C5DFA, 700000),
        'Contoh Gaji': ('salary', 0xFF16A36A, 0),
      };
      final demoCategoryIds = <int>{};
      for (final entry in demoCategories.entries) {
        final rows = await txn.query(
          'categories',
          columns: ['id', 'icon_key', 'color_value'],
          where: 'name = ?',
          whereArgs: [entry.key],
          limit: 1,
        );
        if (rows.isEmpty ||
            rows.single['icon_key'] != entry.value.$1 ||
            rows.single['color_value'] != entry.value.$2) {
          continue;
        }
        final categoryId = rows.single['id'] as int;
        demoCategoryIds.add(categoryId);
        final budget = entry.value.$3;
        if (budget > 0) {
          await txn.delete(
            'category_budgets',
            where: 'category_id = ? AND amount = ?',
            whereArgs: [categoryId, budget],
          );
        }
      }

      final demoTransactions = await txn.query(
        'transactions',
        columns: ['account_id', 'to_account_id'],
        where: "note LIKE 'Contoh:%'",
      );
      final demoAccountIds = <int>{};
      for (final transaction in demoTransactions) {
        demoAccountIds.add(transaction['account_id'] as int);
        final toAccountId = transaction['to_account_id'] as int?;
        if (toAccountId != null) demoAccountIds.add(toAccountId);
      }
      await txn.delete('transactions', where: "note LIKE 'Contoh:%'");

      final recurringRules = await txn.query(
        'recurring_rules',
        columns: ['account_id', 'to_account_id'],
        where: 'note = ?',
        whereArgs: ['Contoh: Tagihan bulanan'],
      );
      for (final rule in recurringRules) {
        demoAccountIds.add(rule['account_id'] as int);
        final toAccountId = rule['to_account_id'] as int?;
        if (toAccountId != null) demoAccountIds.add(toAccountId);
      }
      await txn.delete(
        'recurring_rules',
        where: 'note = ?',
        whereArgs: ['Contoh: Tagihan bulanan'],
      );

      final demoGoals = await txn.query(
        'goals',
        columns: ['id'],
        where: 'name = ?',
        whereArgs: ['Demo - Dana Darurat'],
      );
      for (final goal in demoGoals) {
        final goalId = goal['id'] as int;
        final deposits = await txn.query(
          'deposits',
          columns: ['account_id'],
          where: 'goal_id = ? AND note LIKE ?',
          whereArgs: [goalId, 'Contoh:%'],
        );
        for (final deposit in deposits) {
          demoAccountIds.add(deposit['account_id'] as int);
        }
        await txn.delete(
          'deposits',
          where: 'goal_id = ? AND note LIKE ?',
          whereArgs: [goalId, 'Contoh:%'],
        );
        final remainingDeposits = await txn.query(
          'deposits',
          columns: ['id'],
          where: 'goal_id = ?',
          whereArgs: [goalId],
          limit: 1,
        );
        final remainingWithdrawals = await txn.query(
          'goal_withdrawals',
          columns: ['id'],
          where: 'goal_id = ?',
          whereArgs: [goalId],
          limit: 1,
        );
        if (remainingDeposits.isEmpty && remainingWithdrawals.isEmpty) {
          await txn.delete('goals', where: 'id = ?', whereArgs: [goalId]);
        }
      }

      for (final categoryId in demoCategoryIds) {
        final references = await txn.rawQuery(
          '''
          SELECT
            (SELECT COUNT(*) FROM transactions WHERE category_id = ?) +
            (SELECT COUNT(*) FROM category_budgets WHERE category_id = ?) +
            (SELECT COUNT(*) FROM recurring_rules WHERE category_id = ?) AS count
          ''',
          [categoryId, categoryId, categoryId],
        );
        if (references.single['count'] == 0) {
          await txn.delete(
            'categories',
            where: 'id = ?',
            whereArgs: [categoryId],
          );
        }
      }

      for (final accountId in demoAccountIds) {
        final rows = await txn.query(
          'accounts',
          columns: ['name', 'initial_balance'],
          where: 'id = ?',
          whereArgs: [accountId],
          limit: 1,
        );
        if (rows.isEmpty) continue;
        final name = rows.single['name'] as String;
        final expectedBalance = name.startsWith('Demo Tunai')
            ? 3000000
            : name.startsWith('Demo Bank')
            ? 1000000
            : null;
        if (expectedBalance == null ||
            rows.single['initial_balance'] != expectedBalance) {
          continue;
        }
        final references = await txn.rawQuery(
          '''
          SELECT
            (SELECT COUNT(*) FROM transactions
              WHERE account_id = ? OR to_account_id = ?) +
            (SELECT COUNT(*) FROM deposits WHERE account_id = ?) +
            (SELECT COUNT(*) FROM goal_withdrawals WHERE account_id = ?) +
            (SELECT COUNT(*) FROM recurring_rules
              WHERE account_id = ? OR to_account_id = ?) AS count
          ''',
          [
            accountId,
            accountId,
            accountId,
            accountId,
            accountId,
            accountId,
          ],
        );
        if (references.single['count'] == 0) {
          await txn.delete('accounts', where: 'id = ?', whereArgs: [accountId]);
        }
      }

      await txn.delete(
        'app_metadata',
        where: 'key = ?',
        whereArgs: ['demo_data_v1'],
      );
      return true;
    });
  }

  Future<void> _insertDemoTransaction(
    DatabaseExecutor db, {
    required TxType type,
    required int amount,
    required int accountId,
    required DateTime date,
    required String note,
    int? categoryId,
    int? toAccountId,
  }) async {
    await db.insert('transactions', {
      'type': type.name,
      'amount': amount,
      'account_id': accountId,
      'to_account_id': toAccountId,
      'category_id': categoryId,
      'date': dateKey(date),
      'note': note,
    });
  }

  static DateTime _sampleDate(DateTime now, DateTime month, int requestedDay) {
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    var day = requestedDay.clamp(1, lastDay).toInt();
    if (month.year == now.year && month.month == now.month) {
      day = day.clamp(1, now.day).toInt();
    }
    return DateTime(month.year, month.month, day);
  }

  Future<void> deleteAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in const [
        'budget_warnings',
        'category_budgets',
        'goal_withdrawals',
        'deposits',
        'goals',
        'transactions',
        'recurring_rules',
        'categories',
        'accounts',
      ]) {
        await txn.delete(table);
      }
      await txn.delete('sqlite_sequence');
      await _seedDefaults(txn);
    });
  }

  Future<void> _createFeatureTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS category_budgets (
        category_id INTEGER PRIMARY KEY REFERENCES categories(id) ON DELETE CASCADE,
        amount INTEGER NOT NULL CHECK (amount > 0)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budget_warnings (
        category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE CASCADE,
        month TEXT NOT NULL,
        PRIMARY KEY (category_id, month)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS recurring_rules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        amount INTEGER NOT NULL CHECK (amount > 0),
        account_id INTEGER NOT NULL REFERENCES accounts(id),
        to_account_id INTEGER REFERENCES accounts(id),
        category_id INTEGER REFERENCES categories(id),
        frequency TEXT NOT NULL CHECK (
          frequency IN ('daily', 'weekly', 'monthly')
        ),
        start_date TEXT NOT NULL,
        next_date TEXT NOT NULL,
        day_of_month INTEGER NOT NULL CHECK (day_of_month BETWEEN 1 AND 31),
        note TEXT NOT NULL DEFAULT '',
        enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS recurring_occurrence_unique
      ON transactions(recurring_rule_id, occurrence_date)
      WHERE recurring_rule_id IS NOT NULL AND occurrence_date IS NOT NULL
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS goal_withdrawals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goal_id INTEGER NOT NULL REFERENCES goals(id) ON DELETE CASCADE,
        account_id INTEGER NOT NULL REFERENCES accounts(id),
        amount INTEGER NOT NULL CHECK (amount > 0),
        date TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  // ---------- Accounts ----------

  Future<List<Account>> getAccounts() async {
    final db = await database;
    final rows = await db.query('accounts', orderBy: 'id');
    return rows.map(Account.fromMap).toList();
  }

  Future<int> insertAccount(Account a) async {
    final db = await database;
    return db.insert('accounts', a.toMap());
  }

  Future<int> updateAccount(Account a) async {
    final db = await database;
    return db.update('accounts', a.toMap(), where: 'id = ?', whereArgs: [a.id]);
  }

  Future<bool> isAccountUsed(int id) async {
    final db = await database;
    final txCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM transactions '
            'WHERE account_id = ? OR to_account_id = ?',
            [id, id],
          ),
        ) ??
        0;
    if (txCount > 0) return true;
    final depCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM deposits WHERE account_id = ?',
            [id],
          ),
        ) ??
        0;
    if (depCount > 0) return true;
    final withdrawalCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM goal_withdrawals WHERE account_id = ?',
            [id],
          ),
        ) ??
        0;
    if (withdrawalCount > 0) return true;
    final ruleCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM recurring_rules '
            'WHERE account_id = ? OR to_account_id = ?',
            [id, id],
          ),
        ) ??
        0;
    return ruleCount > 0;
  }

  Future<int> deleteAccount(int id) async {
    final db = await database;
    return db.delete('accounts', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Categories ----------

  Future<List<Category>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'id');
    return rows.map(Category.fromMap).toList();
  }

  Future<int> insertCategory(Category c) async {
    final db = await database;
    return db.insert('categories', c.toMap());
  }

  Future<int> updateCategory(Category c) async {
    final db = await database;
    return db.update(
      'categories',
      c.toMap(),
      where: 'id = ?',
      whereArgs: [c.id],
    );
  }

  Future<bool> isCategoryUsed(int id) async {
    final db = await database;
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM transactions WHERE category_id = ?',
            [id],
          ),
        ) ??
        0;
    if (count > 0) return true;
    final budgetCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM category_budgets WHERE category_id = ?',
            [id],
          ),
        ) ??
        0;
    if (budgetCount > 0) return true;
    final ruleCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM recurring_rules WHERE category_id = ?',
            [id],
          ),
        ) ??
        0;
    return ruleCount > 0;
  }

  Future<int> deleteCategory(int id) async {
    final db = await database;
    return db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Transactions ----------

  Future<List<AppTransaction>> getTransactions() async {
    final db = await database;
    final rows = await db.query('transactions', orderBy: 'date DESC, id DESC');
    return rows.map(AppTransaction.fromMap).toList();
  }

  Future<int> insertTransaction(AppTransaction t) async {
    final db = await database;
    return db.insert('transactions', t.toMap());
  }

  Future<int> updateTransaction(AppTransaction t) async {
    final db = await database;
    return db.update(
      'transactions',
      t.toMap(),
      where: 'id = ?',
      whereArgs: [t.id],
    );
  }

  Future<int> deleteTransaction(int id) async {
    final db = await database;
    return db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Goals ----------

  Future<List<Goal>> getGoals() async {
    final db = await database;
    final rows = await db.query('goals', orderBy: 'id DESC');
    return rows.map(Goal.fromMap).toList();
  }

  Future<int> insertGoal(Goal g) async {
    final db = await database;
    final values = g.toMap();
    values['backup_key'] ??= _newBackupKey();
    return db.insert('goals', values);
  }

  Future<int> updateGoal(Goal g) async {
    final db = await database;
    final values = g.toMap();
    if (g.backupKey == null) {
      final rows = await db.query(
        'goals',
        columns: ['backup_key'],
        where: 'id = ?',
        whereArgs: [g.id],
      );
      if (rows.isEmpty) return 0;
      values['backup_key'] = rows.first['backup_key'] ?? _newBackupKey();
    }
    return db.update('goals', values, where: 'id = ?', whereArgs: [g.id]);
  }

  Future<int> deleteGoal(int id) async {
    final db = await database;
    return db.delete('goals', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> restoreGoal(
    Goal goal,
    List<GoalDeposit> goalDeposits, [
    List<GoalWithdrawal> goalWithdrawals = const [],
  ]) async {
    final db = await database;
    await db.transaction((txn) async {
      final goalValues = goal.toMap();
      goalValues['backup_key'] ??= _newBackupKey();
      await txn.insert('goals', goalValues);
      for (final deposit in goalDeposits) {
        await txn.insert('deposits', deposit.toMap());
      }
      for (final withdrawal in goalWithdrawals) {
        await txn.insert('goal_withdrawals', withdrawal.toMap());
      }
    });
  }

  // ---------- Deposits ----------

  Future<List<GoalDeposit>> getDeposits() async {
    final db = await database;
    final rows = await db.query('deposits', orderBy: 'date DESC, id DESC');
    return rows.map(GoalDeposit.fromMap).toList();
  }

  Future<int> insertDeposit(GoalDeposit d) async {
    final db = await database;
    return db.insert('deposits', d.toMap());
  }

  Future<int> updateDeposit(GoalDeposit d) async {
    final db = await database;
    return db.update('deposits', d.toMap(), where: 'id = ?', whereArgs: [d.id]);
  }

  Future<int> deleteDeposit(int id) async {
    final db = await database;
    return db.delete('deposits', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<GoalWithdrawal>> getWithdrawals() async {
    final db = await database;
    final rows = await db.query(
      'goal_withdrawals',
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(GoalWithdrawal.fromMap).toList();
  }

  Future<int> insertWithdrawal(GoalWithdrawal w) async {
    final db = await database;
    return db.insert('goal_withdrawals', w.toMap());
  }

  Future<int> updateWithdrawal(GoalWithdrawal w) async {
    final db = await database;
    return db.update(
      'goal_withdrawals',
      w.toMap(),
      where: 'id = ?',
      whereArgs: [w.id],
    );
  }

  Future<int> deleteWithdrawal(int id) async {
    final db = await database;
    return db.delete('goal_withdrawals', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<CategoryBudget>> getBudgets() async {
    final db = await database;
    final rows = await db.query('category_budgets', orderBy: 'category_id');
    return rows.map(CategoryBudget.fromMap).toList();
  }

  Future<void> saveBudget(CategoryBudget budget) async {
    final db = await database;
    await db.insert(
      'category_budgets',
      budget.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBudget(int categoryId) async {
    final db = await database;
    await db.delete(
      'category_budgets',
      where: 'category_id = ?',
      whereArgs: [categoryId],
    );
  }

  Future<bool> hasBudgetWarning(int categoryId, String month) async {
    final db = await database;
    final rows = await db.query(
      'budget_warnings',
      where: 'category_id = ? AND month = ?',
      whereArgs: [categoryId, month],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> markBudgetWarning(int categoryId, String month) async {
    final db = await database;
    await db.insert('budget_warnings', {
      'category_id': categoryId,
      'month': month,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<RecurringRule>> getRecurringRules() async {
    final db = await database;
    final rows = await db.query('recurring_rules', orderBy: 'id DESC');
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<int> saveRecurringRule(RecurringRule rule) async {
    final db = await database;
    return _saveRecurringRule(db, rule);
  }

  Future<int> saveRecurringRuleAndMaterializeDue(
    RecurringRule rule,
    DateTime throughDate,
  ) async {
    final db = await database;
    return db.transaction((txn) async {
      final saved = await _saveRecurringRule(txn, rule);
      if (rule.id != null && saved == 0) return 0;
      await _materializeDueRecurring(txn, throughDate);
      return saved;
    });
  }

  Future<int> _saveRecurringRule(
    DatabaseExecutor executor,
    RecurringRule rule,
  ) async {
    if (rule.id == null) {
      return executor.insert('recurring_rules', rule.toMap());
    }
    return executor.update(
      'recurring_rules',
      rule.toMap(),
      where: 'id = ?',
      whereArgs: [rule.id],
    );
  }

  Future<int> deleteRecurringRule(int id) async {
    final db = await database;
    return db.delete('recurring_rules', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> materializeDueRecurring(DateTime throughDate) async {
    final db = await database;
    return db.transaction((txn) => _materializeDueRecurring(txn, throughDate));
  }

  Future<int> _materializeDueRecurring(
    DatabaseExecutor executor,
    DateTime throughDate,
  ) async {
    final rows = await executor.query(
      'recurring_rules',
      where: 'enabled = 1',
      orderBy: 'id',
    );
    var inserted = 0;
    final through = DateTime(
      throughDate.year,
      throughDate.month,
      throughDate.day,
    );
    for (final row in rows) {
      var rule = RecurringRule.fromMap(row);
      while (!_dateOnly(rule.nextDate).isAfter(through)) {
        final occurrence = _dateOnly(rule.nextDate);
        final result = await executor.insert('transactions', {
          'type': rule.type.name,
          'amount': rule.amount,
          'account_id': rule.accountId,
          'to_account_id': rule.toAccountId,
          'category_id': rule.categoryId,
          'date': dateKey(occurrence),
          'note': rule.note,
          'recurring_rule_id': rule.id,
          'occurrence_date': dateKey(occurrence),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        if (result != 0) inserted++;
        final next = _nextOccurrence(rule, occurrence);
        await executor.update(
          'recurring_rules',
          {'next_date': dateKey(next)},
          where: 'id = ?',
          whereArgs: [rule.id],
        );
        rule = RecurringRule(
          id: rule.id,
          type: rule.type,
          amount: rule.amount,
          accountId: rule.accountId,
          toAccountId: rule.toAccountId,
          categoryId: rule.categoryId,
          frequency: rule.frequency,
          startDate: rule.startDate,
          nextDate: next,
          dayOfMonth: rule.dayOfMonth,
          note: rule.note,
          enabled: rule.enabled,
        );
      }
    }
    return inserted;
  }

  DateTime _nextOccurrence(RecurringRule rule, DateTime current) {
    switch (rule.frequency) {
      case RecurrenceFrequency.daily:
        return DateTime(current.year, current.month, current.day + 1);
      case RecurrenceFrequency.weekly:
        return DateTime(current.year, current.month, current.day + 7);
      case RecurrenceFrequency.monthly:
        final nextMonth = DateTime(current.year, current.month + 1);
        final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
        return DateTime(
          nextMonth.year,
          nextMonth.month,
          rule.dayOfMonth.clamp(1, lastDay).toInt(),
        );
    }
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
