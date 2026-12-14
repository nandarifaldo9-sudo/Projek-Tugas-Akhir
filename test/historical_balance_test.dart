import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:projek_tugas_akhir/data/database_helper.dart';
import 'package:projek_tugas_akhir/models/models.dart';
import 'package:projek_tugas_akhir/providers/finance_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('historical expense warning checks the lowest later balance', () async {
    final factory = databaseFactoryFfi;
    final dbPath = path.join(
      await factory.getDatabasesPath(),
      'flowly_historical_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final finance = FinanceProvider(
      database: DatabaseHelper(factory: factory, databasePath: dbPath),
    );
    addTearDown(() async {
      finance.dispose();
      await factory.deleteDatabase(dbPath);
    });
    await finance.load();
    expect(
      await finance.saveAccount(
        const Account(name: 'Akun historis', initialBalance: 1000),
      ),
      isNull,
    );
    final account = finance.accounts.firstWhere(
      (account) => account.name == 'Akun historis',
    );
    final category = finance.categories.firstWhere(
      (category) => category.type == TxType.expense,
    );
    final earlier = DateTime.now().subtract(const Duration(days: 3));
    final expenseDay = DateTime.now().subtract(const Duration(days: 2));
    final incomeDay = DateTime.now().subtract(const Duration(days: 1));
    expect(
      await finance.addTransaction(
        AppTransaction(
          type: TxType.expense,
          amount: 900,
          accountId: account.id!,
          categoryId: category.id,
          date: expenseDay,
        ),
      ),
      isNull,
    );
    final incomeCategory = finance.categories.firstWhere(
      (category) => category.type == TxType.income,
    );
    expect(
      await finance.addTransaction(
        AppTransaction(
          type: TxType.income,
          amount: 900,
          accountId: account.id!,
          categoryId: incomeCategory.id,
          date: incomeDay,
        ),
      ),
      isNull,
    );
    expect(finance.balanceOf(account), 1000);
    expect(finance.balanceBeforeTransaction(account, null, earlier), 100);
  });
}
