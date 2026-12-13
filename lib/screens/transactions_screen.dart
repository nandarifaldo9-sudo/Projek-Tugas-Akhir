import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/empty_state.dart';
import '../widgets/app_card.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/undo_snack_bar.dart';
import 'add_transaction_screen.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, this.initialAccountId});

  final int? initialAccountId;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _searchController = TextEditingController();
  TxType? _filter; // null = semua
  DateTimeRange? _dateRange;
  int? _accountId;
  int? _categoryId;

  @override
  void initState() {
    super.initState();
    _accountId = widget.initialAccountId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _dateRange = null;
    _accountId = null;
    _categoryId = null;
    _filter = null;
  }

  void _openForm(AppTransaction t) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddTransactionScreen(existing: t)),
    );
  }

  Future<bool> _deleteTransaction(
    FinanceProvider finance,
    AppTransaction transaction,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await confirmDelete(context) || !mounted) return false;
    final error = await finance.deleteTransaction(transaction.id!);
    if (!mounted) return false;
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return false;
    }
    showUndoSnackBar(
      messenger,
      message: 'Transaksi dihapus.',
      onUndo: () => finance.addTransaction(transaction),
    );
    return true;
  }

  Future<void> _openFilters(FinanceProvider finance) async {
    var dateRange = _dateRange;
    var accountId = finance.accounts.any((a) => a.id == _accountId)
        ? _accountId
        : null;
    var categoryId = finance.categories.any((c) => c.id == _categoryId)
        ? _categoryId
        : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              20,
              16,
              16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Filter transaksi',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      IconButton(
                        tooltip: tr('Tutup'),
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tanggal',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  minimumSize: const Size.fromHeight(48),
                                  side: BorderSide(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () {
                                  final now = DateTime.now();
                                  setSheetState(() {
                                    dateRange = DateTimeRange(
                                      start: DateTime(now.year, now.month),
                                      end: DateTime(now.year, now.month + 1, 0),
                                    );
                                  });
                                },
                                icon: const Icon(Icons.calendar_month_outlined),
                                label: const Text(
                                  'Bulan ini',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  minimumSize: const Size.fromHeight(48),
                                  side: BorderSide(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () async {
                                  final picked = await showDateRangePicker(
                                    context: context,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2100),
                                    initialDateRange: dateRange,
                                  );
                                  if (picked != null && context.mounted) {
                                    setSheetState(() => dateRange = picked);
                                  }
                                },
                                icon: const Icon(Icons.date_range_outlined),
                                label: const Text(
                                  'Pilih rentang',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: const BoxDecoration(
                                  color: AppColors.tealTint,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.event_outlined,
                                  size: 19,
                                  color: AppColors.teal,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  dateRange == null
                                      ? 'Semua tanggal'
                                      : '${tanggal(dateRange!.start)} – '
                                            '${tanggal(dateRange!.end)}',
                                  style: TextStyle(
                                    color: dateRange == null
                                        ? Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant
                                        : Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                    fontSize: 13,
                                    fontWeight: dateRange == null
                                        ? FontWeight.w400
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (dateRange != null)
                                IconButton(
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
                                  ),
                                  padding: EdgeInsets.zero,
                                  tooltip: tr('Hapus rentang tanggal'),
                                  onPressed: () =>
                                      setSheetState(() => dateRange = null),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 20,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Akun dan kategori',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<int?>(
                          initialValue: accountId,
                          isExpanded: true,
                          decoration: appInput('Akun'),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Semua akun'),
                            ),
                            for (final account in finance.accounts)
                              DropdownMenuItem<int?>(
                                value: account.id,
                                child: Text(account.name, translate: false),
                              ),
                          ],
                          onChanged: (value) =>
                              setSheetState(() => accountId = value),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int?>(
                          initialValue: categoryId,
                          isExpanded: true,
                          decoration: appInput('Kategori'),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Semua kategori'),
                            ),
                            for (final category in finance.categories)
                              DropdownMenuItem<int?>(
                                value: category.id,
                                child: Text(
                                  '${category.name} · '
                                  '${category.type == TxType.income ? 'Masuk' : 'Keluar'}',
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setSheetState(() => categoryId = value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: context.ink,
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            setState(_clearFilters);
                            Navigator.pop(sheetContext);
                          },
                          child: const Text('Hapus filter'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primary,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onPrimary,
                            minimumSize: const Size.fromHeight(52),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _dateRange = dateRange;
                              _accountId = accountId;
                              _categoryId = categoryId;
                            });
                            Navigator.pop(sheetContext);
                          },
                          child: const Text('Terapkan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, TxType? value) {
    final selected = _filter == value;
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: SizedBox(
        width: double.infinity,
        child: Center(child: Text(label)),
      ),
      selected: selected,
      showCheckmark: false,
      labelPadding: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      selectedColor: scheme.primary,
      backgroundColor: scheme.surface,
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: TextStyle(
        color: selected ? scheme.onPrimary : scheme.onSurface,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();
    final scheme = Theme.of(context).colorScheme;
    final q = _searchController.text.trim().toLowerCase();
    final accountId = f.accounts.any((a) => a.id == _accountId)
        ? _accountId
        : null;
    final categoryId = f.categories.any((c) => c.id == _categoryId)
        ? _categoryId
        : null;
    final activeFilterCount = _activeFilterCount(accountId, categoryId);

    final list = f.transactions.where((t) {
      if (_filter != null && t.type != _filter) return false;
      if (accountId != null &&
          t.accountId != accountId &&
          !(t.type == TxType.transfer && t.toAccountId == accountId)) {
        return false;
      }
      if (categoryId != null && t.categoryId != categoryId) return false;
      if (_dateRange != null) {
        final date = DateTime(t.date.year, t.date.month, t.date.day);
        final start = DateTime(
          _dateRange!.start.year,
          _dateRange!.start.month,
          _dateRange!.start.day,
        );
        final end = DateTime(
          _dateRange!.end.year,
          _dateRange!.end.month,
          _dateRange!.end.day,
        );
        if (date.isBefore(start) || date.isAfter(end)) return false;
      }
      if (q.isNotEmpty &&
          !t.note.toLowerCase().contains(q) &&
          !f.categoryName(t.categoryId).toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
    final transactionsByDay = <String, List<AppTransaction>>{};
    for (final transaction in list) {
      transactionsByDay
          .putIfAbsent(dateKey(transaction.date), () => [])
          .add(transaction);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi'),
        actions: [
          IconButton(
            tooltip: tr('Filter transaksi'),
            onPressed: () => _openFilters(f),
            icon: Badge(
              backgroundColor: AppColors.teal,
              textColor: scheme.onSecondary,
              isLabelVisible: activeFilterCount > 0,
              label: Text('$activeFilterCount'),
              child: const Icon(Icons.tune),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: appInput(
                      null,
                      hint: 'Cari transaksi',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: tr('Hapus pencarian'),
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () =>
                                  setState(_searchController.clear),
                            ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _chip('Semua', null)),
                      const SizedBox(width: 8),
                      Expanded(child: _chip('Keluar', TxType.expense)),
                      const SizedBox(width: 8),
                      Expanded(child: _chip('Masuk', TxType.income)),
                      const SizedBox(width: 8),
                      Expanded(child: _chip('Transfer', TxType.transfer)),
                    ],
                  ),
                ),
                if (activeFilterCount > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (_filter != null)
                          InputChip(
                            label: Text(switch (_filter!) {
                              TxType.income => 'Masuk',
                              TxType.expense => 'Keluar',
                              TxType.transfer => 'Transfer',
                            }),
                            onDeleted: () => setState(() => _filter = null),
                          ),
                        if (_accountId != null)
                          InputChip(
                            label: Text(
                              f.accountName(accountId),
                              translate: false,
                            ),
                            onDeleted: () => setState(() => _accountId = null),
                          ),
                        if (_categoryId != null)
                          InputChip(
                            label: Text(
                              f.categoryName(categoryId),
                              translate: false,
                            ),
                            onDeleted: () => setState(() => _categoryId = null),
                          ),
                        if (_dateRange != null)
                          InputChip(
                            label: Text(
                              '${tanggal(_dateRange!.start)} – '
                              '${tanggal(_dateRange!.end)}',
                            ),
                            onDeleted: () => setState(() => _dateRange = null),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (list.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: f.transactions.isEmpty
                    ? Icons.receipt_long_outlined
                    : Icons.search_off_rounded,
                title: f.transactions.isEmpty
                    ? 'Belum ada transaksi'
                    : 'Tidak ada yang cocok',
                actionLabel: f.transactions.isEmpty
                    ? 'Tambah transaksi'
                    : 'Tampilkan semua transaksi',
                actionIcon: f.transactions.isEmpty
                    ? Icons.add_rounded
                    : Icons.filter_alt_off_outlined,
                onAction: () {
                  FocusScope.of(context).unfocus();
                  if (f.transactions.isEmpty) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddTransactionScreen(),
                      ),
                    );
                  } else {
                    setState(() {
                      _searchController.clear();
                      _clearFilters();
                    });
                  }
                },
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              sliver: SliverList.builder(
                itemCount: list.length,
                itemBuilder: (context, index) {
                  final transaction = list[index];
                  final showDate =
                      index == 0 || list[index - 1].date != transaction.date;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showDate)
                        _DaySummary(
                          date: transaction.date,
                          transactions:
                              transactionsByDay[dateKey(transaction.date)]!,
                        ),
                      Dismissible(
                        key: ValueKey('transaction_${transaction.id}'),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (_) =>
                            _deleteTransaction(f, transaction),
                        background: _dismissBackground(context),
                        secondaryBackground: _dismissBackground(context),
                        child: TransactionTile(
                          t: transaction,
                          onTap: () => _openForm(transaction),
                          onLongPress: () => _deleteTransaction(f, transaction),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  int _activeFilterCount(int? accountId, int? categoryId) =>
      (_dateRange == null ? 0 : 1) +
      (accountId == null ? 0 : 1) +
      (categoryId == null ? 0 : 1) +
      (_filter == null ? 0 : 1);

  Widget _dismissBackground(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.only(right: 20),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(Icons.delete_outline_rounded, color: scheme.onErrorContainer),
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.date, required this.transactions});

  final DateTime date;
  final List<AppTransaction> transactions;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final day = DateTime(date.year, date.month, date.day);
    final label = day == today
        ? tr('Hari ini')
        : day == yesterday
        ? tr('Kemarin')
        : tanggal(date);
    final income = transactions
        .where((transaction) => transaction.type == TxType.income)
        .fold<int>(0, (total, transaction) => total + transaction.amount);
    final expense = transactions
        .where((transaction) => transaction.type == TxType.expense)
        .fold<int>(0, (total, transaction) => total + transaction.amount);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '${tr('Net')} ${rupiah(income - expense)}',
            style: TextStyle(
              color: income >= expense
                  ? context.incomeText
                  : context.expenseText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
