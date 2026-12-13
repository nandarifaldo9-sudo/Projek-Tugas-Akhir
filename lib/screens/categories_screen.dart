import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../models/models.dart';
import '../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../theme/category_visuals.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/list_card.dart';
import '../widgets/visual_picker.dart';
import '../widgets/undo_snack_bar.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  Future<void> _delete(BuildContext context, Category c) async {
    final f = context.read<FinanceProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await confirmAction(
      context,
      title: 'Hapus kategori?',
      message: 'Kategori "${c.name}" akan dihapus.',
    );
    if (!ok) return;

    final error = await f.deleteCategory(c);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    } else {
      showUndoSnackBar(
        messenger,
        message: 'Kategori dihapus.',
        onUndo: () => f.restoreCategory(c),
      );
    }
  }

  void _openDialog(BuildContext context, [Category? existing]) {
    showDialog<void>(
      context: context,
      builder: (_) => _CategoryDialog(existing: existing),
    );
  }

  Widget _section(
    BuildContext context,
    FinanceProvider f,
    String title,
    TxType type,
  ) {
    final items = f.categories.where((c) => c.type == type).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 12),
          child: Text(
            title,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        for (final c in items)
          Builder(
            builder: (context) {
              final visual = visualForCategory(c);
              return ListCard(
                leading: IconBadge(
                  icon: visual.icon,
                  color: visual.iconColor(context),
                  tint: visual.tint,
                ),
                title: c.name,
                translateTitle: false,
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: AppColors.expense,
                  tooltip: tr('Hapus'),
                  onPressed: () => _delete(context, c),
                ),
                onTap: () => _openDialog(context, c),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Kategori'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: tr('Tambah kategori'),
            onPressed: () => _openDialog(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _section(context, f, 'Pengeluaran', TxType.expense),
          _section(context, f, 'Pemasukan', TxType.income),
        ],
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({this.existing});

  final Category? existing;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  TxType _type = TxType.expense;
  String? _iconKey;
  int? _colorValue;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    if (e != null) {
      _type = e.type;
      _iconKey = e.iconKey;
      _colorValue = e.colorValue;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    final provider = context.read<FinanceProvider>();
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    String? error;
    try {
      error = await provider.saveCategory(
        Category(
          id: widget.existing?.id,
          name: _nameCtrl.text.trim(),
          type: _type,
          iconKey: _iconKey,
          colorValue: _colorValue,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 420),
      title: Text(isEdit ? 'Ubah kategori' : 'Tambah kategori'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Jenis kategori tidak bisa diubah setelah dibuat.
              if (!isEdit) ...[
                SegmentedButton<TxType>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: TxType.expense, label: Text('Keluar')),
                    ButtonSegment(value: TxType.income, label: Text('Masuk')),
                  ],
                  selected: {_type},
                  onSelectionChanged: _saving
                      ? null
                      : (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: appInput('Nama kategori'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama kategori wajib diisi'
                    : null,
              ),
              const SizedBox(height: 20),
              Text(
                'Ikon dan warna',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              VisualPicker(
                icons: categoryIconOptions,
                selectedIcon: _iconKey,
                selectedColor: _colorValue,
                onIconSelected: (value) => setState(() => _iconKey = value),
                onColorSelected: (value) => setState(() => _colorValue = value),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: context.expenseText)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.teal,
            foregroundColor: AppColors.navy,
          ),
          child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}
