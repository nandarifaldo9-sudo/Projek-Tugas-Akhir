import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/translated_text.dart';
import '../l10n/app_strings.dart';
import '../providers/finance_provider.dart';
import '../providers/app_settings.dart';
import '../services/export_service.dart';
import '../services/backup_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/grouped_list.dart';
import 'accounts_screen.dart';
import 'budget_screen.dart';
import 'categories_screen.dart';
import 'profile_camera_screen.dart';
import 'recurring_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _export(BuildContext context) async {
    final f = context.read<FinanceProvider>();
    final messenger = ScaffoldMessenger.of(context);

    if (f.transactions.isEmpty &&
        f.deposits.isEmpty &&
        f.withdrawals.isEmpty &&
        f.goals.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Belum ada data untuk diekspor.')),
      );
      return;
    }

    try {
      await ExportService.shareHistoryExcel(f);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal mengekspor: $e')));
    }
  }

  Future<void> _exportBackup(BuildContext context) async {
    final finance = context.read<FinanceProvider>();
    final settings = context.read<AppSettings>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await ExportService.shareBackupCsv(finance, settings)) {
        await settings.markBackupNow();
      }
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal membuat backup: $error')),
      );
    }
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'Flowly',
      applicationVersion: 'v.1.0.0',
      children: const [
        SizedBox(height: 8),
        Text(
          'Flowly mencatat transaksi, anggaran, dan target tabungan. '
          'Data tersimpan di perangkat dan bisa dicadangkan sebagai CSV.',
        ),
      ],
    );
  }

  Future<void> _restoreBackup(BuildContext context) async {
    final finance = context.read<FinanceProvider>();
    final settings = context.read<AppSettings>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Impor backup?'),
        content: const Text(
          'Data keuangan digabung. Profil dipulihkan jika masih kosong.',
        ),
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
      final result = await BackupService.importCsv(
        finance,
        utf8.decode(bytes),
        settings: settings,
      );
      if (!context.mounted) return;
      final warning = result.unresolvedGoalHistory == 0
          ? ''
          : '\n${result.unresolvedGoalHistory} riwayat target dilewati karena '
                'backup lama tidak menyimpan identitas target.';
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Impor selesai: ${result.imported} ditambahkan, '
            '${result.skipped} dilewati.$warning',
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

  Future<void> _logout(BuildContext context) async {
    final settings = context.read<AppSettings>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Flowly?'),
        content: const Text(
          'Aplikasi akan terkunci. Data tetap tersimpan di perangkat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar dari aplikasi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (!await settings.lockSession() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengunci aplikasi. Coba lagi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();
    final settings = context.watch<AppSettings>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          GestureDetector(
            onTap: () => _editProfile(context),
            child: AppCard(
              child: Row(
                children: [
                  ProfileAvatar(
                    name: settings.profileName,
                    path: settings.profilePhotoPath,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.profileName.isEmpty
                              ? 'Flowly'
                              : settings.profileName,
                          translate: false,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${f.transactions.length} transaksi · Data di perangkat',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_outlined, size: 20),
                ],
              ),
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
                subtitle: 'Cadangkan data keuangan untuk dipulihkan',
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
                title: 'Ekspor riwayat Excel',
                subtitle: 'Transaksi dan target dalam Excel',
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
              GroupedTile(
                icon: Icons.logout_rounded,
                title: 'Keluar dari aplikasi',
                subtitle: 'Kunci Flowly sekarang',
                onTap: () => _logout(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editProfile(BuildContext context) async {
    final settings = context.read<AppSettings>();
    final picker = ImagePicker();
    Future<void> choose(ImageSource source) async {
      String? temporaryCameraPath;
      String? temporaryCroppedPath;
      String? copiedPath;
      var photoSaved = false;
      try {
        final XFile? image;
        if (source == ImageSource.camera) {
          image = await Navigator.of(context).push<XFile>(
            MaterialPageRoute(builder: (_) => const ProfileCameraScreen()),
          );
          temporaryCameraPath = image?.path;
        } else {
          image = await picker.pickImage(source: ImageSource.gallery);
        }
        if (image == null || !context.mounted) return;

        final cropped = source == ImageSource.camera
            ? null
            : await ImageCropper().cropImage(
                sourcePath: image.path,
                maxWidth: 512,
                maxHeight: 512,
                compressQuality: 85,
                aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
                uiSettings: [
                  AndroidUiSettings(
                    toolbarTitle: tr('Sesuaikan foto'),
                    toolbarColor: AppColors.navy,
                    toolbarWidgetColor: Colors.white,
                    activeControlsWidgetColor: AppColors.teal,
                    lockAspectRatio: true,
                    initAspectRatio: CropAspectRatioPreset.square,
                    aspectRatioPresets: const [CropAspectRatioPreset.square],
                  ),
                  IOSUiSettings(
                    title: tr('Sesuaikan foto'),
                    aspectRatioLockEnabled: true,
                    aspectRatioPickerButtonHidden: true,
                    resetAspectRatioEnabled: false,
                    aspectRatioPresets: const [CropAspectRatioPreset.square],
                  ),
                ],
              );
        temporaryCroppedPath = cropped?.path;
        if (!context.mounted) return;
        if (source == ImageSource.gallery && cropped == null) return;

        final dir = await getApplicationSupportDirectory();
        final path =
            '${dir.path}/profile_${DateTime.now().microsecondsSinceEpoch}.${source == ImageSource.camera ? 'png' : 'jpg'}';
        copiedPath = path;
        await File(cropped?.path ?? image.path).copy(path);
        if (!await settings.setProfilePhotoPath(path)) {
          throw const FileSystemException('Failed to save profile photo');
        }
        photoSaved = true;
      } on PlatformException catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal memproses foto: ${error.message ?? error.code}',
            ),
          ),
        );
      } on Exception catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memproses foto: $error')));
      } finally {
        for (final path in [
          temporaryCameraPath,
          temporaryCroppedPath,
          if (!photoSaved) copiedPath,
        ]) {
          if (path == null) continue;
          try {
            await File(path).delete();
          } on FileSystemException {
            // The temporary file may already have been removed.
          }
        }
      }
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              ProfileAvatar(
                name: settings.profileName,
                path: settings.profilePhotoPath,
                radius: 42,
              ),
              const SizedBox(height: 12),
              Text(
                'Profil personal',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text('Nama dan foto untuk profilmu'),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Pilih dari galeri'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Ambil foto'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              if (settings.profilePhotoPath != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Hapus foto'),
                  onTap: () => Navigator.pop(ctx, 'delete'),
                ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Ubah nama'),
                onTap: () => Navigator.pop(ctx, 'name'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (action == 'gallery' || action == 'camera') {
      await choose(
        action == 'gallery' ? ImageSource.gallery : ImageSource.camera,
      );
    }
    if (action == 'delete') await settings.setProfilePhotoPath(null);
    if (action == 'name' && context.mounted) {
      final name = await showDialog<String>(
        context: context,
        builder: (_) => _ProfileNameDialog(initialName: settings.profileName),
      );
      if (name != null) await settings.setProfileName(name);
    }
  }
}

class _ProfileNameDialog extends StatefulWidget {
  const _ProfileNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_ProfileNameDialog> createState() => _ProfileNameDialogState();
}

class _ProfileNameDialogState extends State<_ProfileNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    title: Row(
      children: [
        const Icon(Icons.person_outline_rounded, color: AppColors.teal),
        const SizedBox(width: 10),
        const Text('Nama'),
      ],
    ),
    content: TextField(
      controller: _controller,
      maxLength: 30,
      autofocus: true,
      textCapitalization: TextCapitalization.words,
      decoration: appInput(
        'Nama',
        hint: 'Nama (opsional)',
        prefixIcon: const Icon(Icons.badge_outlined),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Simpan'),
      ),
    ],
  );
}
