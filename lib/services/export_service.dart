import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../providers/app_settings.dart';
import '../providers/finance_provider.dart';
import 'backup_service.dart';

class ExportService {
  ExportService._();

  /// A readable report. This file is not used by the CSV backup importer.
  static List<int> buildHistoryWorkbook(FinanceProvider finance) {
    final workbook = Excel.createExcel();
    workbook.rename('Sheet1', 'Transaksi');

    final transactions = workbook['Transaksi'];
    _header(
      transactions,
      [
        'Tanggal',
        'Jenis',
        'Kategori',
        'Akun asal',
        'Akun tujuan',
        'Nominal (Rp)',
        'Catatan',
      ],
      [15, 18, 24, 24, 24, 18, 42],
    );
    final orderedTransactions = finance.transactions.toList()
      ..sort((a, b) {
        final dateOrder = b.date.compareTo(a.date);
        return dateOrder != 0 ? dateOrder : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    for (final transaction in orderedTransactions) {
      transactions.appendRow([
        _text(dateKey(transaction.date)),
        _text(switch (transaction.type) {
          TxType.income => 'Pemasukan',
          TxType.expense => 'Pengeluaran',
          TxType.transfer => 'Transfer',
        }),
        _text(
          transaction.type == TxType.transfer
              ? ''
              : finance.categoryName(transaction.categoryId),
        ),
        _text(finance.accountName(transaction.accountId)),
        _text(
          transaction.type == TxType.transfer
              ? finance.accountName(transaction.toAccountId)
              : '',
        ),
        IntCellValue(transaction.amount),
        _text(transaction.note),
      ]);
    }

    final targets = workbook['Target'];
    _header(
      targets,
      [
        'Target',
        'Nominal target (Rp)',
        'Terkumpul (Rp)',
        'Sisa (Rp)',
        'Tanggal target',
      ],
      [32, 22, 22, 20, 18],
    );
    for (final goal in finance.goals) {
      final saved = finance.savedFor(goal.id!);
      targets.appendRow([
        _text(goal.name),
        IntCellValue(goal.targetAmount),
        IntCellValue(saved),
        IntCellValue((goal.targetAmount - saved).clamp(0, goal.targetAmount)),
        _text(goal.targetDate == null ? '' : dateKey(goal.targetDate!)),
      ]);
    }

    final history = workbook['Riwayat Target'];
    _header(
      history,
      ['Tanggal', 'Jenis', 'Target', 'Akun', 'Nominal (Rp)', 'Catatan'],
      [15, 20, 32, 24, 18, 42],
    );
    final movements =
        <_TargetMovement>[
          for (final deposit in finance.deposits)
            _TargetMovement(
              deposit.date,
              deposit.id ?? 0,
              'Setoran',
              finance.goalName(deposit.goalId),
              finance.accountName(deposit.accountId),
              deposit.amount,
              deposit.note,
            ),
          for (final withdrawal in finance.withdrawals)
            _TargetMovement(
              withdrawal.date,
              withdrawal.id ?? 0,
              'Penarikan',
              finance.goalName(withdrawal.goalId),
              finance.accountName(withdrawal.accountId),
              withdrawal.amount,
              withdrawal.note,
            ),
        ]..sort((a, b) {
          final dateOrder = b.date.compareTo(a.date);
          return dateOrder != 0 ? dateOrder : b.id.compareTo(a.id);
        });
    for (final movement in movements) {
      history.appendRow([
        _text(dateKey(movement.date)),
        _text(movement.type),
        _text(movement.goal),
        _text(movement.account),
        IntCellValue(movement.amount),
        _text(movement.note),
      ]);
    }

    workbook.setDefaultSheet('Transaksi');
    final bytes = workbook.encode();
    if (bytes == null) throw StateError('Gagal membuat berkas Excel.');
    return bytes;
  }

  static TextCellValue _text(String value) => TextCellValue(
    value.replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), ' '),
  );

  static void _header(Sheet sheet, List<String> labels, List<double> widths) {
    sheet.appendRow([for (final label in labels) _text(label)]);
    for (var column = 0; column < labels.length; column++) {
      sheet.setColumnWidth(column, widths[column]);
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0))
          .cellStyle = CellStyle(
        bold: true,
      );
    }
  }

  static Future<void> shareHistoryExcel(FinanceProvider finance) async {
    final bytes = buildHistoryWorkbook(finance);
    final directory = await getTemporaryDirectory();
    final file = File(
      path.join(
        directory.path,
        'flowly-riwayat-${DateTime.now().microsecondsSinceEpoch}.xlsx',
      ),
    );
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ),
        ],
        subject: 'Riwayat Flowly',
      ),
    );
  }

  static Future<bool> shareBackupCsv(
    FinanceProvider finance,
    AppSettings settings,
  ) async {
    final photoPath = settings.profilePhotoPath;
    final photoBytes = photoPath == null
        ? null
        : await File(photoPath).readAsBytes();
    final csv = BackupService.buildCsv(
      finance,
      settings: settings,
      profilePhotoBytes: photoBytes,
    );
    final directory = await getTemporaryDirectory();
    final file = File(
      path.join(
        directory.path,
        'flowly-backup-${DateTime.now().microsecondsSinceEpoch}.csv',
      ),
    );
    await file.writeAsString(csv, flush: true);
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Backup data Flowly',
      ),
    );
    return result.status == ShareResultStatus.success;
  }
}

class _TargetMovement {
  const _TargetMovement(
    this.date,
    this.id,
    this.type,
    this.goal,
    this.account,
    this.amount,
    this.note,
  );
  final DateTime date;
  final int id;
  final String type;
  final String goal;
  final String account;
  final int amount;
  final String note;
}
