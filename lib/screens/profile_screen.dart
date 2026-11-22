import 'dart:convert';

import 'package:flutter/material.dart' hide Text;
import 'package:file_picker/file_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../l10n/translated_text.dart';
import '../providers/finance_provider.dart';
import '../providers/app_settings.dart';
import '../services/export_service.dart';
import '../services/backup_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/grouped_list.dart';
import '../widgets/list_card.dart';
import 'accounts_screen.dart';
import 'budget_screen.dart';
import 'categories_screen.dart';
import 'recurring_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _export(BuildContext context) async {
    final f = context.read<FinanceProvider>();
    final messenger = ScaffoldMessenger.of(context);

    if (f.transactions.isEmpty && f.deposits.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Belum ada data untuk diekspor.')),
      );
      return;
    }

    try {
      await ExportService.shareCsv(f);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal mengekspor: $e')));
    }
  }

  Future<void> _exportBackup(BuildContext context) async {
    final finance = context.read<FinanceProvider>();
    final settings = context.read<AppSettings>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ExportService.shareBackupCsv(finance);
      await settings.markBackupNow();
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal membuat backup: $error')),
      );
    }
  }

  Future<void> _showAbout(BuildContext context) async {
    final package = await PackageInfo.fromPlatform();
    if (!context.mounted) return;
    showAboutDialog(
      context: context,
      applicationName: 'Flowly',
      applicationVersion: '${package.version}+${package.buildNumber}',
      children: const [
        SizedBox(height: 8),
        Text('Pencatat keuangan offline. Data tersimpan di perangkat.'),
      ],
    );
  }

  Future<void> _restoreBackup(BuildContext context) async {
    final finance = context.read<FinanceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Impor backup?'),
        content: const Text('Data akan digabung. Entri duplikat dilewati.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pilih file'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (!context.mounted || picked == null) return;
      final bytes = await picked.readAsBytes();
      final result = await BackupService.importCsv(finance, utf8.decode(bytes));
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Impor selesai: ${result.imported} ditambahkan, '
            '${result.skipped} dilewati.',
          ),
        ),
      );
    } on FormatException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Format CSV tidak valid: ${error.message}')),
      );
    } on Exception catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal mengimpor CSV: $error')),
      );
    }
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppCard(
            child: Row(
              children: [
                const IconBadge(
                  icon: Icons.account_balance_wallet_rounded,
                  color: AppColors.navy,
                  tint: AppColors.tealTint,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Flowly',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${f.transactions.length} transaksi · Data di perangkat',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('Kelola'),
          GroupedCard(
            children: [
              GroupedTile(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Kelola akun',
                subtitle: '${f.accounts.length} akun',
                onTap: () => _push(context, const AccountsScreen()),
              ),
              GroupedTile(
                icon: Icons.category_outlined,
                title: 'Kelola kategori',
                subtitle: '${f.categories.length} kategori',
                onTap: () => _push(context, const CategoriesScreen()),
              ),
              GroupedTile(
                icon: Icons.pie_chart_outline_rounded,
                title: 'Anggaran kategori',
                subtitle: 'Batas pengeluaran per kategori',
                onTap: () => _push(context, const BudgetScreen()),
              ),
              GroupedTile(
                icon: Icons.repeat_rounded,
                title: 'Transaksi berulang',
                subtitle: 'Jadwalkan transaksi otomatis',
                onTap: () => _push(context, const RecurringScreen()),
              ),
            ],
          ),
          const SectionHeader('Data'),
          GroupedCard(
            children: [
              GroupedTile(
                icon: Icons.file_upload_outlined,
                title: 'Buat backup CSV',
                subtitle: 'Simpan semua data ke berkas CSV',
                onTap: () => _exportBackup(context),
              ),
              GroupedTile(
                icon: Icons.file_download_outlined,
                title: 'Impor backup',
                subtitle: 'Gabungkan data dari berkas backup',
                onTap: () => _restoreBackup(context),
              ),
              GroupedTile(
                icon: Icons.ios_share_rounded,
                title: 'Ekspor CSV',
                subtitle: 'Ekspor transaksi ke CSV',
                onTap: () => _export(context),
              ),
            ],
          ),
          const SectionHeader('Aplikasi'),
          GroupedCard(
            children: [
              GroupedTile(
                icon: Icons.settings_outlined,
                title: 'Pengaturan',
                subtitle: 'Tampilan, privasi, anggaran & data',
                onTap: () => _push(context, const SettingsScreen()),
              ),
              GroupedTile(
                icon: Icons.info_outline_rounded,
                title: 'Tentang Flowly',
                onTap: () => _showAbout(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
