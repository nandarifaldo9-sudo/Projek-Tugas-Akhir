import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../models/receipt_scan_result.dart';
import '../providers/finance_provider.dart';
import '../services/category_matcher_service.dart';
import 'receipt_scanner_screen.dart';
import '../theme/app_theme.dart';
import '../theme/category_visuals.dart';
import '../utils/date_picker.dart';
import '../utils/format.dart';
import '../widgets/amount_form_field.dart';
import '../widgets/app_card.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/primary_button.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/undo_snack_bar.dart';

class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({
    super.key,
    this.existing,
    this.initialType = TxType.expense,
  });

  /// Diisi saat mengubah transaksi; kosong saat menambah.
  final AppTransaction? existing;
  final TxType initialType;

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late TxType _type;
  int? _accountId;
  int? _toAccountId;
  int? _categoryId;
  DateTime _date = DateTime.now();
  bool _saving = false;
  bool _fromScan = false;
  bool _scanNeedsDateReview = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = widget.initialType;
    if (e != null) {
      _type = e.type;
      _accountId = e.accountId;
      _toAccountId = e.toAccountId;
      _categoryId = e.categoryId;
      _date = e.date;
      _amountCtrl.text = formatNominal(e.amount);
      _noteCtrl.text = e.note;
    } else {
      final finance = context.read<FinanceProvider>();
      _accountId = finance.defaultAccount?.id;
      for (final a in finance.accounts) {
        if (a.id != _accountId) {
          _toAccountId = a.id;
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanReceipt() async {
    final result = await Navigator.of(context).push<ReceiptScanResult>(
      MaterialPageRoute(builder: (_) => const ReceiptScannerScreen()),
    );
    if (!mounted || result == null) return;
    final finance = context.read<FinanceProvider>();
    final suggestedCategory = CategoryMatcherService.suggest(
      result.merchant ?? '',
      finance.categories,
    );
    final cashAccount = result.paymentMethod == 'cash'
        ? finance.accounts.where((account) {
            final name = account.name.toLowerCase();
            return name.contains('tunai') || name.contains('cash');
          }).firstOrNull
        : null;
    setState(() {
      _type = TxType.expense;
      _fromScan = true;
      _scanNeedsDateReview = result.date == null;
      _date = result.date ?? DateTime.now();
      _amountCtrl.text = result.total == null
          ? ''
          : formatNominal(result.total!);
      _noteCtrl.text = result.merchant ?? '';
      _categoryId = suggestedCategory;
      if (cashAccount != null) _accountId = cashAccount.id;
    });
  }

  Future<void> _pickDate() async {
    final picked = await pilihTanggal(context, _date);
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _addQuickAmount(int amount) {
    final current = tryParseNominal(_amountCtrl.text) ?? 0;
    final total = current + amount;
    if (total > 999999999999) return;
    _amountCtrl.value = TextEditingValue(
      text: formatNominal(total),
      selection: TextSelection.collapsed(offset: formatNominal(total).length),
    );
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    final provider = context.read<FinanceProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    String? error;
    try {
      final amount = parseNominal(_amountCtrl.text);
      if (_type != TxType.income) {
        final account = provider.accounts.firstWhere((a) => a.id == _accountId);
        final balance = provider.balanceBeforeTransaction(
          account,
          widget.existing?.id,
          _date,
        );
        if (amount > balance) {
          final confirmed = await confirmAction(
            context,
            title: 'Saldo akun tidak cukup',
            message: _type == TxType.transfer
                ? 'Transfer ${rupiah(amount)} akan membuat saldo ${account.name} '
                      'menjadi negatif. Tetap lanjutkan?'
                : 'Pengeluaran ${rupiah(amount)} akan membuat saldo '
                      '${account.name} menjadi negatif. Tetap lanjutkan?',
            confirmLabel: 'Tetap simpan',
          );
          if (!confirmed) return;
        }
      }

      final transaction = AppTransaction(
        id: widget.existing?.id,
        type: _type,
        amount: amount,
        accountId: _accountId!,
        toAccountId: _type == TxType.transfer ? _toAccountId : null,
        categoryId: _type == TxType.transfer ? null : _categoryId,
        recurringRuleId: widget.existing?.recurringRuleId,
        occurrenceDate: widget.existing?.occurrenceDate,
        date: _date,
        note: _noteCtrl.text.trim(),
      );
      error = _isEdit
          ? await provider.updateTransaction(transaction)
          : await provider.addTransaction(transaction);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    navigator.pop();
  }

  Future<void> _delete() async {
    if (_saving) return;
    final provider = context.read<FinanceProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (!await confirmDelete(context)) return;
    if (!mounted) return;
    setState(() => _saving = true);
    final error = await provider.deleteTransaction(widget.existing!.id!);
    if (!mounted) return;
    setState(() => _saving = false);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    navigator.pop();
    showUndoSnackBar(
      messenger,
      message: 'Transaksi dihapus.',
      onUndo: () => provider.addTransaction(widget.existing!),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();
    final categories = f.categories.where((c) => c.type == _type).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Ubah Transaksi' : 'Tambah Transaksi'),
        actions: [
          if (_isEdit)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              color: AppColors.expense,
              tooltip: tr('Hapus'),
              onPressed: _saving ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (_fromScan) ...[
              AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.fact_check_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _scanNeedsDateReview
                            ? 'Tanggal struk tidak terbaca. Periksa tanggal, nominal, kategori, dan akun.'
                            : 'Periksa nominal, tanggal, kategori, dan akun sebelum menyimpan.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Transaksi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final labelWidth = constraints.maxWidth / 3 - 24;
                      return SegmentedButton<TxType>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: TxType.expense,
                            label: SizedBox(
                              width: labelWidth,
                              child: const Center(child: Text('Keluar')),
                            ),
                          ),
                          ButtonSegment(
                            value: TxType.income,
                            label: SizedBox(
                              width: labelWidth,
                              child: const Center(child: Text('Masuk')),
                            ),
                          ),
                          ButtonSegment(
                            value: TxType.transfer,
                            label: SizedBox(
                              width: labelWidth,
                              child: const Center(child: Text('Transfer')),
                            ),
                            enabled:
                                f.accounts.length > 1 ||
                                _type == TxType.transfer,
                          ),
                        ],
                        selected: {_type},
                        onSelectionChanged: _saving
                            ? null
                            : (s) => setState(() {
                                _type = s.first;
                                _categoryId = null;
                                if (_type != TxType.transfer) {
                                  _toAccountId = null;
                                }
                              }),
                      );
                    },
                  ),
                  if (!_isEdit && _type == TxType.expense) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _saving ? null : _scanReceipt,
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Scan struk'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  AmountFormField(controller: _amountCtrl, label: 'Nominal'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final amount in [10000, 50000, 100000])
                        ActionChip(
                          label: Text('+${amount ~/ 1000} rb'),
                          onPressed: _saving
                              ? null
                              : () => _addQuickAmount(amount),
                        ),
                    ],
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
                    'Akun dan kategori',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    key: ValueKey(_accountId),
                    initialValue: _accountId,
                    decoration: appInput(
                      _type == TxType.transfer ? 'Akun asal' : 'Akun',
                    ),
                    items: [
                      for (final a in f.accounts)
                        DropdownMenuItem(
                          value: a.id,
                          child: Text(a.name, translate: false),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      _accountId = v;
                      if (_toAccountId == v) {
                        final otherAccounts = f.accounts.where(
                          (account) => account.id != v,
                        );
                        _toAccountId = otherAccounts.isEmpty
                            ? null
                            : otherAccounts.first.id;
                      }
                    }),
                    validator: (v) => v == null ? 'Pilih akun' : null,
                  ),
                  const SizedBox(height: 16),
                  if (_type == TxType.transfer) ...[
                    DropdownButtonFormField<int>(
                      initialValue: _toAccountId,
                      decoration: appInput('Akun tujuan'),
                      items: [
                        for (final a in f.accounts.where(
                          (a) => a.id != _accountId,
                        ))
                          DropdownMenuItem(
                            value: a.id,
                            child: Text(a.name, translate: false),
                          ),
                      ],
                      onChanged: (v) => setState(() => _toAccountId = v),
                      validator: (v) => v == null
                          ? 'Pilih akun tujuan'
                          : v == _accountId
                          ? 'Akun tujuan harus berbeda'
                          : null,
                    ),
                  ] else ...[
                    FormField<int>(
                      initialValue: _categoryId,
                      validator: (_) =>
                          _categoryId == null ? 'Pilih kategori' : null,
                      builder: (field) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kategori',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final category in categories)
                                Builder(
                                  builder: (context) {
                                    final visual = visualForCategory(category);
                                    final selected = _categoryId == category.id;
                                    return ChoiceChip(
                                      selected: selected,
                                      showCheckmark: false,
                                      avatar: Icon(
                                        visual.icon,
                                        size: 18,
                                        color: visual.iconColor(context),
                                      ),
                                      label: Text(
                                        category.name,
                                        translate: false,
                                      ),
                                      onSelected: _saving
                                          ? null
                                          : (_) {
                                              setState(
                                                () => _categoryId = category.id,
                                              );
                                              field.didChange(category.id);
                                            },
                                    );
                                  },
                                ),
                            ],
                          ),
                          if (field.hasError) ...[
                            const SizedBox(height: 6),
                            Text(
                              field.errorText!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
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
                  Text(
                    'Tanggal dan catatan',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: appInput(
                        'Tanggal',
                        suffixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 20,
                        ),
                      ),
                      child: Text(tanggal(_date)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _noteCtrl,
                    decoration: appInput('Catatan (opsional)'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PrimaryButton(
            label: _saving ? 'Menyimpan...' : 'Simpan',
            onPressed: _saving ? null : _save,
          ),
        ),
      ),
    );
  }
}
