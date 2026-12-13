import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_visuals.dart';
import '../models/models.dart';
import '../utils/format.dart';
import '../widgets/app_card.dart';
import '../widgets/charts.dart';
import '../widgets/summary_card.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  /// Bulan yang dipilih pengguna. null = bulan ini (mengikuti jam HP).
  DateTime? _selected;
  bool _showIncome = false;
  int? _selectedCategoryIndex;

  DateTime get _month {
    final now = DateTime.now();
    return _selected ?? DateTime(now.year, now.month);
  }

  bool get _isCurrentMonth => _selected == null;

  void _shift(int delta) {
    final target = DateTime(_month.year, _month.month + delta);
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    setState(() {
      _selected = target.isBefore(current) ? target : null;
      _selectedCategoryIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();
    final scheme = Theme.of(context).colorScheme;
    final month = _month;

    final categoryTotals = <int, int>{};
    if (_showIncome) {
      for (final transaction in f.transactions) {
        if (transaction.type != TxType.income ||
            transaction.date.year != month.year ||
            transaction.date.month != month.month ||
            transaction.categoryId == null) {
          continue;
        }
        categoryTotals.update(
          transaction.categoryId!,
          (amount) => amount + transaction.amount,
          ifAbsent: () => transaction.amount,
        );
      }
    } else {
      categoryTotals.addAll(f.expenseByCategory(month));
    }
    final entries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final totalExpense = entries.fold<int>(0, (s, e) => s + e.value);
    final trendData = f.monthlyTotals(month);
    final totalIncome = f.incomeInMonth(month);
    final netCashFlow = totalIncome - f.expenseInMonth(month);
    final savingRate = totalIncome == 0
        ? null
        : netCashFlow * 100 / totalIncome;
    Category? categoryById(int id) {
      for (final category in f.categories) {
        if (category.id == id) return category;
      }
      return null;
    }

    final colors = [
      for (final entry in entries)
        visualForCategory(categoryById(entry.key)).color,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                tooltip: tr('Bulan sebelumnya'),
                onPressed: () => _shift(-1),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    bulanTahun(month),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                tooltip: tr('Bulan berikutnya'),
                onPressed: _isCurrentMonth ? null : () => _shift(1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SummaryCard(
                  label: 'Masuk',
                  amount: f.incomeInMonth(month),
                  color: context.incomeText,
                  tint: AppColors.incomeTint,
                  icon: Icons.arrow_downward_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SummaryCard(
                  label: 'Keluar',
                  amount: f.expenseInMonth(month),
                  color: context.expenseText,
                  tint: AppColors.expenseTint,
                  icon: Icons.arrow_upward_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Arus kas bersih',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rupiah(netCashFlow),
                        style: TextStyle(
                          color: netCashFlow >= 0
                              ? context.incomeText
                              : context.expenseText,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 40, color: scheme.outlineVariant),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Saving rate',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        savingRate == null
                            ? '—'
                            : '${savingRate.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _showIncome
                      ? 'Pemasukan per kategori'
                      : 'Pengeluaran per kategori',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Pengeluaran')),
                    ButtonSegment(value: true, label: Text('Pemasukan')),
                  ],
                  selected: {_showIncome},
                  onSelectionChanged: (selected) => setState(() {
                    _showIncome = selected.first;
                    _selectedCategoryIndex = null;
                  }),
                ),
                const SizedBox(height: 16),
                if (entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        _showIncome
                            ? 'Belum ada pemasukan di bulan ini.'
                            : 'Belum ada pengeluaran di bulan ini.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  )
                else ...[
                  Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: DonutChart(
                        key: ValueKey(
                          '${month.year}-${month.month}-$_showIncome',
                        ),
                        values: [for (final e in entries) e.value],
                        colors: colors,
                        selectedIndex: _selectedCategoryIndex,
                        onSegmentTap: (index) =>
                            setState(() => _selectedCategoryIndex = index),
                        semanticLabel:
                            '${tr(_showIncome ? 'Pemasukan per kategori' : 'Pengeluaran per kategori')}. '
                            '${entries.map((e) => '${f.categoryName(e.key)} ${rupiah(e.value)}').join(', ')}. '
                            '${tr('Total')} ${rupiah(totalExpense)}.',
                        center: SizedBox(
                          width: 90,
                          child: FittedBox(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _selectedCategoryIndex != null &&
                                          _selectedCategoryIndex! <
                                              entries.length
                                      ? f.categoryName(
                                          entries[_selectedCategoryIndex!].key,
                                        )
                                      : _showIncome
                                      ? 'Masuk'
                                      : 'Keluar',
                                  translate: false,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  _selectedCategoryIndex != null &&
                                          _selectedCategoryIndex! <
                                              entries.length
                                      ? rupiah(
                                          entries[_selectedCategoryIndex!]
                                              .value,
                                        )
                                      : rupiah(totalExpense),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < entries.length; i++)
                    _LegendRow(
                      color: colors[i],
                      name: f.categoryName(entries[i].key),
                      amount: entries[i].value,
                      total: totalExpense,
                      selected: i == _selectedCategoryIndex,
                      onTap: () => setState(
                        () => _selectedCategoryIndex =
                            i == _selectedCategoryIndex ? null : i,
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tren 6 bulan',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                Semantics(
                  container: true,
                  excludeSemantics: true,
                  label:
                      '${tr('Tren pemasukan dan pengeluaran enam bulan')}. '
                      '${trendData.map((m) => '${bulanTahun(m.month)}: ${tr('masuk')} ${rupiah(m.income)}, ${tr('keluar')} ${rupiah(m.expense)}').join('; ')}.',
                  child: TrendBarChart(
                    key: ValueKey('${month.year}-${month.month}'),
                    data: trendData,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.name,
    required this.amount,
    required this.total,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String name;
  final int amount;
  final int total;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = amount * 100 / total;
    final pctText = pct < 1 ? '<1%' : '${pct.round()}%';

    return Material(
      color: selected
          ? Theme.of(context).colorScheme.secondaryContainer
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  translate: false,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                rupiah(amount),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  pctText,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
