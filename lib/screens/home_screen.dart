import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../providers/app_settings.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/balance_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/goal_card.dart';
import '../widgets/summary_card.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/app_card.dart';
import 'add_transaction_screen.dart';
import 'budget_screen.dart';
import 'recurring_screen.dart';
import 'transactions_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onSeeAll,
    required this.onOpenTarget,
    required this.onAddTransaction,
  });

  /// Dipanggil saat "Lihat semua" ditekan (pindah ke tab Transaksi).
  final VoidCallback onSeeAll;
  final VoidCallback onOpenTarget;
  final VoidCallback onAddTransaction;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return tr('Selamat pagi');
    if (h < 15) return tr('Selamat siang');
    if (h < 18) return tr('Selamat sore');
    return tr('Selamat malam');
  }

  void _openForm(BuildContext context, AppTransaction t) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddTransactionScreen(existing: t)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();
    final settings = context.watch<AppSettings>();
    final scheme = Theme.of(context).colorScheme;
    final budgetMonth = DateTime.now();
    final budgetSpending = f.expenseByCategory(budgetMonth);
    final budgetCategories =
        f.categories
            .where(
              (category) =>
                  category.type == TxType.expense &&
                  f.budgetFor(category.id!) > 0,
            )
            .toList()
          ..sort((a, b) {
            final aLimit = f.budgetFor(a.id!);
            final bLimit = f.budgetFor(b.id!);
            return ((budgetSpending[b.id!] ?? 0) / bLimit).compareTo(
              (budgetSpending[a.id!] ?? 0) / aLimit,
            );
          });
    final activeGoals = f.goals
        .where((goal) => f.savedFor(goal.id!) < goal.targetAmount)
        .toList();

    Widget body;
    if (f.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (f.error != null) {
      body = EmptyState(
        icon: Icons.error_outline,
        title: 'Gagal memuat data',
        message: f.error,
        actionLabel: 'Coba lagi',
        actionIcon: Icons.refresh_rounded,
        onAction: f.load,
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          Text(
            '${_greeting()}${settings.profileName.isEmpty ? '' : ', ${settings.profileName}'}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Ringkasan keuangan',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 26,
              letterSpacing: -0.8,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tanggalLengkap(DateTime.now()),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 16),
          BalanceCard(
            onAddTransaction: onAddTransaction,
            total: f.totalBalance,
            accounts: [
              for (final a in f.accounts) MapEntry(a.name, f.balanceOf(a)),
            ],
            hidden: settings.hideBalance,
            onToggleHidden: () =>
                settings.setHideBalance(!settings.hideBalance),
            onAccountTap: (name) {
              final account = f.accounts.where((item) => item.name == name);
              if (account.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      TransactionsScreen(initialAccountId: account.first.id),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SummaryCard(
                  label: 'Masuk bulan ini',
                  amount: f.incomeThisMonth(),
                  color: context.incomeText,
                  tint: AppColors.incomeTint,
                  icon: Icons.arrow_downward_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SummaryCard(
                  label: 'Keluar bulan ini',
                  amount: f.expenseThisMonth(),
                  color: context.expenseText,
                  tint: AppColors.expenseTint,
                  icon: Icons.arrow_upward_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Akses cepat',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final minTileWidth = MediaQuery.textScalerOf(context).scale(75);
              final columns = constraints.maxWidth >= minTileWidth * 4 + 24
                  ? 4
                  : constraints.maxWidth >= minTileWidth * 2 + 8
                  ? 2
                  : 1;
              final width =
                  (constraints.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Shortcut(
                    width: width,
                    icon: Icons.swap_horiz_rounded,
                    label: 'Transfer',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddTransactionScreen(
                          initialType: TxType.transfer,
                        ),
                      ),
                    ),
                  ),
                  _Shortcut(
                    width: width,
                    icon: Icons.pie_chart_outline_rounded,
                    label: 'Anggaran',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BudgetScreen()),
                    ),
                  ),
                  _Shortcut(
                    width: width,
                    icon: Icons.event_repeat_rounded,
                    label: 'Berulang',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RecurringScreen(),
                      ),
                    ),
                  ),
                  _Shortcut(
                    width: width,
                    icon: Icons.flag_outlined,
                    label: 'Target',
                    onPressed: onOpenTarget,
                  ),
                ],
              );
            },
          ),
          if (budgetCategories.isNotEmpty) ...[
            const SizedBox(height: 20),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Status anggaran bulan ini',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  for (final category in budgetCategories.take(2)) ...[
                    _BudgetProgress(
                      name: category.name,
                      spent: budgetSpending[category.id!] ?? 0,
                      limit: f.budgetFor(category.id!),
                    ),
                    if (category != budgetCategories.take(2).last)
                      const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
          if (activeGoals.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Target aktif',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onOpenTarget,
                        child: const Text('Lihat'),
                      ),
                    ],
                  ),
                  Text(
                    activeGoals.first.name,
                    translate: false,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  GoalProgressBar(
                    value:
                        f.savedFor(activeGoals.first.id!) /
                        activeGoals.first.targetAmount,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${rupiah(f.savedFor(activeGoals.first.id!))} dari '
                    '${rupiah(activeGoals.first.targetAmount)}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Transaksi terbaru',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(onPressed: onSeeAll, child: const Text('Lihat semua')),
            ],
          ),
          const SizedBox(height: 4),
          if (f.transactions.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada transaksi',
              actionLabel: 'Tambah transaksi',
              onAction: onAddTransaction,
            ),
          for (final t in f.transactions.take(5))
            TransactionTile(
              t: t,
              showDate: true,
              onTap: () => _openForm(context, t),
            ),
        ],
      );
    }

    return Scaffold(body: SafeArea(child: body));
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.width,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final double width;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 12),
            child: Column(
              children: [
                Icon(icon, color: context.tealText),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BudgetProgress extends StatelessWidget {
  const _BudgetProgress({
    required this.name,
    required this.spent,
    required this.limit,
  });

  final String name;
  final int spent;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = (spent / limit).clamp(0.0, 1.0).toDouble();
    final atRisk = spent >= limit * 0.8;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                translate: false,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${rupiah(spent)} / ${rupiah(limit)}',
              style: TextStyle(
                color: atRisk ? context.expenseText : scheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progress,
          minHeight: 7,
          borderRadius: BorderRadius.circular(8),
          color: atRisk ? context.expenseText : context.tealText,
          backgroundColor: scheme.outlineVariant,
        ),
      ],
    );
  }
}
