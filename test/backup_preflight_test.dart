import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:projek_tugas_akhir/data/database_helper.dart';
import 'package:projek_tugas_akhir/providers/finance_provider.dart';
import 'package:projek_tugas_akhir/services/backup_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('a damaged later row cannot import an earlier account', () async {
    final factory = databaseFactoryFfi;
    final dbPath = path.join(
      await factory.getDatabasesPath(),
      'flowly_preflight_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    final finance = FinanceProvider(
      database: DatabaseHelper(factory: factory, databasePath: dbPath),
    );
    addTearDown(() async {
      finance.dispose();
      await factory.deleteDatabase(dbPath);
    });
    await finance.load();
    final before = finance.accounts.length;
    const backup =
        'Tanggal,Jenis,Kategori,Akun,Nominal,Catatan,_flowly_v2\r\n'
        ',_akun,,Akun baru,5000,,\r\n'
        '2026-12-14,Keluar,Makan,Akun baru,rusak,,\r\n';
    await expectLater(
      BackupService.importCsv(finance, backup),
      throwsFormatException,
    );
    expect(finance.accounts.length, before);
    expect(
      finance.accounts.any((account) => account.name == 'Akun baru'),
      isFalse,
    );
  });
}
