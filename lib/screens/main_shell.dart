import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../providers/app_settings.dart';
import '../providers/finance_provider.dart';
import 'add_transaction_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'report_screen.dart';
import 'target_screen.dart';
import 'transactions_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  Timer? _clockTimer;
  late DateTime _lastClock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastClock = _hourKey();
    _clockTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkClock(),
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Penanda jam saat ini (sampai satuan jam). Berubah tiap jam, termasuk
  /// saat pergantian hari dan bulan.
  DateTime _hourKey() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day, n.hour);
  }

  void _checkClock() {
    final key = _hourKey();
    if (key != _lastClock) {
      _lastClock = key;
      context.read<FinanceProvider>().refreshClock();
    }
  }

  void _openAddForm() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkClock();
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = context.watch<AppSettings>().languageCode;
    final navTranslation = languageCode == 'en' ? trNav : tr;
    final finance = context.watch<FinanceProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final warningError = finance.takeBudgetWarningError();
      if (warningError != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(warningError)));
      }
      final alerts = finance.takeBudgetAlerts();
      if (alerts.isEmpty) return;
      final names = alerts.map(finance.categoryName).join(', ');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pengeluaran mencapai ${finance.budgetWarnPercent}% anggaran: $names',
          ),
        ),
      );
    });
    final screens = <Widget>[
      HomeScreen(
        onSeeAll: () => setState(() => _index = 1),
        onOpenTarget: () => setState(() => _index = 3),
      ),
      const TransactionsScreen(),
      const ReportScreen(),
      const TargetScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      floatingActionButton: AnimatedScale(
        scale: _index <= 1 ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: ExcludeSemantics(
          excluding: _index > 1,
          child: AnimatedOpacity(
            opacity: _index <= 1 ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: _index > 1,
              child: FloatingActionButton(
                onPressed: _openAddForm,
                tooltip: tr('Tambah transaksi'),
                heroTag: 'add_transaction',
                child: const Icon(Icons.add),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: navTranslation('Beranda'),
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: navTranslation('Transaksi'),
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: navTranslation('Laporan'),
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag_rounded),
            label: navTranslation('Target'),
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: navTranslation('Profil'),
          ),
        ],
      ),
    );
  }
}
