import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:projek_tugas_akhir/providers/app_settings.dart';
import 'package:projek_tugas_akhir/providers/finance_provider.dart';
import 'package:projek_tugas_akhir/screens/accounts_screen.dart';
import 'package:projek_tugas_akhir/screens/add_transaction_screen.dart';
import 'package:projek_tugas_akhir/screens/budget_screen.dart';
import 'package:projek_tugas_akhir/screens/categories_screen.dart';
import 'package:projek_tugas_akhir/screens/goal_form_screen.dart';
import 'package:projek_tugas_akhir/screens/recurring_screen.dart';
import 'package:projek_tugas_akhir/screens/report_screen.dart';
import 'package:projek_tugas_akhir/screens/settings_screen.dart';
import 'package:projek_tugas_akhir/screens/transactions_screen.dart';
import 'package:projek_tugas_akhir/theme/app_theme.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  testWidgets('management and form screens fit a 360 dp phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Intl.defaultLocale = 'id_ID';
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings(await SharedPreferences.getInstance());
    final finance = FinanceProvider();
    addTearDown(settings.dispose);
    addTearDown(finance.dispose);

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      for (final screen in <Widget>[
        const AddTransactionScreen(),
        const ReportScreen(),
        const GoalFormScreen(),
        const AccountsScreen(),
        const CategoriesScreen(),
        const BudgetScreen(),
        const RecurringScreen(),
        const RecurringRuleFormScreen(),
        const SettingsScreen(),
        const TransactionsScreen(),
      ]) {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<FinanceProvider>.value(value: finance),
              ChangeNotifierProvider<AppSettings>.value(value: settings),
            ],
            child: MaterialApp(theme: theme, home: screen),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${theme.brightness} ${screen.runtimeType}',
        );
        if (screen is TransactionsScreen) {
          await tester.tap(find.byTooltip('Filter transaksi'));
          await tester.pumpAndSettle();
          expect(find.text('Filter transaksi'), findsWidgets);
          expect(tester.takeException(), isNull, reason: 'filter sheet');
        }
        // Destroy the Navigator so each following screen gets a fresh route.
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
}
