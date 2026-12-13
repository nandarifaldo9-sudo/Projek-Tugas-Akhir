import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_visuals.dart';
import '../utils/date_picker.dart';
import '../utils/format.dart';
import '../widgets/amount_form_field.dart';
import '../widgets/app_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/visual_picker.dart';

class GoalFormScreen extends StatefulWidget {
  const GoalFormScreen({super.key, this.existing});

  /// Diisi saat mengubah target; kosong saat membuat target baru.
  final Goal? existing;

  @override
  State<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends State<GoalFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  DateTime? _targetDate;
  String? _iconKey;
  int? _colorValue;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl.text = e.name;
      _amountCtrl.text = formatNominal(e.targetAmount);
      _targetDate = e.targetDate;
      _iconKey = e.iconKey;
      _colorValue = e.colorValue;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final initialDate = _targetDate ?? DateTime.now();
    final picked = await pilihTanggal(context, initialDate);
    if (picked != null && mounted) setState(() => _targetDate = picked);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    final provider = context.read<FinanceProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    String? error;
    try {
      error = await provider.saveGoal(
        Goal(
          id: widget.existing?.id,
          name: _nameCtrl.text.trim(),
          targetAmount: parseNominal(_amountCtrl.text),
          targetDate: _targetDate,
          backupKey: widget.existing?.backupKey,
          iconKey: _iconKey,
          colorValue: _colorValue,
        ),
      );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Ubah Target' : 'Target Baru')),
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
                    _isEdit ? 'Ubah Target' : 'Target Baru',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: appInput(
                      'Nama target',
                      hint: 'Contoh: Laptop baru',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Nama target wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  AmountFormField(
                    controller: _amountCtrl,
                    label: 'Nominal target',
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: appInput(
                        'Tanggal target (opsional)',
                        suffixIcon: _targetDate == null
                            ? const Icon(
                                Icons.calendar_today_outlined,
                                size: 20,
                              )
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 20),
                                tooltip: tr('Hapus tanggal'),
                                onPressed: () =>
                                    setState(() => _targetDate = null),
                              ),
                      ),
                      child: Text(
                        _targetDate == null
                            ? 'Tanpa batas waktu'
                            : tanggal(_targetDate!),
                      ),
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
                    'Ikon dan warna',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  VisualPicker(
                    icons: goalIconOptions,
                    selectedIcon: _iconKey,
                    selectedColor: _colorValue,
                    onIconSelected: (value) => setState(() => _iconKey = value),
                    onColorSelected: (value) =>
                        setState(() => _colorValue = value),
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
