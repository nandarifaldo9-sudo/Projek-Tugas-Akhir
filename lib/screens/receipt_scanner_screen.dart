import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../l10n/app_strings.dart';
import '../models/receipt_scan_result.dart';
import '../services/receipt_parser_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/app_card.dart';
import '../widgets/primary_button.dart';

class ReceiptScannerScreen extends StatefulWidget {
  const ReceiptScannerScreen({super.key});

  @override
  State<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends State<ReceiptScannerScreen> {
  final _picker = ImagePicker();
  String? _imagePath;
  String? _recognizedText;
  ReceiptScanResult? _result;
  String? _error;
  bool _scanning = false;

  Future<void> _removeTemporaryImage(String? imagePath) async {
    if (imagePath == null) return;
    try {
      final cache = await getTemporaryDirectory();
      if (!path.isWithin(cache.path, imagePath)) return;
      final file = File(imagePath);
      if (await file.exists()) await file.delete();
    } on Exception {
      // Cache cleanup must not interrupt the transaction flow.
    }
  }

  Future<void> _scan(ImageSource source) async {
    if (_scanning) return;
    setState(() {
      _scanning = true;
      _error = null;
    });
    String? pickedPath;
    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 2200,
      );
      if (image == null) return;
      pickedPath = image.path;
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      String recognized;
      try {
        recognized = (await recognizer.processImage(
          InputImage.fromFilePath(image.path),
        )).text;
      } finally {
        await recognizer.close();
      }
      if (recognized.trim().isEmpty) {
        throw const FormatException(
          'Tidak ada teks yang terbaca. Coba foto yang lebih jelas.',
        );
      }
      final parsed = ReceiptParserService.parse(recognized);
      if (!mounted) return;
      final previous = _imagePath;
      setState(() {
        _imagePath = image.path;
        _recognizedText = recognized;
        _result = parsed;
      });
      pickedPath = null;
      unawaited(_removeTemporaryImage(previous));
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = tr('Gagal membaca struk. Coba gambar yang lebih jelas.'),
        );
      }
    } finally {
      unawaited(_removeTemporaryImage(pickedPath));
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  void dispose() {
    unawaited(_removeTemporaryImage(_imagePath));
    super.dispose();
  }

  void _useResult() {
    final result = _result;
    if (result != null) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Scan struk'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          if (result == null) ...[
            _introCard(context),
            const SizedBox(height: 24),
          ] else ...[
            _resultCard(context, result),
            const SizedBox(height: 20),
          ],
          if (result == null) ...[
            Text(
              tr('Pilih sumber gambar'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
          ],
          _sourceCard(context, collapsible: result != null),
          if (_scanning) ...[
            const SizedBox(height: 18),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(tr('Membaca struk...')),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            _notice(context, _error!, isWarning: true),
          ],
          if (result != null) ...[
            const SizedBox(height: 16),
            _recognizedTextCard(context),
          ],
        ],
      ),
      bottomNavigationBar: result == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PrimaryButton(
                      label: result.needsTypeConfirmation
                          ? 'Gunakan sebagai pengeluaran'
                          : 'Gunakan hasil',
                      onPressed: _scanning ? null : _useResult,
                    ),
                    TextButton(
                      onPressed: _scanning
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(tr('Input manual')),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _introCard(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.tealTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.document_scanner_outlined,
              color: theme.colorScheme.primary,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Pindai struk'), style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  tr('Foto atau pilih gambar untuk mengisi transaksi.'),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sourceCard(BuildContext context, {bool collapsible = false}) {
    final theme = Theme.of(context);
    Widget sourceTile({
      required IconData icon,
      required String title,
      required String subtitle,
      required ImageSource source,
    }) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.tealTint,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: theme.colorScheme.primary, size: 22),
        ),
        title: Text(tr(title), style: theme.textTheme.titleSmall),
        subtitle: Text(tr(subtitle)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: _scanning ? null : () => _scan(source),
      );
    }

    final tiles = Column(
      children: [
        sourceTile(
          icon: Icons.camera_alt_outlined,
          title: 'Ambil foto struk',
          subtitle: 'Foto struk baru',
          source: ImageSource.camera,
        ),
        const Divider(height: 1, indent: 72),
        sourceTile(
          icon: Icons.photo_library_outlined,
          title: 'Pilih dari galeri',
          subtitle: 'Foto tersimpan',
          source: ImageSource.gallery,
        ),
      ],
    );
    return AppCard(
      padding: EdgeInsets.zero,
      child: collapsible
          ? ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: const Icon(Icons.refresh_rounded),
              title: Text(tr('Pindai ulang')),
              children: [tiles],
            )
          : tiles,
    );
  }

  Widget _resultCard(BuildContext context, ReceiptScanResult result) {
    final theme = Theme.of(context);
    final needsReview =
        result.total == null ||
        result.date == null ||
        result.needsTypeConfirmation;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('Hasil pemindaian'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (_imagePath != null) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: theme.colorScheme.surfaceContainerLow,
                child: Image.file(
                  File(_imagePath!),
                  height: 140,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 140,
                    child: Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Divider(color: theme.colorScheme.outlineVariant),
          _detail(context, 'Toko', result.merchant ?? '-'),
          _detail(
            context,
            'Tanggal',
            result.date == null ? '-' : tanggal(result.date!),
          ),
          _detail(
            context,
            'Total',
            result.total == null ? '-' : rupiah(result.total!),
          ),
          if (result.paymentMethod == 'cash')
            _detail(context, 'Pembayaran', tr('Tunai')),
          const SizedBox(height: 12),
          _notice(
            context,
            result.needsTypeConfirmation
                ? tr(
                    'Dokumen ini mungkin bukan struk pengeluaran. Pastikan status pembayarannya.',
                  )
                : needsReview
                ? tr('Beberapa data tidak terbaca. Lengkapi di formulir.')
                : tr('Periksa hasil scan sebelum menyimpan transaksi.'),
            isWarning: needsReview,
          ),
        ],
      ),
    );
  }

  Widget _detail(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(tr(label), style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice(
    BuildContext context,
    String message, {
    bool isWarning = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = isWarning ? scheme.error : scheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isWarning ? Icons.info_outline_rounded : Icons.check_circle_outline,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }

  Widget _recognizedTextCard(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(tr('Teks terbaca')),
      leading: const Icon(Icons.text_snippet_outlined),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SelectableText(_recognizedText ?? ''),
        ),
      ],
    ),
  );
}
