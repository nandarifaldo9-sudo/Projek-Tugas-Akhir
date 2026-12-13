import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/amount_form_field.dart';
import '../widgets/app_card.dart';
import '../widgets/confirm_dialog.dart';

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  Future<void> _editBudget(
    BuildContext context,
    FinanceProvider finance,
    Category category,
  ) async {
    final amount = await showDialog<int>(
      context: context,
      builder: (_) => _BudgetEditorDialog(
        category: category,
        currentAmount: finance.budgetFor(category.id!),
      ),
    );
    if (amount == null || !context.mounted) return;
    final error = await finance.saveBudget(
      CategoryBudget(categoryId: category.id!, amount: amount),
    );
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _deleteBudget(
    BuildContext context,
    FinanceProvider finance,
    Category category,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Hapus anggaran?',
      message: 'Anggaran kategori ${category.name} akan dihapus.',
    );
    if (!confirmed || !context.mounted) return;
    final error = await finance.deleteBudget(category.id!);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final categories = finance.categories
        .where((category) => category.type == TxType.expense)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Anggaran bulanan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  color: scheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Peringatan muncul sekali per kategori tiap bulan saat pengeluaran mencapai ${finance.budgetWarnPercent}% anggaran.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final category in categories)
            _BudgetCard(
              category: category,
              limit: finance.budgetFor(category.id!),
              spent: finance.spentForCategory(category.id!, now),
              warnPercent: finance.budgetWarnPercent,
              onEdit: () => _editBudget(context, finance, category),
              onDelete: () => _deleteBudget(context, finance, category),
            ),
        ],
      ),
    );
  }
}

class _BudgetEditorDialog extends StatefulWidget {
  const _BudgetEditorDialog({
    required this.category,
    required this.currentAmount,
  });

  final Category category;
  final int currentAmount;

  @override
  State<_BudgetEditorDialog> createState() => _BudgetEditorDialogState();
}

class _BudgetEditorDialogState extends State<_BudgetEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.currentAmount == 0
          ? ''
          : formatNominal(widget.currentAmount),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 420),
      title: Text(
        widget.currentAmount == 0 ? 'Atur anggaran' : 'Ubah anggaran',
      ),
      content: Form(
        key: _formKey,
        child: AmountFormField(
          controller: _controller,
          label: widget.category.name,
          translateLabel: false,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, parseNominal(_controller.text));
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.category,
    required this.limit,
    required this.spent,
    required this.warnPercent,
    required this.onEdit,
    required this.onDelete,
  });

  final Category category;
  final int limit;
  final int spent;
  final int warnPercent;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ratio = limit == 0 ? 0.0 : spent / limit;
    final statusColor = ratio >= 1
        ? context.expenseText
        : ratio >= warnPercent / 100
        ? context.warningText
        : context.tealText;
    final status = limit == 0
        ? 'Belum diatur'
        : ratio > 1
        ? 'Melebihi ${rupiah(spent - limit)}'
        : ratio == 1
        ? 'Anggaran habis'
        : ratio >= warnPercent / 100
        ? 'Hampir habis'
        : 'Sisa ${rupiah(limit - spent)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    category.name,
                    translate: false,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (limit > 0)
                  IconButton(
                    tooltip: tr('Hapus anggaran'),
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                  ),
                IconButton(
                  tooltip: limit == 0
                      ? tr('Atur anggaran')
                      : tr('Ubah anggaran'),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            Text(
              limit == 0
                  ? 'Pengeluaran bulan ini ${rupiah(spent)}'
                  : '${rupiah(spent)} dari ${rupiah(limit)}',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (limit > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0, 1).toDouble(),
                  minHeight: 8,
                  backgroundColor: scheme.outlineVariant,
                  color: statusColor,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              status,
              style: TextStyle(color: statusColor, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
