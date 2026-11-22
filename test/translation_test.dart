import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:projek_tugas_akhir/l10n/app_strings.dart';
import 'package:projek_tugas_akhir/l10n/translated_text.dart';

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
    expect(tr('1 akun'), '1 account');
    expect(tr('3 akun'), '3 accounts');
    expect(tr('Akun "Tunai" akan dihapus.'), 'Account "Cash" will be deleted.');
    expect(tr('Sisa Rp 5,000'), 'Rp 5,000 left');
    expect(
      tr('Pengeluaran mencapai 80% anggaran: Makanan, Hiburan'),
      'Spending reached 80% of the budget: Food, Entertainment',
    );
    expect(tr('Teks yang belum diterjemahkan'), 'Teks yang belum diterjemahkan');
  });

  testWidgets('Text pengganti ikut berganti bahasa', (tester) async {
    Intl.defaultLocale = 'en_US';
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Beranda'))),
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Beranda'), findsNothing);
  });
}
