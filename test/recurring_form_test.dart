import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';
import 'package:projek_tugas_akhir/data/database_helper.dart';
import 'package:projek_tugas_akhir/models/models.dart';
import 'package:projek_tugas_akhir/providers/finance_provider.dart';
import 'package:projek_tugas_akhir/screens/recurring_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseFactory factory;
  late String databasePath;
  late DatabaseHelper helper;
  late _TrackedFinanceProvider finance;
  late RecurringRule rule;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    sqfliteFfiInit();
    factory = databaseFactoryFfi;
  });

  setUp(() async {
    databasePath = path.join(
      await factory.getDatabasesPath(),
      'flowly_recurring_form_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    helper = DatabaseHelper(factory: factory, databasePath: databasePath);
    finance = _TrackedFinanceProvider(database: helper);
    await finance.load();
    final account = finance.accounts.first;
    final category = finance.categories.firstWhere(
      (item) => item.type == TxType.expense,
    );
    await helper.saveRecurringRule(
      RecurringRule(
        type: TxType.expense,
        amount: 1000,
        accountId: account.id!,
        categoryId: category.id,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2027, 1, 31),
        nextDate: DateTime(2027, 2, 28),
        dayOfMonth: 31,
      ),
    );
    rule = (await helper.getRecurringRules()).single;
  });

  tearDown(() async {
    finance.dispose();
    await factory.deleteDatabase(databasePath);
  });

  testWidgets('editing a monthly rule keeps its original day of month', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<FinanceProvider>.value(
        value: finance,
        child: MaterialApp(home: RecurringRuleFormScreen(existing: rule)),
      ),
    );
    await tester.ensureVisible(find.text('Simpan jadwal'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Simpan jadwal'));
      await finance.saveCompleted.future;
    });
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      expect((await helper.getRecurringRules()).single.dayOfMonth, 31);
      await helper.materializeDueRecurring(DateTime(2027, 3, 31));
      expect(
        (await helper.getTransactions()).map((item) => dateKey(item.date)),
        contains('2027-03-31'),
      );
    });
  });
}

class _TrackedFinanceProvider extends FinanceProvider {
  _TrackedFinanceProvider({required super.database});

  final Completer<void> saveCompleted = Completer<void>();

  @override
  Future<String?> saveRecurringRule(RecurringRule rule) async {
    try {
      return await super.saveRecurringRule(rule);
    } finally {
      saveCompleted.complete();
    }
  }
}
