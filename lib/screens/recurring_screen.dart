import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_picker.dart';
import '../utils/format.dart';
import '../widgets/amount_form_field.dart';
import '../widgets/app_card.dart';
import '../widgets/primary_button.dart';

String _frequencyLabel(RecurrenceFrequency frequency) => switch (frequency) {
  RecurrenceFrequency.daily => 'Harian',
  RecurrenceFrequency.weekly => 'Mingguan',
  RecurrenceFrequency.monthly => 'Bulanan',
};

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  Future<void> _openForm(BuildContext context, [RecurringRule? rule]) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => RecurringRuleFormScreen(existing: rule),
      ),
    );
  }

  Future<void> _delete(BuildContext context, RecurringRule rule) async {
    final finance = context.read<FinanceProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        constraints: const BoxConstraints(maxWidth: 380),
        title: const Text('Hapus jadwal berulang?'),
        content: const Text('Transaksi yang sudah dibuat tetap tersimpan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus jadwal'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final error = await finance.deleteRecurringRule(rule.id!);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi berulang'),
        actions: [
          IconButton(
            tooltip: tr('Tambah jadwal'),
            onPressed: () => _openForm(context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: finance.recurringRules.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Jadwal diproses saat aplikasi dibuka setelah jatuh tempo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                AppCard(
                  child: Row(
                    children: [
                      Icon(Icons.schedule_rounded, color: scheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Jadwal diproses saat aplikasi dibuka setelah jatuh tempo.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (final rule in finance.recurringRules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  rule.note.isEmpty
                                      ? finance.categoryName(rule.categoryId)
                                      : rule.note,
                                  translate: false,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              Switch(
                                value: rule.enabled,
                                onChanged: (value) async {
                                  final error = await finance
                                      .toggleRecurringRule(rule, value);
                                  if (error != null && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(error)),
                                    );
                                  }
                                },
                              ),
                              PopupMenuButton<String>(
                                onSelected: (action) {
                                  if (action == 'edit') {
                                    _openForm(context, rule);
                                  } else {
                                    _delete(context, rule);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Ubah jadwal'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Hapus jadwal'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Text(
                            '${rupiah(rule.amount)} · '
                            '${_frequencyLabel(rule.frequency)}',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Berikutnya ${tanggal(rule.nextDate)} · '
                            '${finance.accountName(rule.accountId)}',
                            translate: false,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class RecurringRuleFormScreen extends StatefulWidget {
  const RecurringRuleFormScreen({super.key, this.existing});

  final RecurringRule? existing;

  @override
  State<RecurringRuleFormScreen> createState() =>
      _RecurringRuleFormScreenState();
}

class _RecurringRuleFormScreenState extends State<RecurringRuleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  TxType _type = TxType.expense;
  RecurrenceFrequency _frequency = RecurrenceFrequency.monthly;
  int? _accountId;
  int? _categoryId;
  DateTime _nextDate = DateTime.now();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final rule = widget.existing;
    if (rule != null) {
      _type = rule.type;
      _frequency = rule.frequency;
      _accountId = rule.accountId;
      _categoryId = rule.categoryId;
      _nextDate = rule.nextDate;
      _amountController.text = formatNominal(rule.amount);
      _noteController.text = rule.note;
    } else {
      final finance = context.read<FinanceProvider>();
      _accountId = finance.accounts.firstOrNull?.id;
      _categoryId = finance.categories
          .where((category) => category.type == _type)
          .firstOrNull
          ?.id;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await pilihTanggal(context, _nextDate);
    if (date != null && mounted) setState(() => _nextDate = date);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final finance = context.read<FinanceProvider>();
    setState(() => _saving = true);
    final rule = widget.existing;
    final error = await finance.saveRecurringRule(
      RecurringRule(
        id: rule?.id,
        type: _type,
        amount: parseNominal(_amountController.text),
        accountId: _accountId!,
        categoryId: _categoryId,
        frequency: _frequency,
        startDate: rule?.startDate ?? _nextDate,
        nextDate: _nextDate,
        dayOfMonth: rule != null && dateKey(_nextDate) == dateKey(rule.nextDate)
            ? rule.dayOfMonth
            : _nextDate.day,
        note: _noteController.text.trim(),
        enabled: rule?.enabled ?? true,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final categories = finance.categories
        .where((category) => category.type == _type)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Jadwal baru' : 'Ubah jadwal'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Transaksi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<TxType>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: TxType.expense,
                        label: Text('Keluar'),
                      ),
                      ButtonSegment(value: TxType.income, label: Text('Masuk')),
                    ],
                    selected: {_type},
                    onSelectionChanged: (selection) => setState(() {
                      _type = selection.first;
                      _categoryId = null;
                    }),
                  ),
                  const SizedBox(height: 16),
                  AmountFormField(
                    controller: _amountController,
                    label: 'Nominal',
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
                    initialValue: _accountId,
                    isExpanded: true,
                    decoration: appInput('Akun'),
                    items: [
                      for (final account in finance.accounts)
                        DropdownMenuItem(
                          value: account.id,
                          child: Text(account.name, translate: false),
                        ),
                    ],
                    onChanged: (value) => setState(() => _accountId = value),
                    validator: (value) => value == null ? 'Pilih akun' : null,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    initialValue: _categoryId,
                    isExpanded: true,
                    decoration: appInput('Kategori'),
                    items: [
                      for (final category in categories)
                        DropdownMenuItem(
                          value: category.id,
                          child: Text(category.name, translate: false),
                        ),
                    ],
                    onChanged: (value) => setState(() => _categoryId = value),
                    validator: (value) =>
                        value == null ? 'Pilih kategori' : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Jadwal', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  SegmentedButton<RecurrenceFrequency>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: RecurrenceFrequency.daily,
                        label: Text('Harian'),
                      ),
                      ButtonSegment(
                        value: RecurrenceFrequency.weekly,
                        label: Text('Mingguan'),
                      ),
                      ButtonSegment(
                        value: RecurrenceFrequency.monthly,
                        label: Text('Bulanan'),
                      ),
                    ],
                    selected: {_frequency},
                    onSelectionChanged: (selection) =>
                        setState(() => _frequency = selection.first),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mulai berikutnya'),
                    subtitle: Text(tanggal(_nextDate)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: _pickDate,
                  ),
                  TextFormField(
                    controller: _noteController,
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
            label: _saving ? 'Menyimpan...' : 'Simpan jadwal',
            onPressed: _saving ? null : _save,
          ),
        ),
      ),
    );
  }
}
