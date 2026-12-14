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
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.document_scanner_outlined,
                  size: 42,
                  color: AppColors.teal,
                ),
                const SizedBox(height: 12),
                Text(
                  tr(
                    'Pindai struk dengan kamera atau pilih gambar dari galeri.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _scanning ? null : () => _scan(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(tr('Ambil foto struk')),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _scanning
                      ? null
                      : () => _scan(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(tr('Pilih dari galeri')),
                ),
                if (_scanning) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                  const SizedBox(height: 8),
                  Center(child: Text(tr('Membaca struk...'))),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Hasil pemindaian'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (_imagePath != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_imagePath!),
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  const SizedBox(height: 12),
                  _detail('Toko', result.merchant ?? '-'),
                  _detail(
                    'Tanggal',
                    result.date == null ? '-' : tanggal(result.date!),
                  ),
                  _detail(
                    'Total',
                    result.total == null ? '-' : rupiah(result.total!),
                  ),
                  if (result.paymentMethod == 'cash')
                    _detail('Pembayaran', tr('Tunai')),
                  const SizedBox(height: 8),
                  Text(
                    tr('Periksa hasil scan sebelum menyimpan transaksi.'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (result.needsTypeConfirmation) ...[
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        'Dokumen ini mungkin bukan struk pengeluaran. Pastikan status pembayarannya.',
                      ),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(tr('Teks terbaca')),
                    children: [SelectableText(_recognizedText ?? '')],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: result == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _scanning
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: Text(tr('Input manual')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _scanning ? null : _useResult,
                        child: Text(
                          tr(
                            result.needsTypeConfirmation
                                ? 'Gunakan sebagai pengeluaran'
                                : 'Gunakan hasil',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        SizedBox(width: 100, child: Text(tr(label))),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
