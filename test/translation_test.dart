import 'package:flutter/material.dart' hide Text;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:projek_tugas_akhir/l10n/app_strings.dart';
import 'package:projek_tugas_akhir/l10n/translated_text.dart';
import 'package:projek_tugas_akhir/providers/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => Intl.defaultLocale = null);

  test('bahasa Indonesia mengembalikan teks apa adanya', () {
    Intl.defaultLocale = 'id_ID';
    expect(tr('Kelola akun'), 'Kelola akun');
    expect(tr('2 akun'), '2 akun');
  });

  test('bahasa Inggris menerjemahkan teks tetap dan teks dinamis', () {
    Intl.defaultLocale = 'en_US';
    expect(tr('Kelola akun'), 'Manage accounts');
    expect(
      tr('Nominal maksimal 12 digit'),
      'Amount can contain at most 12 digits',
    );
    expect(
      tr('Gagal memeriksa peringatan anggaran.'),
      'Failed to check budget alerts.',
    );
    expect(tr('Ambil foto'), 'Take a photo');
    expect(tr('Sesuaikan foto'), 'Adjust photo');
    expect(
      tr('Kamera gagal dibuka: CameraAccessDenied'),
      'Failed to open camera: CameraAccessDenied',
    );
    expect(tr('Harian'), 'Daily');
    expect(tr('Belanja · Harian'), 'Belanja · Daily');
    expect(
      tr('Saldo dihitung otomatis dari transaksi dan dana target.'),
      'Balance is calculated from transactions and goal funds.',
    );
    expect(
      tr('Jadwal diproses saat aplikasi dibuka setelah jatuh tempo.'),
      'Schedules run when you open the app after they are due.',
    );
    expect(
      tr('Peringatan muncul sekali per kategori tiap bulan saat pengeluaran mencapai 80% anggaran.'),
      'A warning appears once per category each month when spending reaches 80% of the budget.',
    );
    expect(
      tr('Buat target, lalu catat setoranmu.'),
      'Create a goal, then record your deposits.',
    );
    expect(
      tr('Flowly mencatat transaksi, anggaran, dan target tabungan. Data tersimpan di perangkat dan bisa dicadangkan sebagai CSV.'),
      'Flowly tracks transactions, budgets, and savings goals. Data stays on your device and can be backed up as CSV.',
    );
    expect(tr('1 akun'), '1 account');
    expect(tr('3 akun'), '3 accounts');
    expect(
      tr('Akun "Tunai" akan dihapus.'),
      'Account "Tunai" will be deleted.',
    );
    expect(tr('Sisa Rp 5,000'), 'Rp 5,000 left');
    expect(
      tr('Pengeluaran mencapai 80% anggaran: Makanan, Hiburan'),
      'Spending reached 80% of the budget: Makanan, Hiburan',
    );
    expect(
      tr(
        'Impor selesai: 2 ditambahkan, 1 dilewati.\n'
        '1 riwayat target dilewati karena backup lama tidak menyimpan '
        'identitas target.',
      ),
      'Import complete: 2 added, 1 skipped.\n'
      '1 legacy goal-history row was skipped because the backup does not '
      'identify its goal.',
    );
    expect(
      tr('Teks yang belum diterjemahkan'),
      'Teks yang belum diterjemahkan',
    );
  });

  testWidgets('Text pengganti ikut berganti bahasa', (tester) async {
    Intl.defaultLocale = 'en_US';
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Beranda'))),
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
  });

  testWidgets('user-provided text can bypass automatic translation', (
    tester,
  ) async {
    Intl.defaultLocale = 'en_US';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [Text('Makanan'), Text('Makanan', translate: false)],
          ),
        ),
      ),
    );

    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Makanan'), findsOneWidget);
  });

  testWidgets('teks terjemahan ikut berubah saat halaman lain terbuka', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings(await SharedPreferences.getInstance());
    addTearDown(settings.dispose);
    Intl.defaultLocale = 'id_ID';
    await tester.pumpWidget(_LanguageHarness(settings: settings));

    await tester.tap(find.text('Buka halaman'));
    await tester.pumpAndSettle();
    expect(find.text('Kelola akun'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('change-language')));
    await tester.pumpAndSettle();

    expect(find.text('Manage accounts'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _LanguageHarness extends StatelessWidget {
  const _LanguageHarness({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, child) => MaterialApp(
        locale: settings.locale,
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                const Text('Kelola akun'),
                TextButton(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(
                          actions: [
                            IconButton(
                              key: const ValueKey('change-language'),
                              onPressed: () => settings.setLanguageCode('en'),
                              icon: const Icon(Icons.language),
                            ),
                          ],
                        ),
                        body: const Center(child: Text('Kelola akun')),
                      ),
                    ),
                  ),
                  child: const Text('Buka halaman'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
